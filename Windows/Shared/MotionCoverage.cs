using System.Drawing;

namespace Webby;

static class MotionCoverage
{
    // Bound both the snapshot and the number of fragments a pathological
    // arrangement can produce. Uncertain coverage always leaves playback on.
    internal const int MaxWindows = 256;

    internal static bool IsCovered(Surface surface, ReadOnlySpan<Rectangle> windows)
    {
        var bounds = surface.Bounds;
        if (!Valid(bounds) || windows.Length is 0 or > MaxWindows) return false;
        if (surface.Clip.Length == 0) return Covered(bounds, windows);

        // Span clips are local to the canvas. Gaps are never visible pixels.
        foreach (var clip in surface.Clip)
        {
            if (!Valid(clip) || clip.Left < 0 || clip.Top < 0 ||
                clip.Right > bounds.Width || clip.Bottom > bounds.Height) return false;
            var screen = new Rectangle(bounds.Left + clip.Left, bounds.Top + clip.Top, clip.Width, clip.Height);
            if (!Covered(screen, windows)) return false;
        }
        return true;
    }

    private static bool Valid(Rectangle rect) =>
        rect.Width > 0 && rect.Height > 0 && rect.Right > rect.Left && rect.Bottom > rect.Top;

    // Subtract rectangles rather than summing areas. Overlap cannot hide a gap.
    private static bool Covered(Rectangle screen, ReadOnlySpan<Rectangle> windows)
    {
        Span<Rectangle> remaining = stackalloc Rectangle[256];
        remaining[0] = screen;
        int count = 1;
        foreach (var window in windows)
        {
            if (!Valid(window)) continue;
            for (int i = count - 1; i >= 0; i--)
            {
                var r = remaining[i];
                var cut = Rectangle.Intersect(r, window);
                if (cut.Width <= 0 || cut.Height <= 0) continue;
                remaining[i] = remaining[--count];
                if (count + 4 > remaining.Length) return false;
                if (r.Top < cut.Top) remaining[count++] = Rectangle.FromLTRB(r.Left, r.Top, r.Right, cut.Top);
                if (r.Bottom > cut.Bottom) remaining[count++] = Rectangle.FromLTRB(r.Left, cut.Bottom, r.Right, r.Bottom);
                if (r.Left < cut.Left) remaining[count++] = Rectangle.FromLTRB(r.Left, cut.Top, cut.Left, cut.Bottom);
                if (r.Right > cut.Right) remaining[count++] = Rectangle.FromLTRB(cut.Right, cut.Top, r.Right, cut.Bottom);
            }
            if (count == 0) return true;
        }
        return false;
    }
}

// One per desktop movie, used on the UI thread. Keep coverage through reloads,
// but never let a completion from the previous document decide the new state.
sealed class MovieVisibility(Func<bool, Task<bool>> send)
{
    private bool covered;
    private bool ready;
    private bool? applied = false;
    private bool sending;
    private int generation;

    internal void Reset()
    {
        generation++;
        ready = false;
        applied = false;
    }

    internal Task Playing()
    {
        ready = true;
        applied = false;
        return Sync();
    }

    internal Task SetCovered(bool value)
    {
        covered = value;
        return Sync();
    }

    private async Task Sync()
    {
        if (sending) return;
        sending = true;
        try
        {
            while (ready && applied != covered)
            {
                int document = generation;
                bool requested = covered;
                bool success = await send(requested);
                if (generation != document) continue;
                applied = success ? requested : null;
                // A reveal during a pause must be sent immediately. Otherwise
                // let the next event or health check retry a failed command.
                if (!success && covered == requested) break;
            }
        }
        finally { sending = false; }
    }
}

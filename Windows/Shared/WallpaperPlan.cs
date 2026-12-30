using System.Drawing;

namespace Webby;

enum WallpaperLayout { Normal, Repeat, Span, Fill, Tile, Automatic }

record Display(string Id, Rectangle Bounds);
record Surface(Rectangle Bounds, Rectangle[] Clip, string? DisplayId = null);

enum WallpaperActivity { Off, Locked, OnBattery, Paused, Ready }

static class WallpaperPlan
{
    internal static bool HasDisplaySelection(IEnumerable<string> saved) =>
        saved.Any(id => !string.IsNullOrWhiteSpace(id));

    internal static WallpaperActivity Activity(bool enabled, bool locked, bool pauseOnBattery, bool usingBattery, bool manuallyPaused = false)
    {
        if (!enabled) return WallpaperActivity.Off;
        if (manuallyPaused) return WallpaperActivity.Paused;
        if (locked) return WallpaperActivity.Locked;
        return pauseOnBattery && usingBattery ? WallpaperActivity.OnBattery : WallpaperActivity.Ready;
    }

    internal static Display[] Select(Display[] available, IEnumerable<string> saved)
    {
        var selected = saved.Distinct(StringComparer.OrdinalIgnoreCase)
            .Select(id => available.FirstOrDefault(display => StringComparer.OrdinalIgnoreCase.Equals(display.Id, id)))
            .OfType<Display>()
            .ToArray();
        return selected.Length == 0 ? available.Take(1).ToArray() : selected;
    }

    // Resolve only after selecting connected displays, in desktop coordinates.
    internal static WallpaperLayout ResolveMotion(Display[] selected, WallpaperLayout requested, double? importedAspect = null)
    {
        if (requested != WallpaperLayout.Automatic)
            return requested is WallpaperLayout.Fill or WallpaperLayout.Tile ? WallpaperLayout.Repeat : requested;
        if (selected.Length < 2) return WallpaperLayout.Normal;
        var row = selected.Select(display => display.Bounds).OrderBy(frame => frame.Left).ToArray();
        if (row.Any(frame => frame.Width <= frame.Height || frame.Height <= 0) ||
            row.Zip(row.Skip(1)).Any(pair => Math.Abs(pair.First.Right - pair.Second.Left) > 2))
            return WallpaperLayout.Repeat;

        var bounds = row.Aggregate(Rectangle.Union);
        int overlap = row.Min(frame => frame.Bottom) - row.Max(frame => frame.Top);
        if (overlap < bounds.Height * 0.55) return WallpaperLayout.Repeat;
        double ratio = (double)bounds.Width / bounds.Height;
        bool fits = importedAspect is double aspect
            ? Math.Min(aspect / ratio, ratio / aspect) >= 0.75
            : ratio is >= 2.2 and <= 6.25;
        return fits ? WallpaperLayout.Span : WallpaperLayout.Repeat;
    }

    internal static Surface[] CreateSaver(Display[] displays, bool span, Rectangle? preview = null) =>
        preview is Rectangle bounds
            ? [new Surface(bounds, [])]
            : Create(displays, span ? WallpaperLayout.Span : WallpaperLayout.Repeat);

    internal static Surface[] Create(Display[] displays, WallpaperLayout layout)
    {
        if (displays.Length == 0) return [];
        if (layout != WallpaperLayout.Span)
        {
            var used = layout == WallpaperLayout.Normal ? displays.Take(1) : displays;
            return used.Select(display => new Surface(display.Bounds, [], layout == WallpaperLayout.Normal ? null : display.Id)).ToArray();
        }

        Rectangle bounds = displays.Select(display => display.Bounds).Aggregate(Rectangle.Union);
        var clip = displays.Select(display => new Rectangle(
            display.Bounds.Left - bounds.Left, display.Bounds.Top - bounds.Top,
            display.Bounds.Width, display.Bounds.Height)).ToArray();
        return [new Surface(bounds, clip)];
    }

    internal static bool CanOmitMainWebsite(Display[] available, IEnumerable<string> saved,
        WallpaperLayout layout, IReadOnlyDictionary<string, string>? assignments)
    {
        if (layout is not (WallpaperLayout.Repeat or WallpaperLayout.Fill or WallpaperLayout.Tile)) return false;

        // Keep saved displays covered on reconnect, plus the primary fallback when all are offline.
        string[] ids = saved.ToArray();
        var required = ids.Concat(Select(available, ids).Select(display => display.Id))
            .Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
        return required.Length > 0 && required.All(id =>
            Website.ForDisplay(null, assignments, id, new Size(100, 100)) is not null);
    }
}

/// Keep the desktop's pixel coordinates until the last step, including holes
/// between displays. Resizing the preview never changes the chosen variant.
sealed record MotionPreviewPlan(Display[] Screens, Surface[] Canvases, Rectangle Bounds, string Summary)
{
    internal static MotionPreviewPlan Create(Display[] selected, WallpaperLayout requested, double? aspect, bool one)
    {
        var resolved = WallpaperPlan.ResolveMotion(selected, requested, aspect);
        var screens = one || resolved == WallpaperLayout.Normal ? selected.Take(1).ToArray() : selected;
        var canvases = WallpaperPlan.Create(screens, one ? WallpaperLayout.Normal : resolved);
        var bounds = screens.Length == 0 ? Rectangle.Empty : screens.Select(s => s.Bounds).Aggregate(Rectangle.Union);
        var summary = requested == WallpaperLayout.Automatic ? "Automatic · " : "";
        summary += selected.Length <= 1 || resolved == WallpaperLayout.Normal ? "One display"
            : resolved == WallpaperLayout.Span ? $"Spanning {selected.Length} displays" : $"Repeating on {selected.Length} displays";
        return new(screens, canvases, bounds, selected.Length == 0 ? "Waiting for a display" : summary);
    }

    internal Rectangle Fit(Rectangle frame, Size area)
    {
        if (Bounds.IsEmpty || area.Width <= 0 || area.Height <= 0) return Rectangle.Empty;
        double scale = Math.Min((double)area.Width / Bounds.Width, (double)area.Height / Bounds.Height);
        int X(int x) => (int)Math.Round((area.Width - Bounds.Width * scale) / 2 + (x - Bounds.Left) * scale);
        int Y(int y) => (int)Math.Round((area.Height - Bounds.Height * scale) / 2 + (y - Bounds.Top) * scale);
        return Rectangle.FromLTRB(X(frame.Left), Y(frame.Top), X(frame.Right), Y(frame.Bottom));
    }

    internal static Size PreviewSource(Size canvas) =>
        MotionLibrary.Smallest(MotionLibrary.Best(canvas)) == MotionFormat.Compact ? new Size(3840, 900) : new Size(1920, 1080);
}

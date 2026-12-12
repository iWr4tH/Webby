using System.Drawing;

namespace Webby;

enum WallpaperLayout { Normal, Repeat, Span, Fill, Tile }

record Display(string Id, Rectangle Bounds);
record Surface(Rectangle Bounds, Rectangle[] Clip, string? DisplayId = null);

enum WallpaperActivity { Off, Locked, OnBattery, Ready }

static class WallpaperPlan
{
    internal static bool HasDisplaySelection(IEnumerable<string> saved) =>
        saved.Any(id => !string.IsNullOrWhiteSpace(id));

    internal static WallpaperActivity Activity(bool enabled, bool locked, bool pauseOnBattery, bool usingBattery)
    {
        if (!enabled) return WallpaperActivity.Off;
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

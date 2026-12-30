using System.Drawing;
using System.Text.Json;

namespace Webby;

record WallpaperSettings(string Address, WallpaperLayout Layout, string[] Displays, bool Enabled, Dictionary<string, string>? DisplayWebsites = null,
    bool PauseOnBattery = false, KeepAwake KeepAwake = KeepAwake.Off, string? MotionId = null,
    WallpaperLayout MotionLayout = WallpaperLayout.Automatic, string[]? MotionDisplays = null, string? LastMotionId = null)
{
    internal WallpaperSettings RememberLayout(bool moving, WallpaperLayout layout, Display[] available, string[] checkedIds)
    {
        var ids = checkedIds.ToHashSet(StringComparer.OrdinalIgnoreCase);
        var connected = available.Select(screen => screen.Id).ToHashSet(StringComparer.OrdinalIgnoreCase);
        var previous = moving ? MotionDisplays : Displays;
        // A layout edit or a disconnect alone must not turn a saved subset into follow-all.
        if (previous != null && ids.SetEquals(previous.Where(connected.Contains)))
            return moving ? this with { MotionLayout = layout } : this with { Layout = layout };
        if (moving && ids.SetEquals(connected))
            return this with { MotionLayout = layout, MotionDisplays = null };
        var selected = (previous ?? []).Where(id => !connected.Contains(id) || ids.Contains(id))
            .Concat(checkedIds).Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
        return moving ? this with { MotionLayout = layout, MotionDisplays = selected }
            : this with { Layout = layout, Displays = selected };
    }

    // Committing one source leaves edits to the other in the settings window.
    internal WallpaperSettings ApplySource(WallpaperSettings draft, string? id) =>
        id == null ? this with
        {
            MotionId = null, LastMotionId = MotionId ?? LastMotionId,
            Address = draft.Address, DisplayWebsites = draft.DisplayWebsites, Layout = draft.Layout, Displays = draft.Displays
        } : this with
        {
            MotionId = id, LastMotionId = id, MotionLayout = draft.MotionLayout, MotionDisplays = draft.MotionDisplays
        };

    internal bool CanUseWebsite(Display[] available) =>
        Displays != null && WallpaperPlan.HasDisplaySelection(Displays) && (string.IsNullOrWhiteSpace(Address)
            ? WallpaperPlan.CanOmitMainWebsite(available, Displays, Layout, DisplayWebsites)
            : Website.TryAddress(Address, new Size(100, 100)) != null);

    internal Display[] Selected(Display[] available) =>
        MotionId != null && MotionDisplays == null ? available : WallpaperPlan.Select(available,
            MotionId != null ? MotionDisplays! : Displays ?? []);
}
record WindowSettings(bool ShowInTaskbar = true);
record SaverSettings(string Address, bool Span = false, Dictionary<string, string>? DisplayWebsites = null);

static class Preferences
{
    private static readonly string Folder = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Webby");

    internal static WallpaperSettings Wallpaper() =>
        Read(Path.Combine(Folder, "wallpaper.json"), new WallpaperSettings("", WallpaperLayout.Normal, [], false));
    internal static WindowSettings Window() => Read(Path.Combine(Folder, "window.json"), new WindowSettings());
    internal static void Save(WindowSettings settings) => Write("window.json", settings);
    internal static SaverSettings Saver() => Read(Path.Combine(Folder, "screensaver.json"), new SaverSettings(""));
    internal static void Save(WallpaperSettings settings) => Write("wallpaper.json", settings);
    internal static void Save(SaverSettings settings) => Write("screensaver.json", settings);
    internal static readonly MotionLibrary Movies = new(Path.Combine(Folder, "Motion"));
    internal static string MovieProfile => Path.Combine(Folder, "MovieBrowser");
    internal static string WallpaperProfile => Path.Combine(Folder, "Browser");
    internal static string SaverProfile => Path.Combine(Folder, "SaverBrowser");

    internal static T Read<T>(string path, T fallback) where T : class
    {
        try
        {
            return JsonSerializer.Deserialize<T>(File.ReadAllText(path)) ?? fallback;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException)
        {
            return fallback;
        }
    }

    private static void Write<T>(string name, T value)
    {
        Directory.CreateDirectory(Folder);
        string temporary = Path.Combine(Folder, $".settings-{Guid.NewGuid():N}.tmp");
        try
        {
            File.WriteAllText(temporary, JsonSerializer.Serialize(value));
            File.Move(temporary, Path.Combine(Folder, name), overwrite: true);
        }
        finally
        {
            File.Delete(temporary);
        }
    }
}

using System.Text.Json;

namespace Webby;

record WallpaperSettings(string Address, WallpaperLayout Layout, string[] Displays, bool Enabled, Dictionary<string, string>? DisplayWebsites = null,
    bool PauseOnBattery = false, KeepAwake KeepAwake = KeepAwake.Off, string? MotionId = null,
    WallpaperLayout MotionLayout = WallpaperLayout.Automatic, string[]? MotionDisplays = null)
{
    internal Display[] Selected(Display[] available) =>
        MotionId != null && MotionDisplays == null ? available : WallpaperPlan.Select(available,
            MotionId != null ? MotionDisplays! : Displays ?? []);
}
record SaverSettings(string Address, bool Span = false, Dictionary<string, string>? DisplayWebsites = null);

static class Preferences
{
    private static readonly string Folder = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Webby");

    internal static WallpaperSettings Wallpaper() =>
        Read(Path.Combine(Folder, "wallpaper.json"), new WallpaperSettings("", WallpaperLayout.Normal, [], false));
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

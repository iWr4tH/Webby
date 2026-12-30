using System.Drawing;
using Webby;

static void Expect(bool result, string message)
{
    if (!result) throw new InvalidOperationException(message);
}

Display[] displays = [
    new("primary", new(0, 0, 2560, 1440)),
    new("left", new(-1920, 116, 1920, 1080)),
    new("right", new(2624, -150, 1920, 1080))
];
var selection = WallpaperPlan.Select(displays, ["left", "missing", "right", "left"]);
Expect(WallpaperPlan.HasDisplaySelection(["offline"]), "A saved disconnected display remains a valid selection.");
Expect(!WallpaperPlan.HasDisplaySelection([]), "An enabled wallpaper needs at least one selected display.");
Expect(selection.Select(display => display.Id).SequenceEqual(["left", "right"]), "Selected displays follow saved order without duplicates.");
Expect(WallpaperPlan.Select(displays, ["missing"]).Single() == displays[0], "A disconnected selection falls back to primary.");
Expect(WallpaperPlan.Select(displays, []).Single() == displays[0], "The default is primary.");
Expect(WallpaperPlan.Select([], ["left"]).Length == 0, "A desktop without displays has no surfaces.");
var normal = WallpaperPlan.Create(selection, WallpaperLayout.Normal).Single();
Expect(normal.Bounds == displays[1].Bounds, "Normal uses the first selected screen.");
Expect(normal.DisplayId is null, "Normal ignores display-specific website assignments.");

foreach (var layout in new[] { WallpaperLayout.Repeat, WallpaperLayout.Fill, WallpaperLayout.Tile })
    Expect(WallpaperPlan.Create(selection, layout).Length == 2, $"{layout} uses one surface per selected screen.");

var span = WallpaperPlan.Create(selection, WallpaperLayout.Span).Single();
Expect(span.Bounds == new Rectangle(-1920, -150, 6464, 1346), "Span uses the bounding rectangle including the gap.");
Expect(span.Clip[0] == new Rectangle(0, 266, 1920, 1080), "The left monitor gets local coordinates.");
Expect(span.Clip[1] == new Rectangle(4544, 0, 1920, 1080), "The right monitor gets local coordinates.");
Expect(!span.Clip.Any(rect => rect.Contains(2100, 600)), "A gap stays outside the visible region.");
var hd = new[] { new Display("1", new(0, 0, 1920, 1080)), new Display("2", new(1920, 0, 1920, 1080)), new Display("3", new(3840, 0, 1920, 1080)) };
Expect(WallpaperPlan.Create(hd, WallpaperLayout.Span).Single().Bounds.Size == new Size(5760, 1080), "Three 1080p screens give one 5760 by 1080 viewport.");

var saverSpan = WallpaperPlan.CreateSaver(selection, span: true).Single();
Expect(saverSpan.Bounds == span.Bounds && saverSpan.Clip.SequenceEqual(span.Clip), "The screen saver spans and clips the same monitor arrangement.");
Expect(WallpaperPlan.CreateSaver(selection, span: false).Length == 2, "The default screen saver repeats on each display.");
var saverPreview = new Rectangle(0, 0, 160, 100);
Expect(WallpaperPlan.CreateSaver(selection, span: true, preview: saverPreview).Single().Bounds == saverPreview,
    "The embedded screen saver preview uses the Windows preview size.");
Expect(WallpaperPlan.CreateSaver([], span: true).Length == 0, "The full-screen saver tolerates no displays.");

Expect(Website.TryAddress("https://example.org/[[screenWidth]]?h=[[screenHeight]]", new Size(5760, 1080))?.AbsoluteUri ==
    "https://example.org/5760?h=1080", "Viewport dimensions replace the templates.");
Expect(Website.TryAddress(" https://example.org ")?.Host == "example.org", "A complete website address is accepted.");
Expect(Website.CanSaveScreenSaver("https://example.org", span: true), "Span accepts a valid main screen saver website.");
Expect(!Website.CanSaveScreenSaver("", span: true), "Span requires a main screen saver website for save, preview, and install.");
Expect(Website.CanSaveScreenSaver("", span: false), "Repeat can use per-display screen saver websites without a main website.");
Expect(!Website.CanSaveScreenSaver("invalid", span: false), "A nonblank invalid screen saver website is rejected.");
Expect(Website.TryAddress("https://u:p@example.org") is null && Website.TryAddress("file:///index.html") is null, "Embedded credentials and non-web schemes are rejected.");
var displayWebsites = new Dictionary<string, string> { ["left"] = "https://left.example", ["right"] = "https://right.example", ["bad"] = "file:///x" };
Expect(Website.ForDisplay("", displayWebsites, normal.DisplayId, new Size(1920, 1080)) is null,
    "Normal does not use a display assignment when the main website is blank.");
Expect(Website.ForDisplay("https://shared.example", displayWebsites, "LEFT", new Size(1920, 1080))?.Host == "left.example", "A display uses its assigned website.");
Expect(Website.ForDisplay("https://shared.example", displayWebsites, "right", new Size(1920, 1080))?.Host == "right.example", "Two displays can use different websites.");
Expect(Website.ForDisplay("https://shared.example", displayWebsites, null, new Size(5760, 1080))?.Host == "shared.example", "Span uses the shared website.");
Expect(Website.ForDisplay("https://shared.example", displayWebsites, "bad", Size.Empty)?.Host == "shared.example", "An invalid display override falls back.");
var assignmentOnly = new Dictionary<string, string>
{
    ["left"] = "https://left.example", ["right"] = "https://right.example", ["primary"] = "https://primary.example",
    ["offline"] = "https://offline.example"
};
foreach (var layout in new[] { WallpaperLayout.Repeat, WallpaperLayout.Fill, WallpaperLayout.Tile })
{
    Expect(WallpaperPlan.CanOmitMainWebsite(displays, ["left", "right"], layout, assignmentOnly),
        $"{layout} accepts a valid assigned site for every selected display without a main website.");
    Expect(!WallpaperPlan.CanOmitMainWebsite(displays, ["left", "right"], layout,
        new Dictionary<string, string> { ["left"] = "https://left.example" }),
        $"{layout} rejects a missing selected-display assignment.");
    Expect(WallpaperPlan.CanOmitMainWebsite(displays, ["left", "offline"], layout, assignmentOnly),
        $"{layout} accepts assignments for disconnected saved displays.");
    Expect(!WallpaperPlan.CanOmitMainWebsite(displays, ["left", "offline"], layout,
        new Dictionary<string, string> { ["left"] = "https://left.example" }),
        $"{layout} rejects a missing disconnected-display assignment.");
    Expect(WallpaperPlan.CanOmitMainWebsite(displays, [], layout, assignmentOnly),
        $"{layout} validates the primary display when the selection falls back.");
    Expect(!WallpaperPlan.CanOmitMainWebsite(displays, [], layout,
        new Dictionary<string, string> { ["left"] = "https://left.example" }),
        $"{layout} rejects missing coverage of the fallback primary display.");
}
Expect(!WallpaperPlan.CanOmitMainWebsite(displays, ["left"], WallpaperLayout.Normal, assignmentOnly),
    "Normal rejects assignment-only settings.");
Expect(!WallpaperPlan.CanOmitMainWebsite(displays, ["left"], WallpaperLayout.Span, assignmentOnly),
    "Span rejects assignment-only settings.");
Expect(!WallpaperPlan.CanOmitMainWebsite(displays, ["left", "right"], WallpaperLayout.Repeat,
    new Dictionary<string, string> { ["left"] = "https://left.example", ["right"] = "file:///invalid" }),
    "Invalid assigned addresses do not count as website coverage.");
Expect(Launch.Parse([], false).Mode == RunMode.Settings && Launch.Parse([], true).Mode == RunMode.ConfigureSaver, "The executable and saver have different startup defaults.");
Expect(Launch.Parse(["/S"], true).Mode == RunMode.RunSaver, "Windows can start the saver.");
Expect(Launch.Parse(["/p", "42"], true) == new Launch(RunMode.PreviewSaver, 42), "The preview can use the provided window.");
Expect(Launch.Parse(["/c:42"], true) == new Launch(RunMode.ConfigureSaver, 42), "Configuration can be owned by a Windows dialog.");
Expect(Launch.Parse(["/p:0"], true).Mode == RunMode.Invalid, "Invalid preview handles cannot start a full-screen saver.");
Expect(Launch.Parse(["--background"], false).Mode == RunMode.Background, "Login starts without opening settings.");
Expect(Launch.Parse(["--background"], true).Mode == RunMode.Invalid, "The screen saver cannot start wallpaper at login.");
Expect(Launch.Parse(["--background", "1"], false).Mode == RunMode.Invalid, "Background mode accepts no extra argument.");
Expect(WallpaperPlan.Activity(true, true, false, false) == WallpaperActivity.Locked, "Lock pauses an enabled wallpaper.");
Expect(WallpaperPlan.Activity(true, false, true, true) == WallpaperActivity.OnBattery, "Battery pause applies when enabled.");
Expect(WallpaperPlan.Activity(true, false, false, true) == WallpaperActivity.Ready, "Battery use keeps wallpaper when pause is off.");
Expect(WallpaperPlan.Activity(true, false, true, false) == WallpaperActivity.Ready, "Restored power allows wallpaper.");
Expect(WallpaperPlan.Activity(false, false, false, false) == WallpaperActivity.Off, "Power and unlock cannot override manual off.");
var scaled = new Size(3840, 2160);
Expect(BrowserViewport.CssSize(scaled, 1.5, WallpaperLayout.Repeat) == new Size(2560, 1440), "Repeat uses the scaled monitor’s CSS viewport.");
Expect(BrowserViewport.CssSize(scaled, 2, WallpaperLayout.Span) == scaled, "Span retains one common physical-pixel canvas.");
var saved = new[] { "left", "right" };
var disconnected = displays.Where(display => display.Id != "right").ToArray();
Expect(WallpaperPlan.Create(WallpaperPlan.Select(disconnected, saved), WallpaperLayout.Repeat).Length == 1, "Disconnect keeps the remaining selected display.");
Expect(WallpaperPlan.Create(WallpaperPlan.Select(displays, saved), WallpaperLayout.Repeat).Length == 2, "A reconnect restores the saved selection.");
Expect(BrowserViewport.UsesDisplayScale(WallpaperLayout.Repeat), "Repeat follows the monitor DPI.");
Expect(!BrowserViewport.UsesDisplayScale(WallpaperLayout.Span), "Span keeps the same scale across the canvas.");

Expect(KeepAwakeState.ExecutionState(KeepAwake.Off) == KeepAwakeState.Continuous, "Off releases any earlier keep-awake request.");
Expect(KeepAwakeState.ExecutionState(KeepAwake.System) == (KeepAwakeState.Continuous | KeepAwakeState.SystemRequired),
    "Keeping the computer awake still lets the display sleep.");
Expect((KeepAwakeState.ExecutionState(KeepAwake.SystemAndDisplay) & KeepAwakeState.DisplayRequired) != 0, "The display option keeps the display on.");

var releases = """
[
  {"tag_name":"v0.3.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-0.3.0-Windows-x64.zip","state":"uploaded"}]},
  {"tag_name":"v0.4.0","draft":true,"prerelease":false,"assets":[{"name":"Webby-0.4.0-Windows-x64.zip","state":"uploaded"}]},
  {"tag_name":"v0.3.1","draft":false,"prerelease":true,"assets":[{"name":"Webby-0.3.1-Windows-arm64.zip","state":"uploaded"}]},
  {"tag_name":"v0.3.2","draft":false,"prerelease":false,"assets":[{"name":"Webby-0.3.2-Windows-x64.zip","state":"created"}]},
  {"tag_name":"v999999999999999999999.0.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-999999999999999999999.0.0-Windows-x64.zip","state":"uploaded"}]},
  {"tag_name":"release/0.9.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-0.9.0-Windows-x64.zip","state":"uploaded"}]},
  {"tag_name":"v0.3.0","draft":false,"prerelease":false,"assets":[{"name":"Webby-0.3.0-Windows-x64.msi","state":"uploaded"}]}
]
""";
var update = Updates.FindResult(releases, new Version(0, 2, 0), "x64").Update;
Expect(update is not null && update.Version == new Version(0, 3, 0), "The highest newer uploaded x64 release is selected.");
Expect(update!.Download.AbsoluteUri == "https://github.com/iWr4tH/Webby/releases/download/v0.3.0/Webby-0.3.0-Windows-x64.zip", "The download URL uses the official release path and expected asset name.");
Expect(Updates.FindResult(releases, new Version(0, 3, 0), "x64").Update is null, "Equal releases are not offered.");
Expect(Updates.FindResult(releases, new Version(0, 3, 0), "arm64").Update?.Version == new Version(0, 3, 1), "Preview releases are accepted when the matching architecture asset is uploaded.");
Expect(Updates.FindResult(releases, new Version(0, 2, 0), "arm64").Update?.Version == new Version(0, 3, 1), "Wrong architecture assets do not block a compatible release.");
Expect(Updates.FindResult(releases, new Version(0, 3, 0), "x64").Update is null, "Missing, wrong-state, and malformed assets are rejected.");
Expect(Updates.FindResult(releases, new Version(0, 3, 0), "x64").HasNewerRelease, "A newer release without a compatible uploaded asset is distinguished from being up to date.");
Expect(Updates.FindResult("[{\"tag_name\":\"v01.2.3\",\"draft\":false,\"prerelease\":false,\"assets\":[]}]", new Version(0, 0, 0), "x64").Update is null,
    "Noncanonical leading-zero versions are rejected.");

var preferencesFolder = Directory.CreateTempSubdirectory("webby-test-");
try
{
    var wallpaperFile = Path.Combine(preferencesFolder.FullName, "wallpaper.json");
    var wallpaperDefaults = new WallpaperSettings("", WallpaperLayout.Normal, [], false);
    File.WriteAllText(wallpaperFile, """{"Address":"https://example.org/","Layout":1,"Displays":["left"],"Enabled":true}""");
    var oldWallpaper = Preferences.Read(wallpaperFile, wallpaperDefaults);
    Expect(oldWallpaper is { Enabled: true, PauseOnBattery: false } && oldWallpaper.Displays.SequenceEqual(["left"]),
        "An upgrade keeps wallpaper and display selection with battery pause off.");
    File.WriteAllText(wallpaperFile, """{"Address":"https://example.org/","Layout":1,"Displays":["left"],"Enabled":true,"PauseOnBattery":true}""");
    Expect(Preferences.Read(wallpaperFile, wallpaperDefaults).PauseOnBattery, "Saved battery pause survives reload.");
    Expect(oldWallpaper.KeepAwake == KeepAwake.Off, "An upgrade leaves keep awake off.");
    File.WriteAllText(wallpaperFile, """{"Address":"","Layout":0,"Displays":[],"Enabled":false,"KeepAwake":2}""");
    Expect(Preferences.Read(wallpaperFile, wallpaperDefaults).KeepAwake == KeepAwake.SystemAndDisplay, "Saved keep awake survives reload.");

    var file = Path.Combine(preferencesFolder.FullName, "screensaver.json");
    var defaults = new SaverSettings("");
    Expect(Preferences.Read(file, defaults) == defaults, "A clean install starts with no site and Span off.");
    File.WriteAllText(file, """{"Address":"https://example.org/"}""");
    var upgraded = Preferences.Read(file, defaults);
    Expect(upgraded is { Address: "https://example.org/", Span: false, DisplayWebsites: null },
        "Older settings retain the address and get safe defaults for new options.");
    File.WriteAllText(file, """{"Address":"https://example.org/","Span":true,"DisplayWebsites":{"left":"https://left.example/"}}""");
    var current = Preferences.Read(file, defaults);
    Expect(current.Span && current.DisplayWebsites?["left"] == "https://left.example/",
        "Current settings preserve Span and saved display websites.");
    File.WriteAllText(file, "{");
    Expect(Preferences.Read(file, defaults) == defaults, "A damaged config falls back to defaults.");
}
finally
{
    preferencesFolder.Delete(recursive: true);
}
string problemAddress = ProblemReport.Address("0.3.1 (Windows, x64)", "Windows 11 (10.0.26100, ARM64)");
var problemUri = new Uri(problemAddress);
Expect(problemUri.Scheme == "https" && problemUri.Host == "github.com" && problemUri.AbsolutePath == "/iWr4tH/Webby/issues/new",
    "Report a Problem opens the repository's new issue page.");
var problemQuery = problemUri.Query.TrimStart('?').Split('&').Select(pair => pair.Split('=', 2))
    .ToDictionary(pair => pair[0], pair => Uri.UnescapeDataString(pair[1]));
Expect(problemQuery["title"] == "Problem report" && problemQuery["labels"] == "bug", "The issue has a title and the bug label.");
Expect(problemQuery["body"].StartsWith("**Describe the problem**\n\n\n\n**Info**"), "The description starts empty.");
Expect(problemQuery["body"].Contains("- Webby version: 0.3.1 (Windows, x64)\n- Operating system: Windows 11 (10.0.26100, ARM64)\n"),
    "The body includes the app and Windows versions.");
Expect(!problemAddress.Contains(' ') && !problemAddress.Contains('\n') && !problemAddress.Contains('+'), "The title and body are percent-encoded.");
Expect(ProblemReport.Body("a+b&c", "x").Contains("a+b&c") && ProblemReport.Address("a+b&c#", "x").Contains("a%2Bb%26c%23"),
    "Reserved characters survive encoding.");
Expect(ProblemReport.System(new Version(10, 0, 19045, 0), System.Runtime.InteropServices.Architecture.X64) == "Windows 10 (10.0.19045, x64)",
    "Windows 10 is named by its build.");
Expect(ProblemReport.System(new Version(10, 0, 26100, 0), System.Runtime.InteropServices.Architecture.Arm64) == "Windows 11 (10.0.26100, ARM64)",
    "Windows 11 is named by its build.");
Expect(ProblemReport.AppVersion(new Version(0, 3, 1, 0), System.Runtime.InteropServices.Architecture.Arm64) == "0.3.1 (Windows, ARM64)",
    "The app version names the Windows build's processor.");
Console.WriteLine("Windows geometry, scaling, preferences, address, problem report, and screen saver argument tests passed.");

var recovery = new PageRecovery();
Expect(recovery.NextDelay(0, false) == 0, "No retries for cancellations or certificate errors.");
Expect(recovery.NextDelay(0, true) == 10, "A connection failure starts a short retry.");
Expect(recovery.NextDelay(502, false) == 30, "Back off for a gateway failure.");
Expect(recovery.NextDelay(503, false) == 60 && recovery.NextDelay(504, false) == 60, "Bound the interval.");
Expect(recovery.NextDelay(401, true) == 0 && recovery.NextDelay(404, false) == 0, "Do not retry permanent errors.");
recovery.Reset();
Expect(recovery.NextDelay(503, false) == 10, "A new page starts fresh.");
Console.WriteLine("Page recovery tests passed.");

var motionRoot = Directory.CreateTempSubdirectory();
try
{
    var movies = new MotionLibrary(Path.Combine(motionRoot.FullName, "library"));
    // Pin IDs, titles and order independently of the manifest and the app's resource filter.
    MotionClip[] catalog = [
        new("Fjord", "Northern Fjord"), new("Orbit", "Orbital Dawn"),
        new("Meadow", "Summer Rise"), new("Turtle", "Astral Tide"),
        new("Neon", "Lumen District"), new("Meridian", "Brass Meridian"),
        new("Cirrus", "Sky Cathedral"), new("Grove", "Viridian Falls"),
        new("Rain", "Rain on Glass"), new("Swell", "Glass Swell"),
        new("Selene", "Mare Alba"), new("Vault", "Deepworks"),
        new("Coupe", "Second Shift"), new("Pulse", "Signal Garden"),
        new("Mica", "Mica"), new("Koi", "Brocade Pond"),
        new("Ochre", "Saffron Gate"), new("Drift", "Lantern Drift"),
        new("Tram", "Last Tram"), new("Beacon", "Beacon Point"),
        new("Poppy", "Ember Bloom"), new("Flotilla", "Paper Fleet")
    ];
    Expect(MotionLibrary.Illustrations.SequenceEqual(catalog.Skip(2)), "Illustration IDs and titles in gallery order.");
    string[] suffixes = [".mp4", "QHD.mp4", "UHD.mp4", "Compact.mp4", "Panorama.mp4", "Wide.mp4", ".jpg", "Compact.jpg"];
    foreach (var scene in MotionLibrary.Illustrations)
    {
        var names = suffixes.Select(suffix => "Motion." + scene.Id + suffix).ToHashSet();
        Expect(MotionLibrary.Available(scene, names), "Complete illustration is available.");
        foreach (var name in names)
            Expect(!MotionLibrary.Available(scene, names.Except([name]).ToHashSet()), "Hide incomplete illustrations.");
    }
    bool staging = args.SequenceEqual(["--allow-partial"]);
    var resources = typeof(MotionLibrary).Assembly.GetManifestResourceNames().ToHashSet(StringComparer.Ordinal);
    bool Complete(MotionClip clip) => suffixes.All(suffix => resources.Contains("Motion." + clip.Id + suffix));
    var requiredClips = catalog.Where((clip, index) => !staging || index < 2 || Complete(clip)).ToArray();
    var missing = requiredClips.Where(clip => !Complete(clip)).Select(clip => clip.Id).ToArray();
    if (missing.Length > 0)
    {
        Console.Error.WriteLine($"Missing or incomplete scenes: {string.Join(", ", missing)}.");
        Environment.ExitCode = 1;
        return;
    }
    Expect(MotionLibrary.Bundled.SequenceEqual(requiredClips), "Exact built-in IDs and titles in gallery order.");
    Console.WriteLine($"Verified {requiredClips.Length} of {catalog.Length} built-ins in gallery order{(staging ? " (staging)" : "")}.");
    Expect(movies.Find("../Orbit") == null && movies.Find(Guid.NewGuid().ToString("N")) == null, "Reject invalid IDs.");
    Expect(MotionLibrary.Effective(WallpaperLayout.Fill, "Orbit") == WallpaperLayout.Repeat
        && MotionLibrary.Effective(WallpaperLayout.Tile, null) == WallpaperLayout.Tile
        && MotionLibrary.Effective(WallpaperLayout.Span, "Fjord") == WallpaperLayout.Span, "Video layouts leave websites alone.");
    foreach (var clip in MotionLibrary.Bundled)
    {
        var page = movies.Prepare(clip.Id);
        Expect(page.Address.Host.EndsWith(".webby.invalid") && page.Address.AbsolutePath == "/player.html", "Local player URL.");
        var previewA = page.ForPreview();
        var previewB = page.ForPreview();
        Expect(previewA.Folder == page.Folder && previewA.Address.Host == page.Address.Host && previewA != previewB,
            "Repeated selections keep folder isolation with a fresh request.");
        Expect(previewB.Playback(previewA.Address.AbsoluteUri, "Playing 1920x1080" + previewA.Address.Query) == null
            && previewB.Playback(previewB.Address.AbsoluteUri, "Unavailable" + previewA.Address.Query) == null,
            "Late playback messages cannot enable Set or reject a newer selection.");
        Expect(previewB.Playback(previewB.Address.AbsoluteUri, "Playing 1920x1080" + previewB.Address.Query) == new Size(1920, 1080)
            && previewB.Playback(previewB.Address.AbsoluteUri, "Unavailable" + previewB.Address.Query) == Size.Empty
            && page.Playback(page.Address.AbsoluteUri, "Playing 3840x900") == new Size(3840, 900), "Recognize preview and desktop status.");
        using var bundled = MotionLibrary.Resource(clip.Id + ".mp4");
        using var poster = MotionLibrary.Resource(clip.Id + ".jpg");
        using var compactPoster = MotionLibrary.Resource(clip.Id + "Compact.jpg");
        Expect(compactPoster.Length > 1024 && !clip.Imported && movies.Find(clip.Id) == clip, "Panoramic poster and lookup.");
        var file = Path.Combine(page.Folder, "loop.mp4");
        Expect(poster.Length > 1024 && bundled.Length == new FileInfo(file).Length && bundled.Length > 1024, "Embedded movie and poster.");
        Expect(File.ReadAllText(Path.Combine(page.Folder, "player.html")).Contains("autoplay muted loop"), "Silent loop markup.");
        var imported = movies.Stage(file, CancellationToken.None);
        Expect(movies.Find(imported.Id) == null && movies.Imports().Length == 0, "A copy awaiting playback is not a wallpaper.");
        var staged = movies.PreparePending(imported);
        Expect(staged.Address.Host != page.Address.Host && staged.Folder != page.Folder, "Validation stays isolated.");
        movies.Commit(imported, new Size(6000, 1800));
        Expect(movies.Imports().Single() == imported && movies.Find(imported.Id) == imported, "Round-trip imported clip.");
        Expect(movies.Prepare(imported.Id).Folder != page.Folder, "Import uses its own folder.");
        Expect(movies.ImportedAspect(imported.Id) == 6000.0 / 1800, "Import remembers its playback dimensions.");
        var panorama = movies.Prepare(clip.Id, new Size(6000, 1800));
        var high = movies.Prepare(clip.Id, new Size(3840, 2160));
        Expect(panorama.Folder != page.Folder && high.Folder != page.Folder && high.Folder != panorama.Folder,
            "Concurrently active formats never overwrite each other.");
        var intermediate = movies.Prepare(clip.Id, new Size(6400, 1440));
        var center = movies.Prepare(clip.Id, new Size(2560, 1440));
        foreach (var option in new[] { (panorama, "Wide", "Compact"), (high, "UHD", ""),
            (intermediate, "Panorama", "Compact"), (center, "QHD", "") })
        {
            using var full = MotionLibrary.Resource(clip.Id + option.Item2 + ".mp4");
            using var small = MotionLibrary.Resource(clip.Id + option.Item3 + ".mp4");
            Expect(new FileInfo(Path.Combine(option.Item1.Folder, "loop.mp4")).Length == full.Length &&
                new FileInfo(Path.Combine(option.Item1.Folder, "fallback.mp4")).Length == small.Length,
                "Each fallback keeps the original framing.");
        }
        movies.Remove(imported);
        movies.Remove(clip);
        Expect(movies.Imports().Length == 0 && File.Exists(file), "Removing a copy preserves the source and stock clips.");
    }
    string invalid = Path.Combine(motionRoot.FullName, "invalid.mp4");
    File.WriteAllText(invalid, "this is no video file");
    try { movies.Stage(invalid, CancellationToken.None); throw new InvalidOperationException("Invalid MP4 accepted."); }
    catch (IOException) { Expect(movies.Imports().Length == 0, "No incomplete copy."); }
    File.WriteAllBytes(invalid, "0000ftypfake MP4"u8.ToArray());
    var rejected = movies.Stage(invalid, CancellationToken.None);
    var pending = movies.PreparePending(rejected);
    try { movies.Commit(rejected, Size.Empty); throw new InvalidOperationException("Accepted missing video dimensions."); }
    catch (IOException) { Expect(movies.Imports().Length == 0, "A damaged video never becomes a saved import."); }
    movies.Discard(rejected);
    Expect(!Directory.Exists(pending.Folder) && File.Exists(invalid), "Closing before validation discards just the copy.");
    var interrupted = movies.Stage(invalid, CancellationToken.None);
    var folder = movies.PreparePending(interrupted).Folder;
    File.SetLastWriteTimeUtc(Path.Combine(folder, "title.pending"), DateTime.UtcNow.AddDays(-2));
    movies.CleanInterruptedImports();
    Expect(!Directory.Exists(folder), "Interrupted staging folders can be recovered.");
    try { movies.Stage(invalid, new CancellationToken(true)); throw new InvalidOperationException("Copied after cancellation."); }
    catch (OperationCanceledException) { Expect(movies.Imports().Length == 0, "Cancelled copy stays out of the library."); }
    var windowPath = Path.Combine(motionRoot.FullName, "window.json");
    Expect(Preferences.Read(windowPath, new WindowSettings()).ShowInTaskbar, "Existing installs show Settings in the taskbar.");
    foreach (bool visible in new[] { false, true })
    {
        File.WriteAllText(windowPath, System.Text.Json.JsonSerializer.Serialize(new WindowSettings(visible)));
        Expect(Preferences.Read(windowPath, new WindowSettings(!visible)).ShowInTaskbar == visible,
            "Taskbar visibility survives a relaunch independently of playback.");
    }
    var old = System.Text.Json.JsonSerializer.Deserialize<WallpaperSettings>("""{"Address":"https://example.org","Layout":0,"Displays":[],"Enabled":true}""");
    Expect(old != null && old.MotionId == null && old.Address == "https://example.org", "Old settings default to websites.");
    var updated = old! with { MotionId = "Fjord" };
    var savedMovie = System.Text.Json.JsonSerializer.Serialize(updated);
    Expect(System.Text.Json.JsonSerializer.Deserialize<WallpaperSettings>(savedMovie) is { MotionId: "Fjord", Address: "https://example.org" },
        "Selecting a clip preserves the website.");
}
finally { motionRoot.Delete(recursive: true); }
Console.WriteLine("Motion library and preferences passed.");

var row = new[] { hd[2], hd[0], hd[1] };
var auto = WallpaperLayout.Automatic;
Expect(WallpaperPlan.ResolveMotion([hd[1]], auto) == WallpaperLayout.Normal, "A single display uses the whole scene.");
Expect(WallpaperPlan.ResolveMotion(row, auto) == WallpaperLayout.Span, "Scan by position, independent of display order.");
Expect(WallpaperPlan.ResolveMotion([hd[0], hd[1]], auto) == WallpaperLayout.Span, "A pair gets a panorama.");
Expect(WallpaperPlan.ResolveMotion([hd[0], hd[2]], auto) == WallpaperLayout.Repeat, "Don't span a gap.");
Expect(WallpaperPlan.ResolveMotion([hd[0], new("other", new Rectangle(-1920, -100, 1920, 1080))], auto)
    == WallpaperLayout.Span, "An offset landscape row works across negative coordinates.");
Expect(WallpaperPlan.ResolveMotion([hd[0], new("other", new Rectangle(0, 1080, 1920, 1080))], auto)
    == WallpaperLayout.Repeat, "Stacked screens stay independent.");
Expect(WallpaperPlan.ResolveMotion([hd[0], new("other", new Rectangle(1920, 0, 1080, 1920))], auto)
    == WallpaperLayout.Repeat, "Mixed orientation stays independent.");
Expect(WallpaperPlan.ResolveMotion(row, auto, 16.0 / 9) == WallpaperLayout.Repeat, "Avoid severe import crops.");
Expect(WallpaperPlan.ResolveMotion(row, auto, 5.3) == WallpaperLayout.Span, "Wide imports can span.");
Expect(WallpaperPlan.ResolveMotion(row, WallpaperLayout.Span, 16.0 / 9) == WallpaperLayout.Span, "Honor manual override.");
Expect(MotionLibrary.Best(new Size(1920, 1080)) == MotionFormat.HD && MotionLibrary.Best(new Size(3840, 2160)) == MotionFormat.UHD
    && MotionLibrary.Best(new Size(3840, 900)) == MotionFormat.Compact, "Select by pixel demand and aspect ratio.");
Expect(MotionLibrary.Best(new Size(2560, 1440)) == MotionFormat.QHD
    && MotionLibrary.Best(new Size(2561, 1440)) == MotionFormat.UHD
    && MotionLibrary.Best(new Size(2560, 1441)) == MotionFormat.UHD, "Fit the center display without unnecessary 4K decode.");
foreach (var canvas in new[] { new Size(6400, 1440), new Size(5760, 1080), new Size(6400, 1500), new Size(3840, 1080) })
    Expect(MotionLibrary.Best(canvas) == MotionFormat.Panorama && MotionPreviewPlan.PreviewSource(canvas) == new Size(3840, 900),
        "The intermediate span uses its own movie and keeps the compact preview.");
foreach (var canvas in new[] { new Size(6000, 1800), new Size(6401, 1440), new Size(7680, 1440), new Size(6400, 1501) })
    Expect(MotionLibrary.Best(canvas) == MotionFormat.Wide, "Choose full panorama.");
var autoSettings = new WallpaperSettings("", WallpaperLayout.Normal, ["1"], true, MotionId: "Orbit");
Expect(autoSettings.MotionLayout == auto && autoSettings.Selected(hd).Length == 3, "New movie selection follows every display.");
Expect(autoSettings.Selected([hd[0]]).Length == 1 && autoSettings.Selected(hd).Length == 3, "Dock and undock.");
Expect((autoSettings with { MotionDisplays = ["2"] }).Selected(hd).Single().Id == "2", "Manual movie selection.");
Expect((autoSettings with { MotionId = null }).Selected(hd).Single().Id == "1", "Restore website selections.");
Console.WriteLine("Automatic layout and resolution selection passed.");

Display[] staggered = [
    new("left", new(-1920, 360, 1920, 1080)),
    new("center", new(0, 0, 2560, 1440)),
    new("right", new(2560, 360, 1920, 1080))
];
var gallery = MotionPreviewPlan.Create(staggered, auto, null, false);
var area = new Size(640, 144);
Expect(gallery.Canvases.Length == 1 && gallery.Summary == "Automatic · Spanning 3 displays", "Preview uses resolved layout.");
Expect(gallery.Fit(staggered[0].Bounds, area) == new Rectangle(0, 36, 192, 108)
    && gallery.Fit(staggered[1].Bounds, area) == new Rectangle(192, 0, 256, 144)
    && gallery.Fit(staggered[2].Bounds, area) == new Rectangle(448, 36, 192, 108), "Proportional bottom-aligned preview.");
var compare = MotionPreviewPlan.Create(staggered, auto, null, true);
Expect(compare.Bounds == staggered[0].Bounds && compare.Summary == gallery.Summary, "One-display comparison leaves the applied plan intact.");
var gap = MotionPreviewPlan.Create([hd[0], hd[2]], auto, null, false);
Expect(gap.Canvases.Length == 2 && gap.Fit(hd[2].Bounds, new Size(960, 180)).Left == 640, "Keep the missing screen's gap.");
Expect(MotionPreviewPlan.Create(staggered, auto, 16.0 / 9, false).Canvases.Length == 3, "Repeat a standard import.");
Expect(MotionPreviewPlan.Create(staggered, WallpaperLayout.Normal, null, false).Screens.Length == 1, "One display honors selection order.");
Expect(MotionPreviewPlan.Create([], auto, null, false).Canvases.Length == 0, "No preview controller with no screens.");
Expect(MotionPreviewPlan.PreviewSource(gallery.Bounds.Size) == new Size(3840, 900)
    && MotionPreviewPlan.PreviewSource(staggered[1].Bounds.Size) == new Size(1920, 1080), "Preview uses the smaller matching variant.");
var applied = new WallpaperSettings("https://example.org", WallpaperLayout.Normal, ["1"], true, MotionId: "Fjord");
Expect(WallpaperPlan.Activity(true, false, true, false, true) == WallpaperActivity.Paused,
    "Unlocking or restoring power cannot override a tray pause.");
Expect(WallpaperPlan.Activity(true, false, true, true, false) == WallpaperActivity.OnBattery,
    "Tray resume still honors battery pause.");
Expect(WallpaperPlan.Activity(true, true, false, false, false) == WallpaperActivity.Locked,
    "Tray resume still honors lock.");
Expect(applied.CanUseWebsite(hd) && !(applied with { Address = "" }).CanUseWebsite(hd)
    && !(applied with { Displays = [] }).CanUseWebsite(hd)
    && !(applied with { Address = "file:///x" }).CanUseWebsite(hd), "Tray requires a usable saved site.");
var assignedOnly = applied with { Address = "", Layout = WallpaperLayout.Repeat,
    DisplayWebsites = new() { ["1"] = "https://example.org" } };
Expect(assignedOnly.CanUseWebsite(hd) && !(assignedOnly with { Layout = WallpaperLayout.Span }).CanUseWebsite(hd),
    "Only per-display layouts can use assignments alone from the tray.");
var edits = applied.RememberLayout(true, WallpaperLayout.Repeat, hd, ["2"])
    .RememberLayout(false, WallpaperLayout.Span, hd, ["1", "3"]) with { Address = "https://new.example", DisplayWebsites = displayWebsites };
var changed = applied.ApplySource(edits, "Orbit");
Expect(changed.MotionId == "Orbit" && changed.MotionLayout == WallpaperLayout.Repeat && changed.Selected(hd).Single() == hd[1]
    && changed.Address == applied.Address && changed.DisplayWebsites == null && changed.Layout == applied.Layout,
    "Set commits motion without committing pending website changes.");
var traySite = changed.ApplySource(changed, null);
var trayScene = traySite.ApplySource(traySite, "Fjord");
Expect(traySite.LastMotionId == "Orbit" && traySite.MotionId == null && traySite.Address == applied.Address
    && trayScene.MotionLayout == changed.MotionLayout && trayScene.MotionDisplays == changed.MotionDisplays
    && trayScene.Displays == applied.Displays, "Tray switches reuse saved settings for each source.");
var restored = changed.ApplySource(edits, null);
Expect(restored.MotionId == null && restored.LastMotionId == "Orbit" && restored.MotionDisplays!.Single() == "2"
    && restored.Layout == WallpaperLayout.Span && restored.Displays.SequenceEqual(["1", "3"]) && restored.Address == edits.Address,
    "Returning to a website preserves motion and applies website edits.");
Expect(edits.RememberLayout(true, auto, hd, ["1", "2", "3"]).MotionDisplays == null, "Follow new displays after checking all.");
Expect(edits.RememberLayout(true, auto, [hd[0]], []).MotionDisplays!.Single() == "2", "Keep a disconnected choice.");
Expect(edits.RememberLayout(true, auto, [hd[1]], ["2"]).MotionDisplays!.Single() == "2",
    "Disconnecting the other displays does not silently opt into follow-all.");
Console.WriteLine("Gallery geometry and independent source drafts passed.");
await MotionCoverageTests.RunAsync();

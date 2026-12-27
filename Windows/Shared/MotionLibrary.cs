using System.Drawing;
using System.Globalization;

namespace Webby;

sealed record MotionClip(string Id, string Title)
{
    public override string ToString() => Title;
    internal bool Imported => Guid.TryParseExact(Id, "N", out _);
}

sealed record MoviePage(string Folder, Uri Address)
{
    internal MoviePage ForPreview() => this with { Address = new Uri(Address, "?preview=" + Guid.NewGuid().ToString("N")) };

    // null means an unrelated event. Empty means the requested clip failed.
    internal Size? Playback(string source, string title)
    {
        if (source != Address.AbsoluteUri || !title.EndsWith(Address.Query, StringComparison.Ordinal)) return null;
        title = title[..^Address.Query.Length];
        if (title == "Unavailable") return Size.Empty;
        if (!title.StartsWith("Playing ", StringComparison.Ordinal)) return null;
        var size = title[8..].Split('x');
        return size.Length == 2 && int.TryParse(size[0], out int width) && int.TryParse(size[1], out int height)
            && width > 0 && height > 0 ? new Size(width, height) : Size.Empty;
    }
}

enum MotionFormat { HD, QHD, UHD, Compact, Panorama, Wide }

/// Only Webby's own per-clip folder is made available to the isolated video player.
/// A preference contains an opaque ID, never a URL or an arbitrary file path.
sealed class MotionLibrary(string root)
{
    internal static readonly MotionClip[] Illustrations = ReadIllustrations();
    internal static readonly MotionClip[] Bundled = AvailableClips();

    private static MotionClip[] ReadIllustrations()
    {
        try
        {
            using var stream = Resource("Illustrations.json");
            return System.Text.Json.JsonSerializer.Deserialize<MotionClip[]>(stream, System.Text.Json.JsonSerializerOptions.Web) ?? [];
        }
        catch (Exception error) when (error is IOException or System.Text.Json.JsonException)
        {
            // Leave the originals and imports usable if the catalog is missing or damaged.
            return [];
        }
    }

    private static MotionClip[] AvailableClips()
    {
        // Check names once. Only the player extracts a selected variant.
        var files = typeof(MotionLibrary).Assembly.GetManifestResourceNames().ToHashSet(StringComparer.Ordinal);
        return [
            new("Fjord", "Northern Fjord"), new("Orbit", "Orbital Dawn"),
            .. Illustrations.Where(clip => Available(clip, files))
        ];
    }

    internal static bool Available(MotionClip clip, IReadOnlySet<string> files)
    {
        string stem = "Motion." + clip.Id;
        return files.Contains(stem + ".jpg") && files.Contains(stem + "Compact.jpg") &&
            Enum.GetValues<MotionFormat>().All(format =>
                files.Contains(stem + (format == MotionFormat.HD ? "" : format.ToString()) + ".mp4"));
    }

    internal static Stream Resource(string name) =>
        typeof(MotionLibrary).Assembly.GetManifestResourceStream("Motion." + name)
            ?? throw new IOException("Missing wallpaper resource.");

    internal static WallpaperLayout Effective(WallpaperLayout layout, string? id) =>
        id != null && layout is WallpaperLayout.Tile or WallpaperLayout.Fill ? WallpaperLayout.Repeat : layout;

    internal static MotionFormat Best(Size canvas)
    {
        if (canvas.Width <= 0 || canvas.Height <= 0) return MotionFormat.HD;
        if ((double)canvas.Width / canvas.Height >= 2.2)
        {
            if (canvas.Width <= 3840 && canvas.Height <= 900) return MotionFormat.Compact;
            return canvas.Width <= 6400 && canvas.Height <= 1500 ? MotionFormat.Panorama : MotionFormat.Wide;
        }
        if (canvas.Width <= 1920 && canvas.Height <= 1080) return MotionFormat.HD;
        return canvas.Width <= 2560 && canvas.Height <= 1440 ? MotionFormat.QHD : MotionFormat.UHD;
    }

    internal static MotionFormat Smallest(MotionFormat format)
    {
        return format is MotionFormat.Compact or MotionFormat.Panorama or MotionFormat.Wide
            ? MotionFormat.Compact : MotionFormat.HD;
    }

    internal double? ImportedAspect(string? id)
    {
        if (!Guid.TryParseExact(id, "N", out Guid key)) return null;
        var sidecar = Path.Combine(root, key.ToString("N"), "aspect.txt");
        try
        {
            if (File.Exists(sidecar) && double.TryParse(File.ReadAllText(sidecar), CultureInfo.InvariantCulture,
                out var aspect) && double.IsFinite(aspect) && aspect > 0) return aspect;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { }
        return 16.0 / 9;
    }

    internal MotionClip? Find(string? id)
    {
        var builtIn = Bundled.FirstOrDefault(clip => clip.Id == id);
        if (builtIn is not null) return builtIn;
        if (!Guid.TryParseExact(id, "N", out Guid key) || key.ToString("N") != id) return null;
        var folder = Path.Combine(root, id);
        try
        {
            return File.Exists(Path.Combine(folder, "loop.mp4"))
                ? new MotionClip(id, File.ReadAllText(Path.Combine(folder, "title.txt"))) : null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { return null; }
    }

    internal MotionClip[] Imports()
    {
        if (!Directory.Exists(root)) return [];
        return Directory.GetDirectories(root).Select(path => Find(Path.GetFileName(path)))
            .OfType<MotionClip>().Where(clip => clip.Imported).OrderBy(clip => clip.Title).ToArray();
    }

    // A staged copy has no title.txt and is invisible to Find, Imports and the desktop.
    internal MotionClip Stage(string path, CancellationToken cancellation)
    {
        cancellation.ThrowIfCancellationRequested();
        using var input = File.OpenRead(path);
        Span<byte> header = stackalloc byte[12];
        input.ReadExactly(header);
        if (!Path.GetExtension(path).Equals(".mp4", StringComparison.OrdinalIgnoreCase) ||
            !header[4..8].SequenceEqual("ftyp"u8))
            throw new IOException("Choose an MP4 video.");
        input.Position = 0;
        var clip = new MotionClip(Guid.NewGuid().ToString("N"), Path.GetFileNameWithoutExtension(path));
        string folder = Path.Combine(root, clip.Id);
        Directory.CreateDirectory(folder);
        try
        {
            File.WriteAllText(Path.Combine(folder, "title.pending"), clip.Title);
            Copy(input, Path.Combine(folder, "loop.mp4"), cancellation);
            return clip;
        }
        catch
        {
            Directory.Delete(folder, recursive: true);
            throw;
        }
    }

    private static void Copy(Stream input, string path, CancellationToken cancellation)
    {
        using var output = File.Create(path);
        var buffer = new byte[1024 * 1024];
        int bytes;
        do
        {
            cancellation.ThrowIfCancellationRequested();
            bytes = input.Read(buffer);
            output.Write(buffer, 0, bytes);
        } while (bytes != 0);
    }

    internal string MovieFile(MotionClip clip) => clip.Imported
        ? Path.Combine(root, clip.Id, "loop.mp4") : throw new IOException("Expected an imported movie.");

    private string PendingFolder(MotionClip clip)
    {
        var folder = Path.GetDirectoryName(MovieFile(clip))!;
        if (File.Exists(Path.Combine(folder, "title.txt")) ||
            !File.Exists(Path.Combine(folder, "title.pending"))) throw new IOException("Missing staged video.");
        return folder;
    }

    internal void Commit(MotionClip clip, Size size)
    {
        var folder = PendingFolder(clip);
        if (size.Width <= 0 || size.Height <= 0 || !File.Exists(MovieFile(clip))) throw new IOException("Missing video.");
        File.WriteAllText(Path.Combine(folder, "aspect.txt"), ((double)size.Width / size.Height).ToString(CultureInfo.InvariantCulture));
        File.Move(Path.Combine(folder, "title.pending"), Path.Combine(folder, "title.txt"));
    }

    // A decoder may briefly hold the MP4 after its controller is closed. Leave
    // the marker until last so a later gallery can recover interrupted copies.
    internal void Discard(MotionClip clip)
    {
        lock (preparation)
        {
            var folder = PendingFolder(clip);
            File.Delete(MovieFile(clip));
            File.Delete(Path.Combine(folder, "player.html"));
            File.Delete(Path.Combine(folder, "aspect.txt"));
            File.Delete(Path.Combine(folder, "title.pending"));
            Directory.Delete(folder);
        }
    }

    internal void CleanInterruptedImports()
    {
        if (!Directory.Exists(root)) return;
        foreach (var folder in Directory.EnumerateDirectories(root))
        {
            var clip = new MotionClip(Path.GetFileName(folder), "");
            var pending = Path.Combine(folder, "title.pending");
            if (!clip.Imported || !File.Exists(pending) || File.GetLastWriteTimeUtc(pending) > DateTime.UtcNow.AddDays(-1)) continue;
            try { Discard(clip); }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException) { }
        }
    }

    internal void Remove(MotionClip clip)
    {
        if (!clip.Imported || Find(clip.Id) != clip) return;
        string folder = Path.Combine(root, clip.Id);
        // Keep the title intact when the decoder still has the MP4 open.
        File.Delete(Path.Combine(folder, "loop.mp4"));
        File.Delete(Path.Combine(folder, "player.html"));
        File.Delete(Path.Combine(folder, "title.txt"));
        File.Delete(Path.Combine(folder, "aspect.txt"));
        Directory.Delete(folder);
    }

    internal MoviePage PreparePending(MotionClip clip)
    {
        PendingFolder(clip);
        return Prepare(clip, default, CancellationToken.None);
    }

    internal MoviePage Prepare(string id, Size canvas = default, CancellationToken cancellation = default) =>
        Prepare(Find(id) ?? throw new IOException("Video unavailable."), canvas, cancellation);

    private readonly object preparation = new();

    private MoviePage Prepare(MotionClip clip, Size canvas, CancellationToken cancellation)
    {
        lock (preparation)
        {
            cancellation.ThrowIfCancellationRequested();
            return WritePage(clip, canvas, cancellation);
        }
    }

    private MoviePage WritePage(MotionClip clip, Size canvas, CancellationToken cancellation)
    {
        var format = clip.Imported ? MotionFormat.HD : Best(canvas);
        var stem = clip.Id + (format == MotionFormat.HD ? "" : format.ToString());
        var folder = Path.Combine(root, stem);
        var fallback = format != Smallest(format);
        if (!clip.Imported)
        {
            Directory.CreateDirectory(folder);
            Extract(stem, "loop.mp4");
            if (fallback) Extract(clip.Id + (Smallest(format) == MotionFormat.Compact ? "Compact" : ""), "fallback.mp4");
        }
        var player = Player.Replace("USE_FALLBACK", fallback ? "true" : "false");
        var page = Path.Combine(folder, "player.html");
        if (!File.Exists(page) || File.ReadAllText(page) != player) File.WriteAllText(page, player);
        return new MoviePage(folder, new Uri($"https://{stem.ToLowerInvariant()}.webby.invalid/player.html"));

        void Extract(string asset, string target)
        {
            string file = Path.Combine(folder, target);
            using var source = Resource(asset + ".mp4");
            if (File.Exists(file) && new FileInfo(file).Length == source.Length) return;
            string temporary = Path.Combine(folder, Guid.NewGuid().ToString("N") + ".tmp");
            try
            {
                Copy(source, temporary, cancellation);
                File.Move(temporary, file, overwrite: true);
            }
            finally { File.Delete(temporary); }
        }
    }

    internal const string Player = """
        <!doctype html><html lang="en"><meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; media-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'">
        <title>Loading</title>
        <style>
        body{margin:0;background:#000;overflow:hidden}
        video{display:block;width:100vw;height:100vh;object-fit:cover}
        </style>
        <main><video autoplay muted loop playsinline disablepictureinpicture></video></main>
        <script>
        const request = location.search;
        const video = document.querySelector('video');
        let covered = false;
        // Gallery pages have a request suffix and always play independently.
        if (!request) window.webbySetCovered = value => {
            covered = value;
            if (covered) video.pause();
            else if (video.paused) {
                const source = video.src;
                video.play().catch(error => {
                    if (!covered && video.src === source && !video.error && error.name !== 'AbortError')
                        document.title = 'Unavailable';
                });
            }
            return video.paused === covered;
        };
        let fallback = USE_FALLBACK;
        video.onerror = () => {
            if (!fallback) { document.title = 'Unavailable' + request; return; }
            fallback = false;
            video.src = 'fallback.mp4';
        };
        video.onplaying = () => {
            document.title = (video.videoWidth > 0 && video.videoHeight > 0
                ? 'Playing ' + video.videoWidth + 'x' + video.videoHeight : 'Unavailable') + request;
            if (covered) video.pause(); // A fallback can start while still covered.
        };
        video.src = 'loop.mp4';
        </script></html>
        """;
}

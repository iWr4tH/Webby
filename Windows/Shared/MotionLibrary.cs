using System.Drawing;
using System.Globalization;

namespace Webby;

sealed record MotionClip(string Id, string Title)
{
    public override string ToString() => Title;
    internal bool Imported => Guid.TryParseExact(Id, "N", out _);
}

sealed record MoviePage(string Folder, Uri Address, string? ImportId);

enum MotionFormat { HD, UHD, Compact, Wide }

/// Only Webby's own per-clip folder is made available to the isolated video player.
/// A preference contains an opaque ID, never a URL or an arbitrary file path.
sealed class MotionLibrary(string root)
{
    internal static readonly MotionClip[] Bundled = [new("Fjord", "Northern Fjord"), new("Orbit", "Orbital Dawn")];

    internal static Stream Resource(string name) =>
        typeof(MotionLibrary).Assembly.GetManifestResourceStream("Motion." + name)
            ?? throw new IOException("Missing wallpaper resource.");

    internal static WallpaperLayout Effective(WallpaperLayout layout, string? id) =>
        id != null && layout is WallpaperLayout.Tile or WallpaperLayout.Fill ? WallpaperLayout.Repeat : layout;

    internal static MotionFormat Best(Size canvas)
    {
        if (canvas.Width <= 0 || canvas.Height <= 0) return MotionFormat.HD;
        if ((double)canvas.Width / canvas.Height >= 2.2)
            return canvas.Width > 3840 || canvas.Height > 900 ? MotionFormat.Wide : MotionFormat.Compact;
        return canvas.Width > 1920 || canvas.Height > 1080 ? MotionFormat.UHD : MotionFormat.HD;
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

    internal void RecordAspect(string id, int width, int height)
    {
        if (width <= 0 || height <= 0 || Find(id) is not { Imported: true }) return;
        try
        {
            File.WriteAllText(Path.Combine(root, id, "aspect.txt"), ((double)width / height).ToString(CultureInfo.InvariantCulture));
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { }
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

    internal MotionClip Import(string path)
    {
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
            using (var output = File.Create(Path.Combine(folder, "loop.mp4"))) input.CopyTo(output);
            File.WriteAllText(Path.Combine(folder, "title.txt"), clip.Title);
            return clip;
        }
        catch
        {
            Directory.Delete(folder, recursive: true);
            throw;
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

    internal MoviePage Prepare(string id, Size canvas = default)
    {
        var clip = Find(id) ?? throw new IOException("Video unavailable.");
        var format = clip.Imported ? MotionFormat.HD : Best(canvas);
        var stem = clip.Id + (format == MotionFormat.HD ? "" : format.ToString());
        var folder = Path.Combine(root, stem);
        Directory.CreateDirectory(folder);
        var fallback = format is MotionFormat.Wide or MotionFormat.UHD;
        if (!clip.Imported)
        {
            Extract(stem, "loop.mp4");
            if (fallback) Extract(clip.Id + (format == MotionFormat.Wide ? "Compact" : ""), "fallback.mp4");
        }
        var player = Player.Replace("USE_FALLBACK", fallback ? "true" : "false");
        var page = Path.Combine(folder, "player.html");
        if (!File.Exists(page) || File.ReadAllText(page) != player) File.WriteAllText(page, player);
        return new MoviePage(folder, new Uri($"https://{stem.ToLowerInvariant()}.webby.invalid/player.html"),
            clip.Imported ? clip.Id : null);

        void Extract(string asset, string target)
        {
            string file = Path.Combine(folder, target);
            using var source = Resource(asset + ".mp4");
            if (File.Exists(file) && new FileInfo(file).Length == source.Length) return;
            string temporary = Path.Combine(folder, Guid.NewGuid().ToString("N") + ".tmp");
            try
            {
                using (var output = File.Create(temporary)) source.CopyTo(output);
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
        body{margin:0;background:#000;display:grid;height:100vh;place-items:center}
        video{display:block;width:100vw;height:100vh;object-fit:cover}
        .row{position:relative;width:min(100vw,533.333vh);aspect-ratio:16/3}
        .row video{width:100%;height:100%}
        .row:after{content:"";position:absolute;inset:0 33.333%;border-inline:3px solid black}
        </style>
        <main><video autoplay muted loop playsinline disablepictureinpicture></video></main>
        <script>
        if (location.search === '?preview=3') document.querySelector('main').className = 'row';
        const video = document.querySelector('video');
        let fallback = USE_FALLBACK;
        video.onerror = () => {
            if (!fallback) { document.title = 'Unavailable'; return; }
            fallback = false;
            video.src = 'fallback.mp4';
        };
        video.onplaying = () => document.title = video.videoWidth > 0
            ? 'Playing ' + video.videoWidth + 'x' + video.videoHeight : 'Unavailable';
        video.src = 'loop.mp4';
        </script></html>
        """;
}

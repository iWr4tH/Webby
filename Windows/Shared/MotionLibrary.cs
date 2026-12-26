namespace Webby;

sealed record MotionClip(string Id, string Title)
{
    public override string ToString() => Title;
    internal bool Imported => Guid.TryParseExact(Id, "N", out _);
}

sealed record MoviePage(string Folder, Uri Address);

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
        Directory.Delete(folder);
    }

    internal MoviePage Prepare(string id)
    {
        var clip = Find(id) ?? throw new IOException("Video unavailable.");
        var folder = Path.Combine(root, clip.Id);
        Directory.CreateDirectory(folder);
        if (!clip.Imported)
        {
            string file = Path.Combine(folder, "loop.mp4");
            using var source = Resource(clip.Id + ".mp4");
            if (!File.Exists(file) || new FileInfo(file).Length != source.Length)
            {
                string temporary = Path.Combine(folder, Guid.NewGuid().ToString("N") + ".tmp");
                try
                {
                    using (var output = File.Create(temporary)) source.CopyTo(output);
                    File.Move(temporary, file, overwrite: true);
                }
                finally { File.Delete(temporary); }
            }
        }
        File.WriteAllText(Path.Combine(folder, "player.html"), Player);
        return new MoviePage(folder, new Uri($"https://{clip.Id.ToLowerInvariant()}.webby.invalid/player.html"));
    }

    internal const string Player = """
        <!doctype html><html lang="en"><meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; media-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'">
        <title>Loading</title>
        <style>body{margin:0;background:#000}video{display:block;width:100vw;height:100vh;object-fit:cover}</style>
        <video autoplay muted loop playsinline disablepictureinpicture></video>
        <script>
        const video = document.querySelector('video');
        video.onerror = () => document.title = 'Unavailable';
        video.onplaying = () => document.title = video.videoWidth > 0 ? 'Playing' : 'Unavailable';
        video.src = 'loop.mp4';
        video.play().catch(video.onerror);
        </script></html>
        """;
}

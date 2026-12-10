using System.Diagnostics.CodeAnalysis;
using System.Net.Http.Headers;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace Webby;

sealed record WebbyUpdate(Version Version, Uri Download, bool Preview);
sealed record UpdateCheckResult(WebbyUpdate? Update, bool HasNewerRelease);

static class Updates
{
    private const string ReleasesAddress = "https://api.github.com/repos/iWr4tH/Webby/releases?per_page=100";
    private const string RepositoryAddress = "https://github.com/iWr4tH/Webby/releases/download/";
    private static readonly Regex VersionTag = new(@"^v?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\z", RegexOptions.CultureInvariant);
    private static readonly HttpClient Client = CreateClient();

    internal static string? CurrentArchitecture => RuntimeInformation.OSArchitecture switch
    {
        Architecture.X64 => "x64",
        Architecture.Arm64 => "arm64",
        _ => null
    };

    internal static async Task<UpdateCheckResult> CheckAsync(Version current, string architecture, CancellationToken cancellationToken = default)
    {
        using var response = await Client.GetAsync(ReleasesAddress, cancellationToken);
        response.EnsureSuccessStatusCode();
        return FindResult(await response.Content.ReadAsStringAsync(cancellationToken), current, architecture);
    }

    internal static UpdateCheckResult FindResult(string json, Version current, string architecture)
    {
        var releases = JsonSerializer.Deserialize<List<Release>>(json) ?? throw new JsonException("Release list was null.");
        WebbyUpdate? best = null;
        bool hasNewerRelease = false;
        foreach (Release release in releases)
        {
            if (release.Draft || !TryParseTag(release.TagName, out Version? version) || version <= current)
                continue;

            hasNewerRelease = true;

            string assetName = $"Webby-{version.ToString(3)}-Windows-{architecture}.zip";
            if (release.Assets is null || !release.Assets.Any(asset => asset.State == "uploaded" && asset.Name == assetName))
                continue;

            if (best is null || version > best.Version)
            {
                string tag = Uri.EscapeDataString(release.TagName);
                string asset = Uri.EscapeDataString(assetName);
                best = new WebbyUpdate(version, new Uri($"{RepositoryAddress}{tag}/{asset}"), release.Prerelease);
            }
        }

        return new UpdateCheckResult(best, hasNewerRelease);
    }

    private static bool TryParseTag(string? tag, [NotNullWhen(true)] out Version? version)
    {
        version = null;
        Match match = VersionTag.Match(tag ?? "");
        if (!match.Success || !int.TryParse(match.Groups[1].Value, out int major)
            || !int.TryParse(match.Groups[2].Value, out int minor)
            || !int.TryParse(match.Groups[3].Value, out int patch))
            return false;

        version = new Version(major, minor, patch);
        return true;
    }

    private static HttpClient CreateClient()
    {
        var client = new HttpClient { Timeout = TimeSpan.FromSeconds(15) };
        client.DefaultRequestHeaders.UserAgent.Add(new ProductInfoHeaderValue("Webby", "1.0"));
        client.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue("application/vnd.github+json"));
        return client;
    }

    private sealed record Release(
        [property: System.Text.Json.Serialization.JsonPropertyName("tag_name")] string TagName,
        [property: System.Text.Json.Serialization.JsonPropertyName("draft")] bool Draft,
        [property: System.Text.Json.Serialization.JsonPropertyName("prerelease")] bool Prerelease,
        [property: System.Text.Json.Serialization.JsonPropertyName("assets")] Asset[]? Assets);

    private sealed record Asset(
        [property: System.Text.Json.Serialization.JsonPropertyName("name")] string Name,
        [property: System.Text.Json.Serialization.JsonPropertyName("state")] string State);
}

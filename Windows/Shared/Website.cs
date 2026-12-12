using System.Drawing;
using System.Globalization;

namespace Webby;

static class Website
{
    internal static bool CanSaveScreenSaver(string? input, bool span)
    {
        if (string.IsNullOrWhiteSpace(input)) return !span;
        return TryAddress(input, new Size(100, 100)) is not null;
    }

    internal static Uri? TryAddress(string? input, Size? viewport = null)
    {
        if (string.IsNullOrWhiteSpace(input)) return null;
        string value = input.Trim();
        if (viewport is Size size)
        {
            value = ReplaceDimension(value, "[[screenWidth]]", size.Width);
            value = ReplaceDimension(value, "[[screenHeight]]", size.Height);
        }

        return Uri.TryCreate(value, UriKind.Absolute, out Uri? address)
            && (address.Scheme is "https" or "http") && address.Host.Length > 0 && address.UserInfo.Length == 0
            ? address : null;
    }

    internal static Uri? ForDisplay(string? address, IReadOnlyDictionary<string, string>? assignments, string? displayId, Size viewport)
    {
        string? assigned = displayId is null ? null : assignments?
            .FirstOrDefault(entry => StringComparer.OrdinalIgnoreCase.Equals(entry.Key, displayId)).Value;
        return TryAddress(assigned, viewport) ?? TryAddress(address, viewport);
    }

    private static string ReplaceDimension(string value, string placeholder, int pixels)
    {
        string dimension = pixels.ToString(CultureInfo.InvariantCulture);
        return value.Replace(placeholder, dimension, StringComparison.Ordinal)
            .Replace(Uri.EscapeDataString(placeholder), dimension, StringComparison.OrdinalIgnoreCase);
    }
}

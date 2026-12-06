using System.Drawing;

namespace Webby;

static class BrowserViewport
{
    internal static bool UsesDisplayScale(WallpaperLayout layout) => layout != WallpaperLayout.Span;

    internal static Size CssSize(Size pixels, double scale, WallpaperLayout layout)
    {
        if (!UsesDisplayScale(layout) || !double.IsFinite(scale) || scale <= 1) return pixels;
        return new Size(ToCssPixels(pixels.Width, scale), ToCssPixels(pixels.Height, scale));
    }

    private static int ToCssPixels(int pixels, double scale) =>
        pixels == 0 ? 0 : Math.Max(1, (int)Math.Round(pixels / scale, MidpointRounding.AwayFromZero));
}

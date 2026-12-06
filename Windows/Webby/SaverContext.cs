using Microsoft.Web.WebView2.Core;
using System.ComponentModel;

namespace Webby;

sealed class SaverContext : ApplicationContext
{
    private readonly nint previewParent;
    private readonly List<BrowserSurface> pages = [];
    private readonly System.Windows.Forms.Timer timer = new() { Interval = 100 };
    private readonly long started = Environment.TickCount64;
    private uint? lastInput = Native.InputTick();
    private Size previewSize;
    private bool cursorHidden;

    internal SaverContext(nint previewParent = 0)
    {
        this.previewParent = previewParent;
        var settings = Preferences.Saver();
        bool hasWebsite = !string.IsNullOrWhiteSpace(settings.Address) || settings.DisplayWebsites?.Count > 0;
        Task<CoreWebView2Environment>? environment = hasWebsite
            ? BrowserSurface.CreateEnvironmentAsync(Preferences.SaverProfile) : null;

        try
        {
            Rectangle? preview = null;
            if (previewParent != 0)
            {
                if (!Native.GetClientRect(previewParent, out var client)) return;
                previewSize = new(client.Right, client.Bottom);
                preview = new Rectangle(Point.Empty, previewSize);
            }

            foreach (Surface surface in WallpaperPlan.CreateSaver(Displays.Connected(), settings.Span, preview))
                AddPage(surface, settings, environment);
        }
        catch (Win32Exception)
        {
            Dispose();
            return;
        }

        timer.Tick += (_, _) => CheckHost();
        if (pages.Count != 0) timer.Start();
        if (pages.Count != 0 && previewParent == 0)
        {
            // A full-screen saver hides the pointer like the built-in Windows savers.
            Cursor.Hide();
            cursorHidden = true;
        }
    }

    internal bool HasPages => pages.Count != 0;

    private void AddPage(Surface surface, SaverSettings settings, Task<CoreWebView2Environment>? environment)
    {
        var page = new BrowserSurface(preview: previewParent, saver: true);
        pages.Add(page);
        page.Place(surface);
        var layout = previewParent == 0 && settings.Span ? WallpaperLayout.Span : WallpaperLayout.Normal;
        _ = page.BrowseAsync(size => Website.ForDisplay(settings.Address, settings.DisplayWebsites, surface.DisplayId, size),
            layout, environment);
    }

    private void CheckHost()
    {
        if (previewParent != 0)
        {
            if (pages[0].IsDisposed || !Native.GetClientRect(previewParent, out var client))
            {
                ExitThread();
                return;
            }

            var size = new Size(client.Right, client.Bottom);
            if (previewSize != size)
            {
                previewSize = size;
                if (!Native.SetWindowPos(pages[0].Handle, 0, 0, 0, size.Width, size.Height,
                        Native.NoActivatePosition | Native.NoZOrder))
                    ExitThread();
            }
            return;
        }

        uint? input = Native.InputTick();
        if (Environment.TickCount64 - started >= 500 && input is not null && lastInput != input)
            ExitThread();
        else
            lastInput = input ?? lastInput;
    }

    protected override void ExitThreadCore()
    {
        timer.Stop();
        if (cursorHidden)
        {
            Cursor.Show();
            cursorHidden = false;
        }
        foreach (BrowserSurface page in pages) page.Dispose();
        pages.Clear();
        base.ExitThreadCore();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            timer.Dispose();
            foreach (BrowserSurface page in pages) page.Dispose();
            pages.Clear();
        }
        base.Dispose(disposing);
    }
}

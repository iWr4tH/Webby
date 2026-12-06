using System.Diagnostics;
using System.ComponentModel;

namespace Webby;

sealed class WallpaperContext : ApplicationContext
{
    private readonly NotifyIcon tray;
    private readonly ContextMenuStrip trayMenu = new();
    private readonly SettingsForm settings;
    private readonly System.Windows.Forms.Timer timer = new() { Interval = 1800 };
    private readonly List<BrowserSurface> pages = [];
    private Display[] connected = Displays.Connected();
    private WallpaperSettings desired = Preferences.Wallpaper();
    private DesktopTarget? target;
    private bool exiting;

    internal WallpaperContext()
    {
        settings = new SettingsForm(Apply);
        settings.FormClosing += (_, args) =>
        {
            if (args.CloseReason != CloseReason.UserClosing || exiting) return;
            args.Cancel = true;
            settings.WindowState = FormWindowState.Minimized;
        };

        trayMenu.Items.Add("Settings…", null, (_, _) => ShowSettings());
        trayMenu.Items.Add("Reload wallpaper", null, (_, _) => Render());
        trayMenu.Items.Add("Get Microsoft WebView2…", null, (_, _) =>
        {
            try
            {
                Process.Start(new ProcessStartInfo("https://developer.microsoft.com/microsoft-edge/webview2/#download-section")
                    { UseShellExecute = true });
            }
            catch (Win32Exception)
            {
                ShowSettings();
                settings.SetStatus("Search for Microsoft Edge WebView2 Runtime in your browser to install it.");
            }
        });
        trayMenu.Items.Add("Exit", null, (_, _) => ExitThread());
        tray = new NotifyIcon
        {
            Text = "Webby",
            Icon = settings.Icon ?? SystemIcons.Application,
            ContextMenuStrip = trayMenu,
            Visible = true
        };
        tray.DoubleClick += (_, _) => ShowSettings();

        ShowSettings();
        Render();
        timer.Tick += (_, _) => CheckDesktop();
        timer.Start();
    }

    private void ShowSettings()
    {
        if (!settings.Visible) settings.Populate(desired, connected);
        settings.Show();
        if (settings.WindowState == FormWindowState.Minimized) settings.WindowState = FormWindowState.Normal;
        settings.Activate();
    }

    private void Apply(WallpaperSettings state)
    {
        desired = state;
        Render();
    }

    private void CheckDesktop()
    {
        Display[] screens = Displays.Connected();
        bool changed = !screens.SequenceEqual(connected);
        if (changed)
        {
            connected = screens;
            settings.UpdateDisplays(connected);
        }

        if (desired.Enabled && (changed || target?.IsAlive != true
                || pages.Any(page => !page.IsHandleCreated || !Native.IsWindow(page.Handle))))
            Render();
    }

    private void Render()
    {
        ClearWallpaper();
        if (!desired.Enabled)
        {
            settings.SetStatus("Wallpaper is off.");
            return;
        }

        var selected = WallpaperPlan.Select(connected, desired.Displays ?? []);
        if (selected.Length == 0)
        {
            settings.SetStatus("Waiting for a display.");
            return;
        }

        target = DesktopTarget.Find();
        if (target is null)
        {
            settings.SetStatus("Webby couldn’t connect to the Windows desktop. Your regular wallpaper is still in use.");
            return;
        }

        Surface[] plan = WallpaperPlan.Create(selected, desired.Layout);
        var environment = BrowserSurface.CreateEnvironmentAsync(Preferences.WallpaperProfile);
        WallpaperSettings current = desired;
        bool savedDisplayMissing = current.Displays is { Length: > 0 }
            && !connected.Any(display => current.Displays.Contains(display.Id, StringComparer.OrdinalIgnoreCase));
        settings.SetStatus(savedDisplayMissing ? "Using the primary display until a selected display reconnects." : "Wallpaper is on.");
        try
        {
            foreach (Surface surface in plan)
            {
                var page = new BrowserSurface(target);
                pages.Add(page);
                page.Place(surface);
                _ = page.BrowseAsync(size => Website.ForDisplay(current.Address, current.DisplayWebsites, surface.DisplayId, size),
                    current.Layout, environment, settings.SetStatus);
            }
        }
        catch (Win32Exception)
        {
            ClearWallpaper();
            settings.SetStatus("Webby couldn’t place the wallpaper behind the desktop icons. Your regular wallpaper is still in use.");
        }
    }

    private void ClearWallpaper()
    {
        foreach (BrowserSurface page in pages) page.Dispose();
        pages.Clear();
        target = null;
    }

    protected override void ExitThreadCore()
    {
        exiting = true;
        timer.Stop();
        ClearWallpaper();
        tray.Visible = false;
        base.ExitThreadCore();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            timer.Dispose();
            ClearWallpaper();
            tray.Visible = false;
            tray.Dispose();
            trayMenu.Dispose();
            settings.Dispose();
        }
        base.Dispose(disposing);
    }
}

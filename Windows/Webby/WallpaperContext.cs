using System.Diagnostics;
using System.ComponentModel;
using Microsoft.Win32;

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
    private CancellationTokenSource? preparing;
    private bool exiting;
    private bool sessionLocked;
    private WallpaperActivity lastActivity;

    internal WallpaperContext(bool showSettings)
    {
        settings = new SettingsForm(Apply);
        settings.FormClosing += (_, args) =>
        {
            if (args.CloseReason != CloseReason.UserClosing || exiting) return;
            args.Cancel = true;
            settings.WindowState = FormWindowState.Minimized;
        };

        trayMenu.Items.Add("Wallpaper Settings…", null, (_, _) => ShowSettings(SettingsTab.Wallpaper));
        trayMenu.Items.Add("Screen Saver Settings…", null, (_, _) => ShowSettings(SettingsTab.ScreenSaver));
        trayMenu.Items.Add("Reload Wallpaper", null, (_, _) => Render());
        trayMenu.Items.Add(new ToolStripSeparator());
        trayMenu.Items.Add("Report a Problem…", null, (_, _) => SettingsForm.ReportProblem());
        trayMenu.Items.Add(new ToolStripSeparator());
        trayMenu.Items.Add("Quit Webby", null, (_, _) => ExitThread());
        tray = new NotifyIcon
        {
            Text = "Webby",
            Icon = settings.Icon ?? SystemIcons.Application,
            ContextMenuStrip = trayMenu,
            Visible = true
        };
        tray.DoubleClick += (_, _) => ShowSettings();

        // Create a handle even when starting from login so system events can reach the UI thread.
        _ = settings.Handle;
        SystemEvents.PowerModeChanged += PowerModeChanged;
        SystemEvents.SessionSwitch += SessionSwitch;
        ApplyKeepAwake();
        if (showSettings)
        {
            ShowSettings();
            if (!BrowserRuntime.IsAvailable) OfferBrowserRuntime();
        }
        Render();
        timer.Tick += (_, _) => CheckDesktop();
        timer.Start();
    }

    private void ShowSettings(SettingsTab? tab = null)
    {
        if (!settings.Visible) settings.Populate(desired, connected);
        settings.RefreshGeneral();
        if (tab is SettingsTab chosen) settings.ShowTab(chosen);
        settings.Show();
        if (settings.WindowState == FormWindowState.Minimized) settings.WindowState = FormWindowState.Normal;
        settings.Activate();
    }

    private void Apply(WallpaperSettings state)
    {
        bool wallpaperChanged = desired with { KeepAwake = state.KeepAwake } != state;
        desired = state;
        ApplyKeepAwake();
        if (wallpaperChanged) Render();
    }

    private void ApplyKeepAwake() => Native.SetThreadExecutionState(KeepAwakeState.ExecutionState(desired.KeepAwake));

    private void OfferBrowserRuntime()
    {
        var answer = MessageBox.Show(settings,
            "Webby needs the Microsoft Edge WebView2 Runtime to show websites. It is free from Microsoft and already included in most copies of Windows 11.\n\nOpen the download page now?",
            "Webby", MessageBoxButtons.YesNo, MessageBoxIcon.Information);
        if (answer == DialogResult.Yes) BrowserRuntime.OpenDownload();
    }

    private void CheckDesktop(bool forceReload = false)
    {
        Display[] screens = Displays.Connected();
        bool changed = !screens.SequenceEqual(connected);
        if (changed)
        {
            connected = screens;
            settings.UpdateDisplays(connected);
        }

        WallpaperActivity activity = GetActivity();
        if (activity != lastActivity || activity == WallpaperActivity.Ready && (forceReload || changed || target?.IsAlive != true
                || pages.Any(page => !page.IsHandleCreated || !Native.IsWindow(page.Handle))))
            Render();
    }

    private WallpaperActivity GetActivity() => WallpaperPlan.Activity(desired.Enabled, sessionLocked,
        desired.PauseOnBattery, SystemInformation.PowerStatus.PowerLineStatus == PowerLineStatus.Offline);

    private void PowerModeChanged(object sender, PowerModeChangedEventArgs args) => PostToUi(() =>
    {
        if (args.Mode is PowerModes.Resume or PowerModes.StatusChange) CheckDesktop(forceReload: args.Mode == PowerModes.Resume);
    });

    private void SessionSwitch(object sender, SessionSwitchEventArgs args) => PostToUi(() =>
    {
        if (args.Reason is not (SessionSwitchReason.SessionLock or SessionSwitchReason.SessionUnlock)) return;
        sessionLocked = args.Reason == SessionSwitchReason.SessionLock;
        Render();
    });

    private void PostToUi(Action action)
    {
        if (!settings.IsHandleCreated || settings.IsDisposed) return;
        try
        {
            settings.BeginInvoke(() => { if (!exiting) action(); });
        }
        catch (InvalidOperationException) when (!settings.IsHandleCreated || settings.IsDisposed)
        {
            // The settings window was disposed while a Windows notification was arriving.
        }
    }

    private async void Render()
    {
        ClearWallpaper();
        lastActivity = GetActivity();
        if (lastActivity != WallpaperActivity.Ready)
        {
            settings.SetStatus(lastActivity switch
            {
                WallpaperActivity.Locked => "Wallpaper is paused while the session is locked.",
                WallpaperActivity.OnBattery => "Wallpaper is paused while on battery.",
                _ => "Wallpaper is off."
            });
            return;
        }

        var selected = desired.Selected(connected);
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

        WallpaperSettings current = desired;
        bool moving = current.MotionId != null;
        var layout = moving ? WallpaperPlan.ResolveMotion(selected, current.MotionLayout,
            Preferences.Movies.ImportedAspect(current.MotionId)) : current.Layout;
        Surface[] plan = WallpaperPlan.Create(selected, layout);
        var saved = moving ? current.MotionDisplays : current.Displays;
        bool savedDisplayMissing = saved is { Length: > 0 }
            && !connected.Any(display => saved.Contains(display.Id, StringComparer.OrdinalIgnoreCase));
        var size = plan[0].Bounds.Size;
        var info = !moving ? "Wallpaper is on." : layout switch
        {
            WallpaperLayout.Span => $"Spanning {selected.Length} displays · {size.Width} × {size.Height}",
            WallpaperLayout.Normal => $"One display · {size.Width} × {size.Height}",
            _ => "Filling each display separately"
        };
        settings.SetStatus(savedDisplayMissing ? "Using the primary display until a selected display reconnects." : info);
        var token = CancellationToken.None;
        try
        {
            MoviePage[]? movies = null;
            if (current.MotionId is string id)
            {
                preparing = new CancellationTokenSource();
                token = preparing.Token;
                movies = await Task.Run(() =>
                {
                    var prepared = new Dictionary<MotionFormat, MoviePage>();
                    return plan.Select(surface =>
                    {
                        var size = surface.Bounds.Size;
                        var format = Guid.TryParseExact(id, "N", out _) ? MotionFormat.HD : MotionLibrary.Best(size);
                        if (!prepared.TryGetValue(format, out var movie))
                            prepared[format] = movie = Preferences.Movies.Prepare(id, size, token);
                        return movie;
                    }).ToArray();
                }, token);
                // Lock, sleep, display changes or a new selection can supersede an extraction.
                if (token.IsCancellationRequested) return;
            }
            var environment = BrowserSurface.CreateEnvironmentAsync(moving ? Preferences.MovieProfile : Preferences.WallpaperProfile);
            for (int index = 0; index < plan.Length; index++)
            {
                Surface surface = plan[index];
                var movie = movies?[index];
                var page = new BrowserSurface(target);
                pages.Add(page);
                page.Place(surface);
                string name = layout == WallpaperLayout.Span ? "All spanned displays"
                    : $"Display {Array.IndexOf(connected, selected[index]) + 1}";
                settings.AddPage(name, page);
                _ = page.BrowseAsync(size => movie?.Address ?? Website.ForDisplay(current.Address, current.DisplayWebsites, surface.DisplayId, size),
                    layout, environment, settings.SetStatus, movie);
            }
        }
        catch (OperationCanceledException) when (token.IsCancellationRequested) { }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            if (token.IsCancellationRequested) return;
            ClearWallpaper();
            settings.SetStatus("Video unavailable. Choose another wallpaper.");
        }
        catch (Win32Exception)
        {
            ClearWallpaper();
            settings.SetStatus("Webby couldn’t place the wallpaper behind the desktop icons. Your regular wallpaper is still in use.");
        }
    }

    private void ClearWallpaper()
    {
        preparing?.Cancel();
        preparing?.Dispose();
        preparing = null;
        settings.ClearPages();
        foreach (BrowserSurface page in pages) page.Dispose();
        pages.Clear();
        target = null;
    }

    protected override void ExitThreadCore()
    {
        exiting = true;
        timer.Stop();
        Native.SetThreadExecutionState(KeepAwakeState.Continuous);
        ClearWallpaper();
        tray.Visible = false;
        base.ExitThreadCore();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            exiting = true;
            SystemEvents.PowerModeChanged -= PowerModeChanged;
            SystemEvents.SessionSwitch -= SessionSwitch;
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

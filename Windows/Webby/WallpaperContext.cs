using System.Diagnostics;
using System.ComponentModel;
using Microsoft.Win32;

namespace Webby;

sealed class WallpaperContext : ApplicationContext
{
    private readonly NotifyIcon tray;
    private readonly ContextMenuStrip trayMenu = new();
    private readonly SettingsForm settings;
    private readonly SynchronizationContext ui;
    private bool settingsInitialized;
    // Display and child-window events are the fast path. Keep a slower check
    // for missed notifications and Explorer replacing only part of the desktop.
    private const int HealthInterval = 15000;
    private const int RecoveryInterval = 1800;
    private int nextRecovery = RecoveryInterval;
    private readonly System.Windows.Forms.Timer timer = new() { Interval = HealthInterval };
    private readonly List<BrowserSurface> pages = [];
    private Display[] connected = Displays.Connected();
    private WallpaperSettings desired = Preferences.Wallpaper();
    private DesktopTarget? target;
    private DesktopCoverage? coverage;
    private CancellationTokenSource? preparing;
    private bool exiting;
    private bool sessionLocked;
    private bool manuallyPaused;
    private WallpaperActivity lastActivity;

    internal WallpaperContext(bool showSettings)
    {
        settings = new SettingsForm(Apply);
        settings.FormClosing += (_, args) =>
        {
            if (args.CloseReason != CloseReason.UserClosing || exiting) return;
            args.Cancel = true;
            if (settings.ShowInTaskbar) settings.WindowState = FormWindowState.Minimized;
            else settings.Hide();
        };

        var pause = new ToolStripMenuItem();
        pause.Click += (_, _) =>
        {
            manuallyPaused = !manuallyPaused;
            Render();
        };
        var scenes = new ToolStripMenuItem("Moving Wallpaper");
        foreach (var clip in MotionLibrary.Bundled)
        {
            var item = new ToolStripMenuItem(clip.Title) { Tag = clip.Id };
            item.Click += (_, _) => SelectSource(clip.Id);
            scenes.DropDownItems.Add(item);
        }
        var website = new ToolStripMenuItem("Use Website", null, (_, _) => SelectSource(null));
        trayMenu.Items.AddRange(new ToolStripItem[] { pause, scenes, website, new ToolStripSeparator() });
        trayMenu.Items.Add("Wallpaper Settings…", null, (_, _) => ShowSettings(SettingsTab.Wallpaper));
        trayMenu.Items.Add("Screen Saver Settings…", null, (_, _) => ShowSettings(SettingsTab.ScreenSaver));
        var reload = trayMenu.Items.Add("Reload Wallpaper", null, (_, _) => Render());
        trayMenu.Opening += (_, _) =>
        {
            pause.Text = manuallyPaused ? "Resume Wallpaper" : "Pause Wallpaper";
            pause.Enabled = desired.Enabled;
            reload.Enabled = GetActivity() == WallpaperActivity.Ready;
            // A modal gallery owns its selection until it closes.
            scenes.Enabled = settings.CanSelectTraySource && scenes.DropDownItems.Count > 0;
            foreach (ToolStripMenuItem item in scenes.DropDownItems)
                item.Checked = (string?)item.Tag == desired.MotionId;
            website.Visible = desired.MotionId != null;
            website.Enabled = settings.CanSelectTraySource && desired.CanUseWebsite(connected);
        };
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

        // ShowInTaskbar can recreate the form handle. Dispatch through the UI thread instead.
        ui = SynchronizationContext.Current ?? new WindowsFormsSynchronizationContext();
        SystemEvents.DisplaySettingsChanged += DisplaySettingsChanged;
        SystemEvents.PowerModeChanged += PowerModeChanged;
        SystemEvents.SessionSwitch += SessionSwitch;
        timer.Tick += (_, _) => CheckDesktop();
        ApplyKeepAwake();
        if (showSettings)
        {
            ShowSettings();
            if (!BrowserRuntime.IsAvailable) OfferBrowserRuntime();
        }
        Render();
    }

    private void EnsureSettings()
    {
        if (settingsInitialized) return;
        settings.Populate(desired, connected);
        settingsInitialized = true;
    }

    private void SelectSource(string? id)
    {
        EnsureSettings();
        if (!settings.SelectTraySource(id)) ShowSettings(SettingsTab.Wallpaper);
    }

    private void ShowSettings(SettingsTab? tab = null)
    {
        EnsureSettings();
        settings.RefreshGeneral();
        if (tab is SettingsTab chosen) settings.ShowTab(chosen);
        if (settings.WindowState == FormWindowState.Minimized) settings.WindowState = FormWindowState.Normal;
        settings.Show();
        settings.Activate();
    }

    private void Apply(WallpaperSettings state)
    {
        bool wallpaperChanged = desired with { KeepAwake = state.KeepAwake } != state;
        desired = state;
        if (!state.Enabled) manuallyPaused = false;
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
        else coverage?.Refresh();
    }

    private WallpaperActivity GetActivity() => WallpaperPlan.Activity(desired.Enabled, sessionLocked,
        desired.PauseOnBattery, desired.PauseOnBattery && SystemInformation.PowerStatus.PowerLineStatus == PowerLineStatus.Offline,
        manuallyPaused);

    private void DisplaySettingsChanged(object? sender, EventArgs args) => PostToUi(() => CheckDesktop());

    private void PageHandleDestroyed(object? sender, EventArgs args) => PostToUi(() =>
    {
        // Don't dispose the page inside its own native destruction callback.
        if (sender is BrowserSurface page && pages.Contains(page)) CheckDesktop(forceReload: true);
    });

    private void PowerModeChanged(object sender, PowerModeChangedEventArgs args) => PostToUi(() =>
    {
        if (args.Mode == PowerModes.Resume) CheckDesktop(forceReload: true);
        else if (args.Mode == PowerModes.StatusChange && GetActivity() != lastActivity) CheckDesktop();
    });

    private void SessionSwitch(object sender, SessionSwitchEventArgs args) => PostToUi(() =>
    {
        if (args.Reason is not (SessionSwitchReason.SessionLock or SessionSwitchReason.SessionUnlock)) return;
        sessionLocked = args.Reason == SessionSwitchReason.SessionLock;
        if (sessionLocked) Render();
        else CheckDesktop();
    });

    private void PostToUi(Action action)
    {
        if (!exiting) ui.Post(_ => { if (!exiting) action(); }, null);
    }

    private void RetryDesktop()
    {
        // Retry a restarting shell promptly, then back off if it stays unavailable.
        timer.Interval = nextRecovery;
        nextRecovery = Math.Min(HealthInterval, nextRecovery * 2);
    }

    private async void Render()
    {
        if (exiting) return;
        ClearWallpaper();
        lastActivity = GetActivity();
        timer.Interval = HealthInterval;
        timer.Enabled = lastActivity == WallpaperActivity.Ready;
        if (lastActivity != WallpaperActivity.Ready)
        {
            settings.SetStatus(lastActivity switch
            {
                WallpaperActivity.Paused => "Wallpaper is paused. Resume it from the Webby tray menu.",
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
            RetryDesktop();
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
                page.HandleDestroyed += PageHandleDestroyed;
                string name = layout == WallpaperLayout.Span ? "All spanned displays"
                    : $"Display {Array.IndexOf(connected, selected[index]) + 1}";
                settings.AddPage(name, page);
                _ = page.BrowseAsync(size => movie?.Address ?? Website.ForDisplay(current.Address, current.DisplayWebsites, surface.DisplayId, size),
                    layout, environment, settings.SetStatus, movie);
            }
            if (moving && target != null) coverage = DesktopCoverage.Start(target, plan, pages.ToArray());
            nextRecovery = RecoveryInterval;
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
            RetryDesktop();
            settings.SetStatus("Webby couldn’t place the wallpaper behind the desktop icons. Your regular wallpaper is still in use.");
        }
    }

    private void ClearWallpaper()
    {
        coverage?.Dispose();
        coverage = null;
        preparing?.Cancel();
        preparing?.Dispose();
        preparing = null;
        settings.ClearPages();
        foreach (BrowserSurface page in pages)
        {
            page.HandleDestroyed -= PageHandleDestroyed;
            page.Dispose();
        }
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
            SystemEvents.DisplaySettingsChanged -= DisplaySettingsChanged;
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

using System.Security;
using System.Net.Http;
using System.Text.Json;

namespace Webby;

enum SettingsTab { Wallpaper, ScreenSaver, General }

/// <summary>
/// One settings window with a tab for each part of Webby, so switching between the wallpaper and the
/// screen saver is a single click. Each tab saves its own file, keeping the two independent.
/// </summary>
sealed class SettingsForm : Form
{
    private readonly TabControl tabs = new() { Dock = DockStyle.Fill };
    private readonly TabPage wallpaperTab = new("Wallpaper") { Padding = new Padding(8) };
    private readonly TabPage saverTab = new("Screen Saver") { Padding = new Padding(8) };
    private readonly TabPage generalTab = new("General") { Padding = new Padding(8) };

    private readonly CheckBox enabled = new() { Text = "Show wallpaper", AutoSize = true };
    private readonly RadioButton website = MotionGallery.Choice("Website");
    private readonly RadioButton moving = MotionGallery.Choice("Moving Wallpaper");
    private readonly Button gallery = new() { Text = "Choose…", AutoSize = true, AccessibleName = "Choose moving wallpaper" };
    private readonly TableLayoutPanel movieRow = MotionGallery.TwoColumns();
    private readonly Label movieName = new() { AutoEllipsis = true, Dock = DockStyle.Fill, UseMnemonic = false };
    private readonly Label movieSummary = new() { AutoEllipsis = true, Dock = DockStyle.Fill, ForeColor = SystemColors.GrayText };
    private readonly PictureBox thumbnail = new() { Size = new Size(94, 56), BackColor = SystemColors.ControlLight };
    private MotionGallery? openGallery;
    private WallpaperSettings draft = new("", WallpaperLayout.Normal, [], false);
    private bool populating;
    private double? aspect;
    private string? motionId;
    private readonly TextBox address = new() { Dock = DockStyle.Fill, PlaceholderText = "https://example.org" };
    private readonly CheckedListBox displays = new() { Dock = DockStyle.Fill, CheckOnClick = true, IntegralHeight = false };
    private readonly ComboBox layout = new() { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill };
    private readonly CheckBox pauseOnBattery = new() { Text = "Deactivate while on battery", AutoSize = true };
    private readonly Button displayWebsites = new() { Text = "Websites by display…", AutoSize = true };
    private readonly Button pageStatus = new() { Text = "Display status…", AutoSize = true, Enabled = false };
    private readonly List<(string Name, BrowserSurface Page)> activePages = [];

    internal void ClearPages()
    {
        activePages.Clear();
        pageStatus.Enabled = false;
    }

    internal void AddPage(string name, BrowserSurface page)
    {
        activePages.Add((name, page));
        pageStatus.Enabled = true;
    }

    private void ShowPageStatus()
    {
        var menu = new ContextMenuStrip();
        // Let the clicked item finish dispatching its action before disposal.
        menu.Closed += (_, _) => pageStatus.BeginInvoke(() => menu.Dispose());
        foreach (var (name, page) in activePages)
        {
            var item = menu.Items.Add($"{name} · {page.Health} · Reload", null, (_, _) => page.ReloadPage());
            item.Enabled = page.CanReload;
        }
        menu.Show(pageStatus, new Point(0, pageStatus.Height));
    }

    private readonly Label count = new() { AutoSize = true };
    private readonly Label help = Hint();
    private readonly Label status = Hint();

    private readonly CheckBox showInTaskbar = new() { Text = "Show in taskbar", AutoSize = true };
    private readonly CheckBox launchAtLogin = new() { Text = "Launch at login", AutoSize = true };
    private readonly ComboBox keepAwake = new() { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill };
    private readonly Label runtime = Hint();
    private readonly Button getRuntime = new() { Text = "Get Microsoft WebView2…", AutoSize = true };
    private readonly Button checkUpdates = new() { Text = "Check for Updates", AutoSize = true };
    private readonly Button openDownload = new() { Text = "Open Download", AutoSize = true, Enabled = false };
    private readonly Label updateStatus = Hint();
    private readonly Button reportProblem = new() { Text = "Report a Problem…", AutoSize = true };
    private WebbyUpdate? availableUpdate;

    private readonly SaverSettingsPanel saver = new() { Dock = DockStyle.Fill };
    private readonly Action<WallpaperSettings> onApply;
    private WallpaperSettings stored = new("", WallpaperLayout.Normal, [], false);
    private Display[] connected = [];
    private Dictionary<string, string>? pendingDisplayWebsites;

    internal SettingsForm(Action<WallpaperSettings> onApply)
    {
        this.onApply = onApply;
        ShowInTaskbar = showInTaskbar.Checked = Preferences.Window().ShowInTaskbar;
        Resize += (_, _) =>
        {
            if (!ShowInTaskbar && WindowState == FormWindowState.Minimized) Hide();
        };
        Text = "Webby Settings";
        StartPosition = FormStartPosition.CenterScreen;
        AutoScaleMode = AutoScaleMode.Dpi;
        MinimumSize = new Size(500, 560);
        ClientSize = new Size(528, 606);
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);

        BuildWallpaperTab();
        saverTab.Controls.Add(saver);
        BuildGeneralTab();
        tabs.TabPages.AddRange([wallpaperTab, saverTab, generalTab]);
        tabs.SelectedIndexChanged += (_, _) =>
        {
            if (tabs.SelectedTab == saverTab) saver.Reload();
            if (tabs.SelectedTab == generalTab) RefreshGeneral();
        };
        Controls.Add(tabs);
    }

    internal static Label Hint() => new() { AutoSize = true, MaximumSize = new Size(440, 0), ForeColor = SystemColors.GrayText };

    private void BuildWallpaperTab()
    {
        var rows = Rows();
        rows.RowStyles.Clear();
        for (int index = 0; index < 13; index++)
            rows.RowStyles.Add(index == 4 ? new RowStyle(SizeType.Percent, 100) : new RowStyle(SizeType.AutoSize));

        var source = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Fill, WrapContents = false, AccessibleName = "Source" };
        source.Controls.AddRange([website, moving]);
        rows.Controls.Add(enabled, 0, 0);
        rows.Controls.Add(source, 0, 1);
        var info = MotionGallery.TwoColumns();
        info.ColumnStyles[0] = new ColumnStyle(SizeType.AutoSize);
        info.ColumnStyles[1] = new ColumnStyle(SizeType.Percent, 100);
        info.Controls.Add(thumbnail, 0, 0);
        info.SetRowSpan(thumbnail, 2);
        movieName.Font = new Font(Font, FontStyle.Bold);
        movieName.TextAlign = ContentAlignment.BottomLeft;
        movieName.MinimumSize = movieSummary.MinimumSize = new Size(0, Font.Height + 4);
        info.Controls.Add(movieName, 1, 0);
        info.Controls.Add(movieSummary, 1, 1);
        gallery.Anchor = AnchorStyles.Right;
        movieRow.Controls.Add(info, 0, 0);
        movieRow.Controls.Add(gallery, 1, 0);
        var detail = new TableLayoutPanel { AutoSize = true, Dock = DockStyle.Fill, ColumnCount = 1 };
        detail.Controls.Add(address, 0, 0);
        detail.Controls.Add(movieRow, 0, 1);
        rows.Controls.Add(detail, 0, 2);
        moving.Click += (_, _) => { if (motionId == null) ChooseMovie(); };
        gallery.Click += (_, _) => ChooseMovie();
        website.Click += (_, _) =>
        {
            if (motionId == null) return;
            RememberLayout();
            SwitchSource(null);
            SetStatus("Choose a website and click Apply.");
            address.Focus();
        };
        displays.MinimumSize = new Size(0, 64);
        rows.Controls.Add(count, 0, 3);
        rows.Controls.Add(displays, 0, 4);
        var displayActions = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Fill };
        displayActions.Controls.Add(displayWebsites);
        displayActions.Controls.Add(DisplayButtons.Identify(() => connected));
        rows.Controls.Add(displayActions, 0, 5);
        rows.Controls.Add(Heading("Layout"), 0, 6);
        rows.Controls.Add(layout, 0, 7);
        rows.Controls.Add(help, 0, 8);
        rows.Controls.Add(pauseOnBattery, 0, 9);
        rows.Controls.Add(status, 0, 10);

        var buttons = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoSize = true, FlowDirection = FlowDirection.RightToLeft };
        var apply = new Button { Text = "Apply", AutoSize = true };
        buttons.Controls.Add(apply);
        buttons.Controls.Add(pageStatus);
        pageStatus.Click += (_, _) => ShowPageStatus();
        rows.Controls.Add(buttons, 0, 11);
        wallpaperTab.Controls.Add(rows);

        address.AccessibleName = "Wallpaper website";
        displays.AccessibleName = "Wallpaper displays";
        layout.AccessibleName = "Wallpaper layout";
        layout.DisplayMember = nameof(LayoutChoice.Title);

        layout.SelectedIndexChanged += (_, _) => UpdateLayoutDescription();
        enabled.CheckedChanged += (_, _) => UpdateEnabledControls();
        displayWebsites.Click += (_, _) =>
        {
            using var dialog = new DisplayWebsiteSettingsForm(connected, pendingDisplayWebsites,
                "Leave a display blank to use the wallpaper website.");
            if (dialog.ShowDialog(this) == DialogResult.OK) pendingDisplayWebsites = dialog.Assignments;
        };
        displays.ItemCheck += (_, args) =>
        {
            int change = (args.NewValue == CheckState.Checked ? 1 : 0) - (args.CurrentValue == CheckState.Checked ? 1 : 0);
            UpdateCount(displays.CheckedItems.Count + change);
            if (!populating && IsHandleCreated) BeginInvoke(UpdateSummary);
        };
        apply.Click += (_, _) => ApplyWallpaper();
        address.KeyDown += (_, args) =>
        {
            if (args.KeyCode != Keys.Enter) return;
            args.SuppressKeyPress = true;
            ApplyWallpaper();
        };
    }

    private void BuildGeneralTab()
    {
        var rows = Rows();
        var visibility = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Fill };
        visibility.Controls.Add(launchAtLogin);
        visibility.Controls.Add(showInTaskbar);
        rows.Controls.Add(visibility, 0, 0);
        showInTaskbar.Click += (_, _) =>
        {
            try
            {
                Preferences.Save(new WindowSettings(showInTaskbar.Checked));
                ShowInTaskbar = showInTaskbar.Checked;
                Activate();
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                showInTaskbar.Checked = ShowInTaskbar;
                MessageBox.Show(this, "Webby couldn’t save the taskbar setting.", "Webby");
            }
        };
        rows.Controls.Add(Hint("Start Webby in the system tray when you sign in, and restore the saved wallpaper."), 0, 1);
        rows.Controls.Add(Heading("Keep awake"), 0, 2);
        rows.Controls.Add(keepAwake, 0, 3);
        rows.Controls.Add(Hint("Applies while Webby is running. Windows can still start the screen saver, and "
            + "“Keep the computer awake” still lets the display turn off on its normal schedule."), 0, 4);
        rows.Controls.Add(Heading("Browser"), 0, 5);
        rows.Controls.Add(runtime, 0, 6);
        rows.Controls.Add(getRuntime, 0, 7);
        var updateButtons = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Fill };
        updateButtons.Controls.Add(checkUpdates);
        updateButtons.Controls.Add(openDownload);
        updateButtons.Controls.Add(reportProblem);
        rows.Controls.Add(updateButtons, 0, 8);
        rows.Controls.Add(updateStatus, 0, 9);
        rows.Controls.Add(Hint("Right-click Webby’s tray icon to pause, resume, change scenes or open Settings. "
            + "Windows may place it in the hidden icons area (^) of the taskbar."), 0, 10);
        generalTab.Controls.Add(rows);

        keepAwake.AccessibleName = "Keep awake";
        keepAwake.DisplayMember = nameof(KeepAwakeChoice.Title);
        keepAwake.Items.AddRange(Enum.GetValues<KeepAwake>().Select(value => (object)new KeepAwakeChoice(value)).ToArray());
        keepAwake.SelectedIndexChanged += (_, _) =>
        {
            if (keepAwake.SelectedItem is not KeepAwakeChoice choice || choice.Value == stored.KeepAwake) return;
            SaveWallpaper(stored with { KeepAwake = choice.Value });
        };
        getRuntime.Click += (_, _) =>
        {
            if (!BrowserRuntime.OpenDownload())
                runtime.Text = "Search for “Microsoft Edge WebView2 Runtime” in your browser to install it.";
        };
        checkUpdates.Click += async (_, _) => await CheckForUpdatesAsync();
        reportProblem.Click += (_, _) =>
        {
            if (!ReportProblem())
                updateStatus.Text = "Webby couldn’t open your browser. Report a problem at github.com/iWr4tH/Webby/issues.";
        };
        openDownload.Click += (_, _) =>
        {
            if (availableUpdate is null) return;
            if (!Shell.Open(availableUpdate.Download.AbsoluteUri))
                updateStatus.Text = "Webby couldn’t open the download page. Try again in your browser.";
        };
        launchAtLogin.Click += (_, _) =>
        {
            try
            {
                LaunchAtLogin.SetRegistered(launchAtLogin.Checked);
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException or SecurityException)
            {
                RefreshLaunchAtLogin();
                runtime.Text = "Webby couldn’t change the Windows startup setting.";
            }
        };
    }

    /// <summary>Opens a prefilled GitHub issue in the default browser. Nothing is sent until the user submits it.</summary>
    internal static bool ReportProblem() =>
        Shell.Open(ProblemReport.CurrentAddress(typeof(Updates).Assembly.GetName().Version));

    internal static TableLayoutPanel Rows()
    {
        var rows = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(10), ColumnCount = 1, AutoScroll = true };
        for (int index = 0; index < 12; index++) rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        return rows;
    }

    internal static Label Heading(string text) => new()
    {
        Text = text,
        AutoSize = true,
        Font = new Font(SystemFonts.MessageBoxFont ?? Control.DefaultFont, FontStyle.Bold),
        Margin = new Padding(3, 10, 3, 3)
    };

    internal static Label Hint(string text)
    {
        var label = Hint();
        label.Text = text;
        return label;
    }

    internal void ShowTab(SettingsTab tab)
    {
        tabs.SelectedTab = tab switch
        {
            SettingsTab.ScreenSaver => saverTab,
            SettingsTab.General => generalTab,
            _ => wallpaperTab
        };
        if (tab == SettingsTab.ScreenSaver) saver.Reload();
    }

    private void RememberLayout()
    {
        if (populating || layout.SelectedItem is not LayoutChoice choice) return;
        string[] ids = displays.CheckedIndices.Cast<int>().Select(i => connected[i].Id).ToArray();
        draft = draft.RememberLayout(motionId != null, choice.Value, connected, ids);
    }

    private Display[] MotionScreens() => draft.MotionDisplays == null ? connected : WallpaperPlan.Select(connected, draft.MotionDisplays);

    private void ChooseMovie()
    {
        RememberLayout();
        if (draft.MotionDisplays is { Length: 0 })
        {
            if (motionId != null)
            {
                SetStatus("Select at least one display for the wallpaper.");
                displays.Focus();
                return;
            }
            // No motion display can be checked while editing the website.
            draft = draft with { MotionDisplays = stored.MotionDisplays is { Length: > 0 } ? stored.MotionDisplays : null };
        }
        using var dialog = new MotionGallery(stored.MotionId, stored.LastMotionId, MotionScreens(), draft.MotionLayout);
        openGallery = dialog;
        var result = dialog.ShowDialog(this);
        openGallery = null;
        if (result != DialogResult.OK)
        {
            website.Checked = motionId == null;
            moving.Checked = motionId != null;
            return;
        }
        SwitchSource(dialog.Selection.Id);
        SetStatus("Moving wallpaper selected.");
        enabled.Checked = true;
        ApplyWallpaper();
    }

    private async void SetThumbnail(MotionClip? clip)
    {
        var previous = thumbnail.Image;
        thumbnail.Image = null;
        previous?.Dispose();
        if (clip == null) return;
        var image = await Task.Run(() => MotionArtwork.LoadAsync(clip));
        if (IsDisposed || motionId != clip.Id || thumbnail.Image != null) { image?.Dispose(); return; }
        thumbnail.SizeMode = PictureBoxSizeMode.Zoom;
        thumbnail.Image = image;
    }

    private void SwitchSource(string? id)
    {
        populating = true;
        motionId = id;
        website.Checked = address.Visible = displayWebsites.Visible = id == null;
        moving.Checked = movieRow.Visible = id != null;
        var clip = Preferences.Movies.Find(id);
        movieName.Text = clip?.Title ?? "Video unavailable";
        aspect = Preferences.Movies.ImportedAspect(id);
        SetThumbnail(clip);
        var selected = MotionLibrary.Effective(id == null ? draft.Layout : draft.MotionLayout, id);
        layout.Items.Clear();
        if (id != null) layout.Items.Add(new LayoutChoice(WallpaperLayout.Automatic, true));
        foreach (var value in Enum.GetValues<WallpaperLayout>())
            if (value != WallpaperLayout.Automatic && MotionLibrary.Effective(value, id) == value)
                layout.Items.Add(new LayoutChoice(value, id != null));
        layout.SelectedItem = new LayoutChoice(selected, id != null);
        if (layout.SelectedIndex < 0) layout.SelectedIndex = 0;
        PopulateDisplays(connected, id == null ? draft.Displays : draft.MotionDisplays ?? AllIds(connected));
        populating = false;
        UpdateEnabledControls();
    }

    private void ApplyWallpaper()
    {
        string value = motionId == null ? address.Text.Trim() : stored.Address;
        var selectedLayout = (layout.SelectedItem as LayoutChoice)?.Value ?? WallpaperLayout.Normal;
        if (motionId == null && value.Length > 0 && Website.TryAddress(value, new Size(100, 100)) is null)
        {
            SetStatus("Enter a complete website address that starts with http:// or https://.");
            address.Focus();
            return;
        }
        RememberLayout();
        var ids = motionId == null ? draft.Displays : draft.MotionDisplays ?? AllIds(connected);
        if (enabled.Checked && !WallpaperPlan.HasDisplaySelection(ids))
        {
            SetStatus("Select at least one display for the wallpaper.");
            return;
        }
        if (motionId == null && enabled.Checked && value.Length == 0
            && !WallpaperPlan.CanOmitMainWebsite(connected, ids, selectedLayout, pendingDisplayWebsites))
        {
            SetStatus(selectedLayout is WallpaperLayout.Normal or WallpaperLayout.Span
                ? "Enter a main website for this layout."
                : "Enter a main website or assign a website to every selected display, including disconnected displays.");
            address.Focus();
            return;
        }
        draft = draft with { Address = value, DisplayWebsites = pendingDisplayWebsites };
        SaveWallpaper(stored.ApplySource(draft, motionId) with
        {
            Enabled = enabled.Checked,
            PauseOnBattery = pauseOnBattery.Checked
        });
    }

    internal bool CanSelectTraySource => openGallery == null && Enabled;

    internal bool SelectTraySource(string? id)
    {
        // Apply only the saved layout. Leave the form's edits pending for Apply.
        RememberLayout();
        var next = stored.ApplySource(stored, id) with { Enabled = true };
        if (!SaveWallpaper(next)) return false;
        SwitchSource(id);
        enabled.Checked = true;
        return true;
    }

    private bool SaveWallpaper(WallpaperSettings next)
    {
        try
        {
            Preferences.Save(next);
            stored = next;
            onApply(next);
            return true;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            SetStatus("Webby couldn’t save the settings.");
            return false;
        }
    }

    internal void Populate(WallpaperSettings current, Display[] screens)
    {
        stored = current;
        pendingDisplayWebsites = current.DisplayWebsites;
        address.Text = current.Address;
        connected = screens;
        draft = current.Displays.Length == 0 ? current with { Displays = AllIds(screens).Take(1).ToArray() } : current;
        SwitchSource(current.MotionId);
        enabled.Checked = current.Enabled;
        pauseOnBattery.Checked = current.PauseOnBattery;
        keepAwake.SelectedIndex = Math.Max(0, Array.IndexOf(Enum.GetValues<KeepAwake>(), current.KeepAwake));
        UpdateEnabledControls();
    }

    internal void RefreshGeneral()
    {
        RefreshLaunchAtLogin();
        runtime.Text = BrowserRuntime.Description;
        getRuntime.Visible = !BrowserRuntime.IsAvailable;
    }

    private async Task CheckForUpdatesAsync()
    {
        availableUpdate = null;
        openDownload.Enabled = false;
        checkUpdates.Enabled = false;
        updateStatus.Text = "Checking for updates…";
        try
        {
            string? architecture = Updates.CurrentArchitecture;
            if (architecture is null)
            {
                updateStatus.Text = "No compatible Windows download is available for this processor.";
                return;
            }

            Version installed = typeof(Updates).Assembly.GetName().Version ?? new Version(0, 0, 0);
            Version current = new(installed.Major, installed.Minor, Math.Max(installed.Build, 0));
            UpdateCheckResult result = await Updates.CheckAsync(current, architecture);
            availableUpdate = result.Update;
            if (availableUpdate is null)
                updateStatus.Text = result.HasNewerRelease
                    ? "A newer Webby release exists, but no compatible download is available for this processor."
                    : "Webby is up to date.";
            else
            {
                updateStatus.Text = $"Webby {availableUpdate.Version} is available{(availableUpdate.Preview ? " (preview)" : "")}.";
                openDownload.Enabled = true;
            }
        }
        catch (Exception error) when (error is HttpRequestException or TaskCanceledException or JsonException or InvalidOperationException)
        {
            updateStatus.Text = "Webby couldn’t check for updates. Check your connection and try again.";
        }
        finally
        {
            checkUpdates.Enabled = true;
        }
    }

    internal void RefreshLaunchAtLogin()
    {
        try
        {
            launchAtLogin.Checked = LaunchAtLogin.IsRegistered();
            launchAtLogin.Enabled = true;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or SecurityException)
        {
            launchAtLogin.Enabled = false;
            runtime.Text = "Webby couldn’t read the Windows startup setting.";
        }
    }

    private static string[] AllIds(Display[] screens) => screens.Select(screen => screen.Id).ToArray();

    internal void UpdateDisplays(Display[] screens)
    {
        RememberLayout();
        populating = true;
        PopulateDisplays(screens, motionId == null ? draft.Displays : draft.MotionDisplays ?? AllIds(screens));
        populating = false;
        UpdateSummary();
        openGallery?.UpdateScreens(MotionScreens());
        saver.UpdateDisplays(screens);
    }

    private void PopulateDisplays(Display[] screens, string[] selected)
    {
        connected = screens;
        displays.Items.Clear();
        for (int index = 0; index < screens.Length; index++)
        {
            var screen = screens[index];
            bool isChecked = selected.Contains(screen.Id, StringComparer.OrdinalIgnoreCase);
            displays.Items.Add(DisplayButtons.Title(screens, index), isChecked);
        }
        UpdateCount(displays.CheckedItems.Count);
    }

    private void UpdateCount(int selected) =>
        count.Text = $"Displays · {selected} of {connected.Length} selected";

    internal void SetStatus(string value) => status.Text = value;

    private void UpdateEnabledControls()
    {
        foreach (Control control in new Control[] { address, displays, layout, displayWebsites, pauseOnBattery })
            control.Enabled = enabled.Checked;
        UpdateLayoutDescription();
    }

    private void UpdateSummary()
    {
        if (motionId == null || populating || IsDisposed) return;
        RememberLayout();
        var plan = MotionPreviewPlan.Create(MotionScreens(), draft.MotionLayout, aspect, false);
        movieSummary.Text = plan.Summary + (plan.Canvases.Length == 1
            ? $" · {plan.Bounds.Width} × {plan.Bounds.Height}" : "");
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) thumbnail.Image?.Dispose();
        base.Dispose(disposing);
    }

    private void UpdateLayoutDescription()
    {
        UpdateSummary();
        var value = (layout.SelectedItem as LayoutChoice)?.Value ?? WallpaperLayout.Normal;
        if (motionId != null)
        {
            displayWebsites.Enabled = false;
            help.Text = value switch
            {
                WallpaperLayout.Automatic => "Span a row of landscape displays. Other arrangements show a scene on each display.",
                WallpaperLayout.Normal => "Fill the first checked display with a silent video loop.",
                WallpaperLayout.Span => "Fill the combined area of all checked displays with one scene.",
                _ => "Fill each checked display with the same scene."
            };
            return;
        }
        help.Text = LayoutChoice.Describe(value);
        displayWebsites.Enabled = enabled.Checked && value is WallpaperLayout.Repeat or WallpaperLayout.Fill or WallpaperLayout.Tile;
    }

    private sealed record LayoutChoice(WallpaperLayout Value, bool Moving)
    {
        public string Title => Value switch
        {
            WallpaperLayout.Automatic => "Automatic",
            WallpaperLayout.Normal => "One display",
            WallpaperLayout.Repeat => Moving ? "Each display" : "Each display (choose a website per display)",
            WallpaperLayout.Span => Moving ? "Span across displays" : "Span one website across the displays",
            WallpaperLayout.Fill => "Image: fill each display",
            WallpaperLayout.Tile => "Image: tile on each display",
            _ => Value.ToString()
        };

        internal static string Describe(WallpaperLayout value) => value switch
        {
            WallpaperLayout.Normal => "Shows the website on the first checked display only.",
            WallpaperLayout.Repeat => "Shows a page on every checked display. Use Websites by display to give a display its own website; the others show the website above.",
            WallpaperLayout.Span => "Stretches one page across all checked displays as if they were one big screen. It uses the website above; websites by display are kept for later.",
            WallpaperLayout.Fill => "For a direct image address: fills each checked display, cropping as needed.",
            WallpaperLayout.Tile => "For a direct image address: repeats the image at its original size on each checked display.",
            _ => ""
        };
    }

    private sealed record KeepAwakeChoice(KeepAwake Value)
    {
        public string Title => KeepAwakeState.Title(Value);
    }
}

/// <summary>Screen saver settings, shown as a tab in Webby Settings and as the dialog Windows opens.</summary>
sealed class SaverSettingsPanel : UserControl
{
    private readonly TextBox input = new() { Dock = DockStyle.Fill, PlaceholderText = "https://example.org", AccessibleName = "Screen saver website" };
    private readonly CheckBox span = new() { AutoSize = true, Text = "Span one website across all displays" };
    private readonly Button displayWebsites = new() { Text = "Websites by display…", AutoSize = true };
    private readonly Label displayHelp = SettingsForm.Hint();
    private readonly Label status = SettingsForm.Hint();
    private Dictionary<string, string>? assignments;
    private Display[] connected = Displays.Connected();

    internal event EventHandler? Saved;

    internal SaverSettingsPanel(bool dialog = false)
    {
        var rows = SettingsForm.Rows();
        rows.Controls.Add(SettingsForm.Heading("Website"), 0, 0);
        rows.Controls.Add(input, 0, 1);
        rows.Controls.Add(SettingsForm.Hint("The screen saver uses its own website and a fresh, muted browser session each time. "
            + "Choose a page that opens without signing in."), 0, 2);
        rows.Controls.Add(SettingsForm.Heading("Displays"), 0, 3);
        rows.Controls.Add(span, 0, 4);
        var displayActions = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Fill };
        displayActions.Controls.Add(displayWebsites);
        displayActions.Controls.Add(DisplayButtons.Identify(() => connected));
        rows.Controls.Add(displayActions, 0, 5);
        rows.Controls.Add(displayHelp, 0, 6);
        rows.Controls.Add(status, 0, 7);

        var buttons = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.RightToLeft, AutoSize = true };
        var save = new Button { Text = "Save", AutoSize = true };
        buttons.Controls.Add(save);
        if (dialog)
            buttons.Controls.Add(new Button { Text = "Cancel", AutoSize = true, DialogResult = DialogResult.Cancel });
        var preview = new Button { Text = "Preview", AutoSize = true };
        var windowsSettings = new Button { Text = "Use as Windows screen saver…", AutoSize = true };
        buttons.Controls.Add(preview);
        if (!dialog) buttons.Controls.Add(windowsSettings);
        rows.Controls.Add(buttons, 0, 8);
        rows.Controls.Add(SettingsForm.Hint("Windows decides when the screen saver starts and whether to ask for your password. "
            + "Set the wait time in Windows Screen Saver Settings."), 0, 9);
        Controls.Add(rows);
        SaveButton = save;

        span.CheckedChanged += (_, _) => UpdateDisplayOptions();
        displayWebsites.Click += (_, _) =>
        {
            using var picker = new DisplayWebsiteSettingsForm(connected, assignments,
                "Leave a display blank to use the screen saver website.");
            if (picker.ShowDialog(this) == DialogResult.OK) assignments = picker.Assignments;
        };
        save.Click += (_, _) => { if (Save()) Saved?.Invoke(this, EventArgs.Empty); };
        preview.Click += (_, _) =>
        {
            if (!Save()) return;
            if (!Shell.PreviewScreenSaver()) status.Text = "Webby couldn’t start the preview.";
        };
        windowsSettings.Click += (_, _) =>
        {
            if (!Save()) return;
            status.Text = Shell.InstallScreenSaver() ?? "In Screen Saver Settings, check that Webby is selected and choose the wait time.";
        };
        Reload();
    }

    internal Button SaveButton { get; }

    internal void Reload()
    {
        var settings = Preferences.Saver();
        input.Text = settings.Address;
        span.Checked = settings.Span;
        assignments = settings.DisplayWebsites;
        status.Text = BrowserRuntime.IsAvailable ? "" : BrowserRuntime.Description;
        UpdateDisplayOptions();
    }

    internal void UpdateDisplays(Display[] screens) => connected = screens;

    private void UpdateDisplayOptions()
    {
        displayWebsites.Enabled = !span.Checked;
        displayHelp.Text = span.Checked
            ? "One page stretches across every display. Websites by display are kept for when Span is off."
            : "Each display shows its own page. Use Websites by display to give a display a different website.";
    }

    private bool Save()
    {
        string value = input.Text.Trim();
        if (!Website.CanSaveScreenSaver(value, span.Checked))
        {
            status.Text = string.IsNullOrWhiteSpace(value)
                ? "Enter a main website when Span is on."
                : "Enter a complete website address that starts with http:// or https://.";
            input.Focus();
            return false;
        }
        try
        {
            Preferences.Save(new SaverSettings(value, span.Checked, assignments));
            status.Text = "Saved.";
            return true;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            status.Text = "Webby couldn’t save the screen saver settings.";
            return false;
        }
    }
}

/// <summary>The dialog Windows opens from Screen Saver Settings → Settings.</summary>
sealed class SaverSettingsForm : Form
{
    internal SaverSettingsForm()
    {
        Text = "Webby Screen Saver";
        StartPosition = FormStartPosition.CenterParent;
        FormBorderStyle = FormBorderStyle.FixedDialog;
        AutoScaleMode = AutoScaleMode.Dpi;
        MinimizeBox = false;
        MaximizeBox = false;
        ShowInTaskbar = false;
        ClientSize = new Size(480, 400);
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        var panel = new SaverSettingsPanel(dialog: true) { Dock = DockStyle.Fill };
        panel.Saved += (_, _) => DialogResult = DialogResult.OK;
        Controls.Add(panel);
        AcceptButton = panel.SaveButton;
        CancelButton = panel.Controls.OfType<TableLayoutPanel>().SelectMany(rows => rows.Controls.OfType<FlowLayoutPanel>())
            .SelectMany(flow => flow.Controls.OfType<Button>()).FirstOrDefault(button => button.DialogResult == DialogResult.Cancel);
    }
}

sealed class DisplayWebsiteSettingsForm : Form
{
    internal Dictionary<string, string> Assignments { get; }

    internal DisplayWebsiteSettingsForm(Display[] screens, IReadOnlyDictionary<string, string>? websites, string helpText)
    {
        Assignments = websites is null ? new(StringComparer.OrdinalIgnoreCase) : new(websites, StringComparer.OrdinalIgnoreCase);
        Text = "Websites by display";
        StartPosition = FormStartPosition.CenterParent;
        FormBorderStyle = FormBorderStyle.FixedDialog;
        AutoScaleMode = AutoScaleMode.Dpi;
        MinimizeBox = false;
        MaximizeBox = false;
        ShowInTaskbar = false;
        ClientSize = new Size(560, Math.Clamp(155 + 34 * screens.Length, 210, 440));

        var rows = new TableLayoutPanel { Dock = DockStyle.Fill, AutoScroll = true, ColumnCount = 2, Padding = new Padding(14) };
        rows.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        rows.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        var help = new Label { Text = helpText, AutoSize = true };
        rows.Controls.Add(help, 0, 0);
        rows.SetColumnSpan(help, 2);
        var inputs = new Dictionary<string, TextBox>();
        for (int index = 0; index < screens.Length; index++)
        {
            Display display = screens[index];
            string label = DisplayButtons.Title(screens, index);
            var field = new TextBox
            {
                Dock = DockStyle.Fill,
                PlaceholderText = "Same as the main website",
                AccessibleName = label,
                Text = Assignments.GetValueOrDefault(display.Id) ?? ""
            };
            rows.Controls.Add(new Label { Text = label, AutoSize = true, Anchor = AnchorStyles.Left }, 0, index + 1);
            rows.Controls.Add(field, 1, index + 1);
            inputs[display.Id] = field;
        }

        var status = new Label { AutoSize = true };
        rows.Controls.Add(status, 0, screens.Length + 1);
        rows.SetColumnSpan(status, 2);
        var buttons = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.RightToLeft, AutoSize = true };
        var save = new Button { Text = "Done", AutoSize = true };
        var cancel = new Button { Text = "Cancel", AutoSize = true, DialogResult = DialogResult.Cancel };
        buttons.Controls.Add(save);
        buttons.Controls.Add(cancel);
        buttons.Controls.Add(DisplayButtons.Identify(() => screens));
        rows.Controls.Add(buttons, 0, screens.Length + 2);
        rows.SetColumnSpan(buttons, 2);
        Controls.Add(rows);
        AcceptButton = save;
        CancelButton = cancel;

        save.Click += (_, _) =>
        {
            foreach (TextBox field in inputs.Values)
            {
                if (field.Text.Trim().Length > 0 && Website.TryAddress(field.Text, new Size(100, 100)) is null)
                {
                    status.Text = "Use a complete address that starts with http:// or https://.";
                    field.Focus();
                    return;
                }
            }
            foreach (var (id, field) in inputs)
            {
                string value = field.Text.Trim();
                if (value.Length == 0) Assignments.Remove(id);
                else Assignments[id] = value;
            }
            DialogResult = DialogResult.OK;
        };
    }
}

static class DisplayButtons
{
    internal static Button Identify(Func<Display[]> displays)
    {
        var button = new Button { Text = "Identify Displays", AutoSize = true };
        button.AccessibleDescription = "Show each display’s number on its screen for three seconds.";
        button.Click += (_, _) => DisplayIdentifier.ShowFor(displays());
        return button;
    }

    /// <summary>The label used everywhere a display is listed. Display 1 is always the main display.</summary>
    internal static string Title(Display[] screens, int index)
    {
        var bounds = screens[index].Bounds;
        string main = index == 0 ? " (main)" : "";
        return $"Display {index + 1}{main} · {bounds.Width} × {bounds.Height}";
    }
}

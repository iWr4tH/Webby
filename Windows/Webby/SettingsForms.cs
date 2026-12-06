using System.Security;

namespace Webby;

sealed class SettingsForm : Form
{
    private readonly TextBox address = new() { Dock = DockStyle.Fill, PlaceholderText = "https://example.org" };
    private readonly CheckedListBox displays = new() { Dock = DockStyle.Fill, CheckOnClick = true, IntegralHeight = false };
    private readonly ComboBox layout = new() { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill };
    private readonly CheckBox enabled = new() { Text = "Show wallpaper", AutoSize = true };
    private readonly CheckBox pauseOnBattery = new() { Text = "Deactivate while on battery", AutoSize = true };
    private readonly CheckBox launchAtLogin = new() { Text = "Launch at login", AutoSize = true };
    private readonly Label count = new() { AutoSize = true };
    private readonly Label help = new() { AutoSize = true, MaximumSize = new Size(420, 0) };
    private readonly Label status = new() { AutoSize = true, MaximumSize = new Size(420, 0) };
    private WallpaperSettings stored = new("", WallpaperLayout.Normal, [], false);
    private Display[] connected = [];
    private Dictionary<string, string>? pendingDisplayWebsites;

    internal SettingsForm(Action<WallpaperSettings> onApply)
    {
        Text = "Webby";
        StartPosition = FormStartPosition.CenterScreen;
        AutoScaleMode = AutoScaleMode.Dpi;
        MinimumSize = new Size(450, 420);
        ClientSize = new Size(455, 420);
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);

        var rows = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(18), ColumnCount = 1 };
        rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        rows.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        for (int index = 0; index < 8; index++) rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));

        rows.Controls.Add(new Label { Text = "Default wallpaper website", AutoSize = true }, 0, 0);
        rows.Controls.Add(address, 0, 1);
        rows.Controls.Add(count, 0, 2);
        rows.Controls.Add(displays, 0, 3);
        rows.Controls.Add(layout, 0, 5);
        rows.Controls.Add(help, 0, 6);
        rows.Controls.Add(enabled, 0, 7);
        rows.Controls.Add(pauseOnBattery, 0, 8);
        rows.Controls.Add(launchAtLogin, 0, 9);
        rows.Controls.Add(status, 0, 10);
        var buttons = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoSize = true, FlowDirection = FlowDirection.RightToLeft };
        var apply = new Button { Text = "Apply", AutoSize = true };
        var configure = new Button { Text = "Screen saver…", AutoSize = true };
        var displayWebsites = new Button { Text = "Websites by display…", AutoSize = true };
        buttons.Controls.Add(apply);
        buttons.Controls.Add(configure);
        var displayActions = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Fill };
        var identify = DisplayButtons.Identify(() => connected);
        displayActions.Controls.Add(displayWebsites);
        displayActions.Controls.Add(identify);
        rows.Controls.Add(displayActions, 0, 4);
        rows.Controls.Add(buttons, 0, 11);
        Controls.Add(rows);
        AcceptButton = apply;

        address.AccessibleName = "Default wallpaper website";
        displays.AccessibleName = "Displays";
        layout.AccessibleName = "Wallpaper layout";
        layout.Items.AddRange(Enum.GetValues<WallpaperLayout>().Cast<object>().ToArray());
        layout.SelectedIndexChanged += (_, _) =>
        {
            UpdateLayoutDescription();
            displayWebsites.Enabled = (WallpaperLayout?)layout.SelectedItem != WallpaperLayout.Span;
        };
        displayWebsites.Click += (_, _) =>
        {
            using var dialog = new DisplayWebsiteSettingsForm(connected, pendingDisplayWebsites);
            if (dialog.ShowDialog(this) == DialogResult.OK) pendingDisplayWebsites = dialog.Assignments;
        };
        displays.ItemCheck += (_, args) =>
        {
            int change = (args.NewValue == CheckState.Checked ? 1 : 0) - (args.CurrentValue == CheckState.Checked ? 1 : 0);
            count.Text = $"Displays · {displays.CheckedItems.Count + change} of {connected.Length} selected";
        };
        configure.Click += (_, _) =>
        {
            using var dialog = new SaverSettingsForm();
            dialog.ShowDialog(this);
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
                SetStatus("Webby couldn’t change the Windows startup setting.");
            }
        };
        apply.Click += (_, _) =>
        {
            string value = address.Text.Trim();
            var selectedLayout = (WallpaperLayout)(layout.SelectedItem ?? WallpaperLayout.Normal);
            bool needsDefault = enabled.Checked && (selectedLayout == WallpaperLayout.Span || pendingDisplayWebsites?.Count is not > 0);
            if ((needsDefault || value.Length > 0) && Website.TryAddress(value, new Size(100, 100)) is null)
            {
                SetStatus("Enter a complete http:// or https:// website address.");
                return;
            }
            var checkedIds = displays.CheckedIndices.Cast<int>().Select(index => connected[index].Id).ToHashSet(StringComparer.OrdinalIgnoreCase);
            var available = connected.Select(display => display.Id).ToHashSet(StringComparer.OrdinalIgnoreCase);
            var ids = stored.Displays.Where(id => !available.Contains(id) || checkedIds.Contains(id))
                .Concat(connected.Where(display => checkedIds.Contains(display.Id)).Select(display => display.Id))
                .Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
            try
            {
                var next = new WallpaperSettings(value, selectedLayout, ids, enabled.Checked, pendingDisplayWebsites, pauseOnBattery.Checked);
                Preferences.Save(next);
                stored = next;
                onApply(next);
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                SetStatus("Webby couldn’t save the settings.");
            }
        };
    }

    internal void Populate(WallpaperSettings current, Display[] screens)
    {
        stored = current;
        pendingDisplayWebsites = current.DisplayWebsites;
        address.Text = current.Address;
        layout.SelectedItem = current.Layout;
        if (layout.SelectedIndex < 0) layout.SelectedItem = WallpaperLayout.Normal;
        enabled.Checked = current.Enabled;
        pauseOnBattery.Checked = current.PauseOnBattery;
        PopulateDisplays(screens, current.Displays);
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
            SetStatus("Webby couldn’t read the Windows startup setting.");
        }
    }

    internal void UpdateDisplays(Display[] screens)
    {
        var selected = displays.CheckedIndices.Cast<int>().Select(index => connected[index].Id)
            .Concat(stored.Displays.Where(id => !connected.Any(display => display.Id == id))).ToArray();
        PopulateDisplays(screens, selected);
    }

    private void PopulateDisplays(Display[] screens, string[] selected)
    {
        connected = screens;
        displays.Items.Clear();
        for (int index = 0; index < screens.Length; index++)
        {
            var screen = screens[index];
            bool isChecked = selected.Length == 0 ? index == 0 : selected.Contains(screen.Id, StringComparer.OrdinalIgnoreCase);
            displays.Items.Add($"Display {index + 1} · {screen.Bounds.Width} × {screen.Bounds.Height}", isChecked);
        }
        count.Text = $"Displays · {displays.CheckedItems.Count} of {screens.Length} selected";
    }

    internal void SetStatus(string value) => status.Text = value;

    private void UpdateLayoutDescription()
    {
        help.Text = (WallpaperLayout)(layout.SelectedItem ?? WallpaperLayout.Normal) switch
        {
            WallpaperLayout.Normal => "Show the website on the first selected display.",
            WallpaperLayout.Repeat => "Show a page on each selected display. Use Websites by display to pick separate sites.",
            WallpaperLayout.Span => "Show the default website across the selected displays. Separate websites are kept for other layouts.",
            WallpaperLayout.Fill => "Crop a direct image to fill each selected display.",
            WallpaperLayout.Tile => "Repeat a direct image at its original size on each selected display.",
            _ => ""
        };
    }
}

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
        ClientSize = new Size(455, 232);
        var settings = Preferences.Saver();
        var assignments = settings.DisplayWebsites;
        var rows = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, Padding = new Padding(16) };
        var input = new TextBox
        {
            Text = settings.Address,
            Dock = DockStyle.Fill,
            PlaceholderText = "https://example.org",
            AccessibleName = "Default screen saver website"
        };
        var span = new CheckBox { AutoSize = true, Text = "Span across displays", Checked = settings.Span };
        var status = new Label { AutoSize = true, MaximumSize = new Size(380, 0) };
        var buttons = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.RightToLeft, AutoSize = true };
        var save = new Button { Text = "Save", AutoSize = true };
        var cancel = new Button { Text = "Cancel", AutoSize = true, DialogResult = DialogResult.Cancel };
        buttons.Controls.Add(save);
        buttons.Controls.Add(cancel);
        var displayWebsites = new Button { Text = "Websites by display…", AutoSize = true, Enabled = !span.Checked };
        var displayHelp = new Label { AutoSize = true, MaximumSize = new Size(410, 0) };
        void UpdateDisplayOptions()
        {
            displayWebsites.Enabled = !span.Checked;
            displayHelp.Text = span.Checked
                ? "Span uses the default website. Separate websites are kept for later."
                : "Use the default website on every display or choose separate websites.";
        }
        span.CheckedChanged += (_, _) => UpdateDisplayOptions();
        UpdateDisplayOptions();
        displayWebsites.Click += (_, _) =>
        {
            using var dialog = new DisplayWebsiteSettingsForm(Displays.Connected(), assignments);
            if (dialog.ShowDialog(this) == DialogResult.OK) assignments = dialog.Assignments;
        };
        rows.Controls.Add(new Label { Text = "Default screen saver website", AutoSize = true }, 0, 0);
        rows.Controls.Add(input, 0, 1);
        rows.Controls.Add(new Label { Text = "Use a website that opens without signing in.", AutoSize = true }, 0, 2);
        rows.Controls.Add(span, 0, 3);
        var displayActions = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Fill };
        displayActions.Controls.Add(displayWebsites);
        displayActions.Controls.Add(DisplayButtons.Identify(Displays.Connected));
        rows.Controls.Add(displayActions, 0, 4);
        rows.Controls.Add(displayHelp, 0, 5);
        rows.Controls.Add(status, 0, 6);
        rows.Controls.Add(buttons, 0, 7);
        Controls.Add(rows);
        AcceptButton = save;
        CancelButton = cancel;
        save.Click += (_, _) =>
        {
            string value = input.Text.Trim();
            if (value.Length > 0 && Website.TryAddress(value, new Size(100, 100)) is null)
            {
                status.Text = "Enter a complete http:// or https:// address.";
                return;
            }
            try
            {
                Preferences.Save(new SaverSettings(value, span.Checked, assignments));
                DialogResult = DialogResult.OK;
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                status.Text = "Webby couldn’t save the screen saver settings.";
            }
        };
    }
}

sealed class DisplayWebsiteSettingsForm : Form
{
    internal Dictionary<string, string> Assignments { get; }

    internal DisplayWebsiteSettingsForm(Display[] screens, IReadOnlyDictionary<string, string>? websites)
    {
        Assignments = websites is null ? new(StringComparer.OrdinalIgnoreCase) : new(websites, StringComparer.OrdinalIgnoreCase);
        Text = "Websites by display";
        StartPosition = FormStartPosition.CenterParent;
        FormBorderStyle = FormBorderStyle.FixedDialog;
        AutoScaleMode = AutoScaleMode.Dpi;
        MinimizeBox = false;
        MaximizeBox = false;
        ShowInTaskbar = false;
        ClientSize = new Size(520, Math.Clamp(155 + 34 * screens.Length, 210, 440));

        var rows = new TableLayoutPanel { Dock = DockStyle.Fill, AutoScroll = true, ColumnCount = 2, Padding = new Padding(14) };
        rows.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        rows.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        var help = new Label { Text = "Enter separate addresses or leave a display blank to use the default website.", AutoSize = true };
        rows.Controls.Add(help, 0, 0);
        rows.SetColumnSpan(help, 2);
        var inputs = new Dictionary<string, TextBox>();
        for (int index = 0; index < screens.Length; index++)
        {
            Display display = screens[index];
            string label = $"Display {index + 1} · {display.Bounds.Width} × {display.Bounds.Height}";
            var field = new TextBox
            {
                Dock = DockStyle.Fill,
                PlaceholderText = "Use default website",
                AccessibleName = label,
                Text = Assignments.GetValueOrDefault(display.Id) ?? ""
            };
            rows.Controls.Add(new Label { Text = label, AutoSize = true }, 0, index + 1);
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
                    status.Text = "Use a complete http:// or https:// address.";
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
}

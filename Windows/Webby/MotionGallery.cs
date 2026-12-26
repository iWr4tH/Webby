using System.ComponentModel;

namespace Webby;

sealed class MotionGallery : Form
{
    private readonly Panel preview = new() { Dock = DockStyle.Fill, BackColor = Color.Black };
    private readonly Label status = new() { AutoSize = true, MaximumSize = new Size(600, 0), UseMnemonic = false };
    private readonly ComboBox imports = new() { DropDownStyle = ComboBoxStyle.DropDownList, Width = 295, AccessibleName = "My videos" };
    private readonly Button remove = new() { Text = "Remove…", AutoSize = true };
    private readonly CheckBox previewRow = new() { Text = "Preview three displays", AutoSize = true };
    private readonly Button apply = new() { Text = "Set Wallpaper", AutoSize = true, Enabled = false, DialogResult = DialogResult.OK };
    private readonly Dictionary<Button, MotionClip> tiles = [];
    private readonly string? active;
    private BrowserSurface? page;
    internal MotionClip Selection { get; private set; }

    internal MotionGallery(string? activeId)
    {
        active = activeId;
        Selection = Preferences.Movies.Find(active) ?? MotionLibrary.Bundled[0];
        Text = "Moving Wallpapers";
        AutoScaleMode = AutoScaleMode.Dpi;
        StartPosition = FormStartPosition.CenterParent;
        MinimizeBox = false;
        ShowInTaskbar = false;
        ClientSize = new Size(680, 590);
        MinimumSize = new Size(540, 485);
        var rows = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(14), ColumnCount = 1 };
        rows.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        for (int i = 0; i < 4; i++) rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        var cards = new TableLayoutPanel { Dock = DockStyle.Fill, AutoSize = true, ColumnCount = 2 };
        cards.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        cards.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        foreach (var clip in MotionLibrary.Bundled)
        {
            using var stream = MotionLibrary.Resource(clip.Id + ".jpg");
            using var image = Image.FromStream(stream);
            var button = new Button
            {
                Text = clip.Title, Dock = DockStyle.Fill, Height = 66, FlatStyle = FlatStyle.Flat,
                Image = new Bitmap(image, new Size(88, 50)), TextImageRelation = TextImageRelation.ImageBeforeText
            };
            button.Click += (_, _) => ShowClip(clip);
            tiles.Add(button, clip);
            cards.Controls.Add(button);
        }

        var files = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoSize = true };
        var import = new Button { Text = "Import MP4…", AutoSize = true };
        files.Controls.AddRange([import, imports, remove]);
        import.Click += async (_, _) =>
        {
            using var picker = new OpenFileDialog { Title = "Import a silent loop into Webby", Filter = "MP4 videos|*.mp4" };
            if (picker.ShowDialog(this) != DialogResult.OK) return;
            Enabled = false;
            try
            {
                var clip = await Task.Run(() => Preferences.Movies.Import(picker.FileName));
                if (IsDisposed) return;
                ReloadImports();
                ShowClip(clip, newImport: true);
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                status.Text = "Couldn’t copy this video. Choose a readable H.264 MP4.";
            }
            finally { if (!IsDisposed) Enabled = true; }
        };
        imports.SelectionChangeCommitted += (_, _) =>
        {
            if (imports.SelectedItem is MotionClip clip) ShowClip(clip);
        };
        remove.Click += (_, _) =>
        {
            if (Selection.Id == active || !Selection.Imported) return;
            if (MessageBox.Show(this, "Remove this video from Webby? Your original file will stay where it is.",
                Text, MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return;
            var clip = Selection;
            ShowClip(MotionLibrary.Bundled[0]);
            try { Preferences.Movies.Remove(clip); }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                MessageBox.Show(this, "The copy is in use. Close the preview and try again.", Text);
            }
            ReloadImports();
        };

        var actions = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoSize = true, FlowDirection = FlowDirection.RightToLeft };
        var cancel = new Button { Text = "Cancel", AutoSize = true, DialogResult = DialogResult.Cancel };
        actions.Controls.AddRange([apply, cancel, previewRow]);
        previewRow.CheckedChanged += (_, _) => ShowClip(Selection);
        AcceptButton = apply;
        CancelButton = cancel;
        rows.Controls.Add(preview, 0, 0);
        rows.Controls.Add(status, 0, 1);
        rows.Controls.Add(cards, 0, 2);
        rows.Controls.Add(files, 0, 3);
        rows.Controls.Add(actions, 0, 4);
        Controls.Add(rows);
        preview.SizeChanged += (_, _) => { if (page != null) page.Size = preview.ClientSize; };
        Shown += (_, _) => { ReloadImports(); ShowClip(Selection); };
    }

    private void ReloadImports()
    {
        imports.Items.Clear();
        try { imports.Items.AddRange(Preferences.Movies.Imports()); }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            MessageBox.Show(this, "Webby couldn’t read the imported videos.", Text);
        }
        imports.Visible = imports.Items.Count > 0;
    }

    private void ShowClip(MotionClip clip, bool newImport = false)
    {
        Selection = clip;
        previewRow.Visible = !clip.Imported;
        imports.SelectedItem = clip.Imported ? clip : null;
        remove.Visible = clip.Imported;
        remove.Enabled = active != clip.Id;
        status.Text = $"{clip.Title}  ·  Loading…";
        apply.Enabled = false;
        foreach (var (tile, item) in tiles)
            tile.FlatAppearance.BorderColor = item == clip ? SystemColors.Highlight : SystemColors.ControlLight;
        page?.Dispose();
        page = null;
        try
        {
            bool row = !clip.Imported && previewRow.Checked;
            var movie = Preferences.Movies.Prepare(clip.Id, row ? new Size(640, 120) : default);
            if (row) movie = movie with { Address = new Uri(movie.Address, "?preview=3") };
            page = new BrowserSurface(preview: preview.Handle);
            page.Place(new Surface(preview.ClientRectangle, []));
            _ = page.BrowseAsync(_ => movie.Address, WallpaperLayout.Normal,
                BrowserSurface.CreateEnvironmentAsync(Preferences.MovieProfile), error => status.Text = error,
                movie, ready =>
                {
                    apply.Enabled = ready;
                    if (!ready) return;
                    newImport = false;
                    status.Text = $"{clip.Title}  ·  Silent loop";
                }, () =>
                {
                    if (!newImport) return;
                    newImport = false;
                    // Close the player outside its WebView2 callback before removing this failed copy.
                    BeginInvoke(() =>
                    {
                        if (IsDisposed || Selection != clip) return;
                        page?.Dispose();
                        page = null;
                        try { Preferences.Movies.Remove(clip); }
                        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { return; }
                        ReloadImports();
                        remove.Visible = false;
                    });
                });
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or Win32Exception)
        {
            status.Text = "Video unavailable. Choose another wallpaper.";
        }
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            page?.Dispose();
            page = null;
            foreach (var tile in tiles.Keys) tile.Image?.Dispose();
        }
        base.Dispose(disposing);
    }
}

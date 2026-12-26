using System.ComponentModel;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using Microsoft.Web.WebView2.Core;
using Windows.Storage;
using Windows.Storage.FileProperties;

namespace Webby;

static class MotionArtwork
{
    // Own the decoded pixels, never the stream or a handle to the user's copy.
    internal static async Task<Bitmap?> LoadAsync(MotionClip clip)
    {
        try
        {
            if (clip.Imported)
            {
                var file = await StorageFile.GetFileFromPathAsync(Preferences.Movies.MovieFile(clip));
                using var thumbnail = await file.GetThumbnailAsync(ThumbnailMode.VideosView, 640);
                if (thumbnail == null || thumbnail.Type != ThumbnailType.Image) return null;
                using var source = thumbnail.AsStreamForRead();
                return Decode(source);
            }
            using var stream = MotionLibrary.Resource(clip.Id + ".jpg");
            return Decode(stream);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or ExternalException
            or ArgumentException or NotSupportedException) { return null; }

        static Bitmap Decode(Stream stream)
        {
            using var image = Image.FromStream(stream);
            var scale = Math.Min(1, 720.0 / Math.Max(image.Width, image.Height));
            return new Bitmap(image, Math.Max(1, (int)(image.Width * scale)), Math.Max(1, (int)(image.Height * scale)));
        }
    }

    internal static void Draw(Graphics graphics, Image image, Rectangle area)
    {
        float scale = Math.Max((float)area.Width / image.Width, (float)area.Height / image.Height);
        float w = area.Width / scale, h = area.Height / scale;
        graphics.DrawImage(image, area, (image.Width - w) / 2, (image.Height - h) / 2, w, h, GraphicsUnit.Pixel);
    }

    internal static GraphicsPath Rounded(Rectangle area, int radius)
    {
        int d = Math.Max(1, Math.Min(2 * radius, Math.Min(area.Width, area.Height)));
        var path = new GraphicsPath();
        path.AddArc(area.Left, area.Top, d, d, 180, 90);
        path.AddArc(area.Right - d, area.Top, d, d, 270, 90);
        path.AddArc(area.Right - d, area.Bottom - d, d, d, 0, 90);
        path.AddArc(area.Left, area.Bottom - d, d, d, 90, 90);
        path.CloseFigure();
        return path;
    }
}

sealed class MotionCard : Button
{
    internal MotionClip? Clip { get; }
    private readonly bool current;
    internal bool Selected { get; private set; }

    internal MotionCard(MotionClip? clip, string? active)
    {
        Clip = clip;
        current = clip != null && clip.Id == active;
        Text = clip?.Title ?? "Import MP4…";
        UseMnemonic = false;
        AccessibleName = Text + (current ? ", Current wallpaper" : "");
        DoubleBuffered = true;
        Cursor = Cursors.Hand;
    }

    internal void Mark(bool selected)
    {
        Selected = selected;
        AccessibleDescription = selected ? "Selected for preview" : "";
        Invalidate();
    }

    protected override bool IsInputKey(Keys keyData) =>
        keyData is Keys.Left or Keys.Right || base.IsInputKey(keyData);

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.Clear(BackColor);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        int pad = LogicalToDeviceUnits(5);
        int caption = Font.Height + pad;
        var area = Rectangle.Inflate(ClientRectangle, -pad, -pad);
        if (Clip != null) area.Height -= caption;
        if (area.Width <= 0 || area.Height <= 0) return;
        using var path = MotionArtwork.Rounded(area, pad * 2);
        g.FillPath(SystemBrushes.ControlLight, path);
        const TextFormatFlags center = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix;
        if (Clip == null)
        {
            using var outline = new Pen(SystemColors.GrayText) { DashStyle = DashStyle.Dash };
            g.DrawPath(outline, path);
            using var plus = new Font(Font.FontFamily, Font.Size * 2);
            TextRenderer.DrawText(g, "+", plus, new Rectangle(area.X, area.Y, area.Width, area.Height - caption), ForeColor, center);
            area.Offset(0, caption);
            TextRenderer.DrawText(g, Text, Font, area, ForeColor, center);
        }
        else
        {
            var state = g.Save();
            g.SetClip(path);
            if (Image != null) MotionArtwork.Draw(g, Image, area);
            else TextRenderer.DrawText(g, "MP4", Font, area, ForeColor, center);
            g.Restore(state);
            if (Selected)
            {
                using var pen = new Pen(SystemColors.Highlight, LogicalToDeviceUnits(3));
                g.DrawPath(pen, path);
            }
            var label = new Rectangle(area.Left, area.Bottom + pad, area.Width, Font.Height);
            if (current)
            {
                const string badge = "✓ Current";
                var size = TextRenderer.MeasureText(g, badge, Font);
                TextRenderer.DrawText(g, badge, Font, label, SystemColors.Highlight,
                    TextFormatFlags.Right | TextFormatFlags.VerticalCenter);
                label.Width = Math.Max(0, label.Width - size.Width - pad);
            }
            TextRenderer.DrawText(g, Text, Font, label, ForeColor,
                TextFormatFlags.EndEllipsis | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix);
        }
        if (Focused && ShowFocusCues) ControlPaint.DrawFocusRectangle(g, ClientRectangle);
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) Image?.Dispose();
        base.Dispose(disposing);
    }
}

sealed class MotionGallery : Form
{
    private readonly Label title = new() { Dock = DockStyle.Fill, AutoEllipsis = true, UseMnemonic = false };
    private readonly Label metadata = new() { AutoSize = true, ForeColor = SystemColors.GrayText };
    private readonly RadioButton one = Choice("One display");
    private readonly RadioButton mine = Choice("My displays");
    private readonly Panel preview = new() { Dock = DockStyle.Fill, Margin = Padding.Empty };
    private readonly Panel resolutions = new() { Dock = DockStyle.Fill, Height = 22, Margin = Padding.Empty };
    private readonly Button remove = new() { Text = "Remove…", AutoSize = true };
    private readonly Button stop = new() { Text = "Cancel Import", AutoSize = true, Visible = false };
    private readonly Button apply = new() { Text = "Set Wallpaper", AutoSize = true, Enabled = false, DialogResult = DialogResult.OK };
    private readonly Label summary = new() { Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleLeft, AutoEllipsis = true };
    private readonly FlowLayoutPanel cards = new() { Dock = DockStyle.Fill, AutoScroll = true, AccessibleName = "Library" };
    private readonly RowStyle previewRow = new(SizeType.Absolute, 200);
    private readonly List<BrowserSurface> pages = [];
    private readonly string? active;
    private readonly WallpaperLayout layout;
    private Display[] screens;
    private MotionPreviewPlan plan;
    private Task<CoreWebView2Environment>? environment;
    private CancellationTokenSource? loading;
    private CancellationTokenSource? importing;
    private MotionClip? pending;
    private bool closed;
    internal MotionClip Selection { get; private set; }

    internal static RadioButton Choice(string text) => new()
    {
        Text = text, AutoSize = true, Appearance = Appearance.Button, TextAlign = ContentAlignment.MiddleCenter,
        Padding = new Padding(8, 3, 8, 3), Margin = Padding.Empty, AccessibleName = text
    };

    internal MotionGallery(string? activeId, string? lastId, Display[] selected, WallpaperLayout requested)
    {
        active = activeId;
        screens = selected;
        layout = requested;
        Selection = Preferences.Movies.Find(active ?? lastId) ?? MotionLibrary.Bundled[0];
        plan = Plan();
        Text = "Moving Wallpapers";
        AutoScaleMode = AutoScaleMode.Dpi;
        StartPosition = FormStartPosition.CenterParent;
        MinimizeBox = false;
        ShowInTaskbar = false;
        ClientSize = new Size(896, 636);
        MinimumSize = new Size(540, 492);
        var rows = new TableLayoutPanel { Dock = DockStyle.Fill, Padding = new Padding(20, 12, 20, 12), ColumnCount = 1 };
        rows.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        rows.RowStyles.Add(previewRow);
        rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        rows.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        rows.RowStyles.Add(new RowStyle(SizeType.AutoSize));

        title.Font = new Font(Font.FontFamily, 17, FontStyle.Bold);
        title.MinimumSize = new Size(0, title.Font.Height + 2);
        mine.Checked = true;
        var mode = new FlowLayoutPanel { AutoSize = true, WrapContents = false, Anchor = AnchorStyles.Right };
        mode.Controls.AddRange([one, mine]);
        var header = TwoColumns();
        header.Padding = new Padding(0, 0, 0, 10);
        header.Controls.Add(title, 0, 0);
        header.Controls.Add(metadata, 0, 1);
        header.Controls.Add(mode, 1, 0);
        header.SetRowSpan(mode, 2);
        rows.Controls.Add(header, 0, 0);
        rows.Controls.Add(preview, 0, 1);
        rows.Controls.Add(resolutions, 0, 2);
        var library = TwoColumns();
        library.Controls.Add(SettingsForm.Heading("Library"), 0, 0);
        var actions = new FlowLayoutPanel { AutoSize = true, MinimumSize = new Size(0, 30) };
        actions.Controls.AddRange([remove, stop]);
        library.Controls.Add(actions, 1, 0);
        rows.Controls.Add(library, 0, 3);
        rows.Controls.Add(cards, 0, 4);
        var footer = TwoColumns();
        footer.Padding = new Padding(0, 9, 0, 0);
        var buttons = new FlowLayoutPanel { AutoSize = true, WrapContents = false };
        var cancel = new Button { Text = "Cancel", AutoSize = true, DialogResult = DialogResult.Cancel };
        apply.Padding = new Padding(8, 3, 8, 3);
        cancel.Padding = apply.Padding;
        buttons.Controls.AddRange([cancel, apply]);
        footer.Controls.Add(summary, 0, 0);
        footer.Controls.Add(buttons, 1, 0);
        rows.Controls.Add(footer, 0, 5);
        Controls.Add(rows);
        AcceptButton = apply;
        CancelButton = cancel;
        one.CheckedChanged += (_, _) =>
        {
            if (screens.Length > 1 && layout != WallpaperLayout.Normal) ShowClip(Selection);
        };
        remove.Click += (_, _) => RemoveClip();
        stop.Click += (_, _) => CancelImport();
        preview.SizeChanged += (_, _) => PlacePages();
        resolutions.Paint += (_, args) => DrawResolutions(args.Graphics);
        cards.SizeChanged += (_, _) => SizeCards();
        ClientSizeChanged += (_, _) => SizePreview();
        Load += (_, _) =>
        {
            var area = Screen.FromControl(Owner ?? this).WorkingArea;
            Size = new Size(Math.Min(Width, area.Width), Math.Min(Height, area.Height));
            SizePreview();
        };
        Shown += async (_, _) =>
        {
            ShowClip(Selection);
            await LoadCardsAsync();
        };
    }

    internal static TableLayoutPanel TwoColumns()
    {
        var panel = new TableLayoutPanel { ColumnCount = 2, Dock = DockStyle.Fill, AutoSize = true, Margin = Padding.Empty };
        panel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        panel.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        return panel;
    }

    private MotionPreviewPlan Plan() =>
        MotionPreviewPlan.Create(screens, layout, Preferences.Movies.ImportedAspect(Selection.Id), one.Checked);

    internal void UpdateScreens(Display[] selected)
    {
        screens = selected;
        if (importing == null) ShowClip(Selection);
    }

    private void SizePreview()
    {
        if (closed) return;
        int height = plan.Bounds.Width == 0 ? 100 : (int)((double)(ClientSize.Width - LogicalToDeviceUnits(40))
            * plan.Bounds.Height / plan.Bounds.Width);
        previewRow.Height = Math.Max(LogicalToDeviceUnits(86), Math.Min(height, ClientSize.Height - LogicalToDeviceUnits(384)));
        PlacePages();
    }

    private void PlacePages()
    {
        resolutions.Invalidate();
        if (closed || preview.Width <= 0 || preview.Height <= 0 || plan.Canvases.Length != pages.Count) return;
        for (int i = 0; i < pages.Count; i++)
        {
            var bounds = plan.Fit(plan.Canvases[i].Bounds, preview.ClientSize);
            if (bounds.IsEmpty) continue;
            var page = pages[i];
            page.Bounds = bounds;
            using var mask = new Region();
            mask.MakeEmpty();
            IEnumerable<Rectangle> frames = plan.Canvases.Length == 1 ? plan.Screens.Select(d => d.Bounds) : [plan.Canvases[i].Bounds];
            foreach (var frame in frames)
            {
                var area = plan.Fit(frame, preview.ClientSize);
                area.Offset(-bounds.X, -bounds.Y);
                if (plan.Screens.Length > 1) area.Inflate(-LogicalToDeviceUnits(1), -LogicalToDeviceUnits(1));
                if (area.Width < 1 || area.Height < 1) continue;
                using var path = MotionArtwork.Rounded(area, LogicalToDeviceUnits(7));
                mask.Union(path);
            }
            page.Region = mask.Clone();
        }
    }

    private void DrawResolutions(Graphics g)
    {
        const TextFormatFlags flags = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis;
        var labels = plan.Screens.Select(d => $"{d.Bounds.Width} × {d.Bounds.Height}").ToArray();
        var areas = plan.Screens.Select(d => plan.Fit(d.Bounds, preview.ClientSize)).ToArray();
        if (areas.Any(r => r.Width < LogicalToDeviceUnits(100) || areas.Count(a => a.Left < r.Right && a.Right > r.Left) > 1))
        {
            TextRenderer.DrawText(g, string.Join("   ·   ", labels), Font, resolutions.ClientRectangle, SystemColors.GrayText, flags);
            return;
        }
        for (int i = 0; i < areas.Length; i++)
            TextRenderer.DrawText(g, labels[i], Font, new Rectangle(areas[i].Left, 0, areas[i].Width, resolutions.Height),
                SystemColors.GrayText, flags);
    }

    private async Task LoadCardsAsync()
    {
        MotionClip[] imports = [];
        try
        {
            imports = await Task.Run(() =>
            {
                Preferences.Movies.CleanInterruptedImports();
                return Preferences.Movies.Imports();
            });
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            if (!closed) metadata.Text = "Couldn’t read imported videos.";
        }
        if (closed) return;
        cards.SuspendLayout();
        foreach (var control in cards.Controls.Cast<Control>().ToArray()) control.Dispose();
        foreach (var clip in MotionLibrary.Bundled.Concat(imports).Append(null))
        {
            var card = new MotionCard(clip, active);
            card.Mark(clip == Selection);
            card.Click += (_, _) =>
            {
                if (clip == null) ImportMovie();
                else if (clip != Selection || loading == null) ShowClip(clip);
            };
            card.KeyDown += (_, args) =>
            {
                if (args.KeyCode is not (Keys.Left or Keys.Right)) return;
                int index = cards.Controls.IndexOf(card) + (args.KeyCode == Keys.Right ? 1 : -1);
                if (index < 0 || index >= cards.Controls.Count) return;
                args.SuppressKeyPress = true;
                var next = (MotionCard)cards.Controls[index];
                next.Focus();
                if (next.Clip != null) next.PerformClick();
            };
            cards.Controls.Add(card);
        }
        SizeCards();
        cards.ResumeLayout();
        var selected = cards.Controls.OfType<MotionCard>().FirstOrDefault(card => card.Selected);
        if (selected != null) cards.ScrollControlIntoView(selected);
        foreach (var card in cards.Controls.OfType<MotionCard>().ToArray())
        {
            if (card.Clip == null || closed || card.IsDisposed) continue;
            var image = await Task.Run(() => MotionArtwork.LoadAsync(card.Clip));
            if (closed || card.IsDisposed) image?.Dispose();
            else card.Image = image;
        }
    }

    private void SizeCards()
    {
        int width = cards.Width - SystemInformation.VerticalScrollBarWidth;
        int columns = Math.Clamp(width / LogicalToDeviceUnits(204), 1, 4);
        int gap = LogicalToDeviceUnits(4);
        cards.SuspendLayout();
        foreach (Control card in cards.Controls)
        {
            card.Margin = new Padding(gap);
            card.Size = new Size(Math.Max(1, width / columns - gap * 2), LogicalToDeviceUnits(136));
        }
        cards.ResumeLayout();
    }

    private async void ImportMovie()
    {
        using var picker = new OpenFileDialog { Title = "Import MP4", Filter = "MP4 videos|*.mp4" };
        if (picker.ShowDialog(this) != DialogResult.OK) return;
        string path = picker.FileName;
        var cancellation = new CancellationTokenSource();
        var token = cancellation.Token;
        importing = cancellation;
        cards.Enabled = apply.Enabled = one.Enabled = mine.Enabled = remove.Visible = false;
        stop.Visible = true;
        metadata.Text = "Copying video…";
        try
        {
            var copy = await Task.Run(() => Preferences.Movies.Stage(path, token));
            if (token.IsCancellationRequested) { _ = DiscardAsync(copy); return; }
            pending = copy;
            ShowClip(copy);
        }
        catch (OperationCanceledException) { }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            if (!token.IsCancellationRequested) CancelImport("Couldn’t import this video. Choose a readable H.264 MP4.");
        }
    }

    private static async Task DiscardAsync(MotionClip clip)
    {
        for (int attempt = 0; attempt < 5; attempt++)
        {
            try { await Task.Run(() => Preferences.Movies.Discard(clip)).ConfigureAwait(false); return; }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                await Task.Delay(100 * (attempt + 1)).ConfigureAwait(false);
            }
        }
    }

    private void FinishImport()
    {
        importing?.Cancel();
        importing?.Dispose();
        importing = null;
        pending = null;
        cards.Enabled = one.Enabled = mine.Enabled = true;
        stop.Visible = false;
    }

    private void CancelImport(string? message = null)
    {
        if (pending != null)
        {
            ClearPreview();
            _ = DiscardAsync(pending);
        }
        FinishImport();
        ShowClip(Selection);
        if (message != null) MessageBox.Show(this, message, Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
    }

    private void RemoveClip()
    {
        if (Selection.Id == active || !Selection.Imported) return;
        if (MessageBox.Show(this, "Remove this video from Webby? Your original file will stay where it is.",
            Text, MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return;
        var clip = Selection;
        ClearPreview();
        ShowClip(Preferences.Movies.Find(active) ?? MotionLibrary.Bundled[0]);
        try { Preferences.Movies.Remove(clip); }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            MessageBox.Show(this, "The copy is in use. Close the preview and try again.", Text);
        }
        _ = LoadCardsAsync();
    }

    private async void ShowClip(MotionClip clip, bool fullSize = false)
    {
        if (closed || importing != null && pending != clip) return;
        loading?.Cancel();
        loading?.Dispose();
        loading = new CancellationTokenSource();
        var token = loading.Token;
        if (pending == null) Selection = clip;
        plan = pending == null ? Plan() : MotionPreviewPlan.Create(screens, layout, null, true);
        apply.Enabled = false;
        title.Text = clip.Title;
        metadata.Text = pending == null ? "Loading…" : "Checking video…";
        summary.Text = plan.Summary;
        remove.Visible = pending == null && clip.Imported;
        remove.Enabled = active != clip.Id;
        foreach (var card in cards.Controls.OfType<MotionCard>()) card.Mark(card.Clip == clip);
        SizePreview();
        if (plan.Canvases.Length == 0)
        {
            ClearPreview();
            if (pending != null) CancelImport("Connect a display to preview this video.");
            return;
        }

        bool failed = false;
        void Failure(string message, bool invalidSource)
        {
            if (token.IsCancellationRequested || closed || failed) return;
            failed = true;
            apply.Enabled = false;
            // Never close a controller inside its own WebView2 callback.
            BeginInvoke(() =>
            {
                if (token.IsCancellationRequested || closed) return;
                if (pending != null) CancelImport(message);
                else if (!clip.Imported && !fullSize && invalidSource)
                    ShowClip(clip, fullSize: true);
                else { ClearPreview(); metadata.Text = message; }
            });
        }

        var ready = new HashSet<int>();
        void Playing(int index, Size size)
        {
            if (closed || failed || token.IsCancellationRequested || !ready.Add(index) || ready.Count != plan.Canvases.Length) return;
            if (pending != null)
            {
                BeginInvoke(() =>
                {
                    if (closed || failed || token.IsCancellationRequested || pending != clip) return;
                    try { Preferences.Movies.Commit(clip, size); }
                    catch (Exception error) when (error is IOException or UnauthorizedAccessException)
                    {
                        CancelImport("Couldn’t save this video.");
                        return;
                    }
                    FinishImport();
                    ShowClip(clip);
                    _ = LoadCardsAsync();
                });
                return;
            }
            metadata.Text = clip.Imported ? "Silent loop  ·  Imported MP4" : "Silent loop  ·  20 seconds";
            apply.Enabled = importing == null;
        }

        try
        {
            var sourceSizes = plan.Canvases.Select(s => clip.Imported ? Size.Empty : MotionPreviewPlan.PreviewSource(s.Bounds.Size)).ToArray();
            var staged = pending;
            var movies = await Task.Run(() =>
            {
                var prepared = new Dictionary<Size, MoviePage>();
                foreach (var size in sourceSizes.Distinct())
                {
                    token.ThrowIfCancellationRequested();
                    prepared[size] = staged != null ? Preferences.Movies.PreparePending(staged)
                        : Preferences.Movies.Prepare(clip.Id, fullSize ? new Size(size.Width * 2, size.Height * 2) : size, token);
                }
                return sourceSizes.Select(size => prepared[size]).ToArray();
            }, token);
            if (token.IsCancellationRequested) return;
            if (environment == null || environment.IsFaulted)
                environment = BrowserSurface.CreateEnvironmentAsync(Preferences.MovieProfile);
            while (pages.Count > movies.Length)
            {
                pages[^1].Dispose();
                pages.RemoveAt(pages.Count - 1);
            }
            while (pages.Count < movies.Length)
            {
                var page = new BrowserSurface(preview: preview.Handle);
                pages.Add(page);
                page.Place(new Surface(plan.Fit(plan.Canvases[pages.Count - 1].Bounds, preview.ClientSize), []));
            }
            PlacePages();
            for (int i = 0; i < movies.Length; i++)
            {
                int index = i;
                var movie = movies[i].ForPreview();
                pages[i].Preview(movie, environment, size => Playing(index, size), Failure);
            }
        }
        catch (OperationCanceledException) { }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or Win32Exception
            or InvalidOperationException or COMException)
        {
            Failure("Video unavailable. Choose another wallpaper.", error is IOException);
        }
    }

    private void ClearPreview()
    {
        loading?.Cancel();
        loading?.Dispose();
        loading = null;
        foreach (var page in pages) page.Dispose();
        pages.Clear();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing && !closed)
        {
            closed = true;
            ClearPreview();
            importing?.Cancel();
            importing?.Dispose();
            if (pending != null) _ = DiscardAsync(pending);
        }
        base.Dispose(disposing);
    }
}

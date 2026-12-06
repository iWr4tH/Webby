namespace Webby;

sealed class DisplayIdentifier : Form
{
    private static readonly List<DisplayIdentifier> visible = [];
    private static System.Windows.Forms.Timer? dismissTimer;
    private readonly string number;

    private DisplayIdentifier(int number, Rectangle display)
    {
        this.number = number.ToString(System.Globalization.CultureInfo.InvariantCulture);
        AutoScaleMode = AutoScaleMode.None;
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.Manual;
        ShowInTaskbar = false;
        TopMost = true;
        BackColor = Color.FromArgb(26, 26, 26);
        ForeColor = Color.White;
        Opacity = 0.96;
        int width = Math.Clamp(display.Width / 10, 1, Math.Min(280, display.Width));
        int height = Math.Clamp(display.Height / 8, 1, Math.Min(200, display.Height));
        Bounds = new Rectangle(display.Left + (display.Width - width) / 2,
            display.Top + (display.Height - height) / 2, width, height);
    }

    protected override bool ShowWithoutActivation => true;

    protected override CreateParams CreateParams
    {
        get
        {
            var parameters = base.CreateParams;
            parameters.ExStyle |= Native.NoActivate | Native.ToolWindow | Native.Transparent;
            return parameters;
        }
    }

    protected override void OnPaint(PaintEventArgs args)
    {
        base.OnPaint(args);
        using var font = new Font(Font.FontFamily, Math.Max(1, ClientSize.Height * 0.58f), FontStyle.Bold, GraphicsUnit.Pixel);
        TextRenderer.DrawText(args.Graphics, number, font, ClientRectangle, ForeColor,
            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix);
    }

    internal static void ShowFor(Display[] displays)
    {
        ClearVisible();
        for (int index = 0; index < displays.Length; index++)
        {
            Rectangle bounds = displays[index].Bounds;
            if (bounds.Width <= 0 || bounds.Height <= 0) continue;
            var overlay = new DisplayIdentifier(index + 1, bounds);
            visible.Add(overlay);
            overlay.Show();
        }

        if (visible.Count == 0) return;
        dismissTimer = new System.Windows.Forms.Timer { Interval = 3000 };
        dismissTimer.Tick += (_, _) => ClearVisible();
        dismissTimer.Start();
    }

    private static void ClearVisible()
    {
        dismissTimer?.Dispose();
        dismissTimer = null;
        foreach (DisplayIdentifier overlay in visible) overlay.Dispose();
        visible.Clear();
    }
}

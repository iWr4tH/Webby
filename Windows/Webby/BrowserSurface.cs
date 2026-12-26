using Microsoft.Web.WebView2.Core;
using System.ComponentModel;

namespace Webby;

sealed class BrowserSurface : Form
{
    private readonly nint parent;
    private readonly DesktopTarget? desktop;
    private readonly bool saver;
    private CoreWebView2Controller? controller;
    private Action? updateAddress;
    private readonly PageRecovery recovery = new();
    private readonly System.Windows.Forms.Timer retry = new();
    private Uri? requestedAddress;
    private ulong navigation;
    internal string Health { get; private set; } = "Loading…";
    internal bool CanReload => requestedAddress is not null && !IsDisposed;

    internal void ReloadPage()
    {
        recovery.Reset();
        Navigate();
    }

    private void Navigate()
    {
        if (IsDisposed || controller is null || requestedAddress is null) return;
        retry.Stop();
        try
        {
            Health = "Loading…";
            controller.IsVisible = true;
            controller.CoreWebView2.Navigate(requestedAddress.AbsoluteUri);
        }
        catch (Exception error) when (error is InvalidOperationException or System.Runtime.InteropServices.COMException)
        {
            Health = "Failed";
        }
    }

    private string message = "Loading website…";

    internal BrowserSurface(DesktopTarget? desktop = null, nint preview = 0, bool saver = false)
    {
        retry.Tick += (_, _) => Navigate();
        this.desktop = desktop;
        parent = desktop?.Parent ?? preview;
        this.saver = saver;
        Text = "Webby";
        BackColor = Color.Black;
        ForeColor = Color.White;
        FormBorderStyle = FormBorderStyle.None;
        AutoScaleMode = AutoScaleMode.None;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;
        if (parent != 0) TopLevel = false;
        else TopMost = saver;
        if (saver && parent == 0) Font = new Font(Font.FontFamily, 18f);
    }

    protected override bool ShowWithoutActivation => parent != 0;

    protected override CreateParams CreateParams
    {
        get
        {
            var parameters = base.CreateParams;
            if (parent == 0) return parameters;

            parameters.Parent = parent;
            parameters.Style = (parameters.Style & ~Native.Popup) | Native.Child;
            parameters.ExStyle |= Native.NoActivate | Native.ToolWindow;
            if (desktop is not null)
            {
                parameters.Style |= Native.Disabled;
                parameters.ExStyle |= Native.Transparent;
                if (desktop.IsRaised) parameters.ExStyle |= Native.Layered;
            }
            return parameters;
        }
    }

    internal void Place(Surface surface)
    {
        if (surface.Clip.Length > 1)
        {
            using Region clipped = new();
            clipped.MakeEmpty();
            foreach (var rectangle in surface.Clip) clipped.Union(rectangle);
            Region = clipped.Clone();
        }

        if (parent == 0)
        {
            Bounds = surface.Bounds;
            Show();
            return;
        }

        var point = new Native.Point { X = surface.Bounds.Left, Y = surface.Bounds.Top };
        if (desktop is not null)
        {
            Native.MapWindowPoints(0, parent, ref point, 1);
            if (desktop.IsRaised && !Native.SetLayeredWindowAttributes(Handle, 0, 255, 2))
                throw new Win32Exception();
        }

        Show();
        if (Native.GetParent(Handle) != parent || !Native.SetWindowPos(Handle, desktop?.Icons ?? 0,
            point.X, point.Y, surface.Bounds.Width, surface.Bounds.Height,
            Native.NoActivatePosition | Native.ShowWindowPosition))
            throw new Win32Exception();
    }

    internal static async Task<CoreWebView2Environment> CreateEnvironmentAsync(string profile) =>
        await CoreWebView2Environment.CreateAsync(userDataFolder: profile);

    internal async Task BrowseAsync(Func<Size, Uri?> addressForViewport, WallpaperLayout layout,
        Task<CoreWebView2Environment>? environment, Action<string>? onStartupFailure = null,
        MoviePage? movie = null, Action<bool>? movieReady = null, Action? invalidMovie = null)
    {
        void Failure(string status)
        {
            if (IsDisposed) return;
            ShowStatus(status);
            movieReady?.Invoke(false);
            onStartupFailure?.Invoke(status);
        }


        if (movie is not null) message = "Loading video…";
        if (environment is null || addressForViewport(ClientSize) is null)
        {
            ShowStatus(saver ? "Choose a website in Webby’s screen saver settings." : "Choose a website in Webby.");
            return;
        }

        try
        {
            var browser = await environment;
            if (IsDisposed) return;
            var options = browser.CreateCoreWebView2ControllerOptions();
            options.IsInPrivateModeEnabled = saver;
            var created = await browser.CreateCoreWebView2ControllerAsync(Handle, options);
            if (IsDisposed)
            {
                created.Close();
                return;
            }

            controller = created;
            controller.BoundsMode = CoreWebView2BoundsMode.UseRawPixels;
            controller.ShouldDetectMonitorScaleChanges = BrowserViewport.UsesDisplayScale(layout);
            if (!controller.ShouldDetectMonitorScaleChanges) controller.RasterizationScale = 1;
            controller.Bounds = ClientRectangle;
            controller.IsVisible = true;

            var view = controller.CoreWebView2;
            view.IsMuted = true;
            if (movie is not null)
            {
                view.SetVirtualHostNameToFolderMapping(movie.Address.Host, movie.Folder, CoreWebView2HostResourceAccessKind.Deny);
                view.DocumentTitleChanged += (_, _) =>
                {
                    if (IsDisposed) return;
                    if (view.DocumentTitle.StartsWith("Playing ", StringComparison.Ordinal))
                    {
                        var size = view.DocumentTitle[8..].Split('x');
                        if (movie.ImportId != null && movieReady != null && size.Length == 2 &&
                            int.TryParse(size[0], out int width) && int.TryParse(size[1], out int height))
                            Preferences.Movies.RecordAspect(movie.ImportId, width, height);
                        Health = view.DocumentTitle;
                        movieReady?.Invoke(true);
                    }
                    else if (view.DocumentTitle == "Unavailable")
                    {
                        const string message = "Can’t play this video. Try an H.264 MP4.";
                        Failure(message);
                        invalidMovie?.Invoke();
                    }
                };
            }
            view.Settings.AreHostObjectsAllowed = false;
            view.Settings.IsWebMessageEnabled = false;
            view.Settings.IsStatusBarEnabled = false;
            view.Settings.AreDefaultContextMenusEnabled = false;
            view.Settings.AreDevToolsEnabled = false;
            view.Settings.IsZoomControlEnabled = false;
            view.Settings.AreBrowserAcceleratorKeysEnabled = false;
            view.Settings.IsGeneralAutofillEnabled = false;
            view.Settings.IsPasswordAutosaveEnabled = false;
            view.NewWindowRequested += (_, args) => args.Handled = true;
            view.PermissionRequested += (_, args) => args.State = CoreWebView2PermissionState.Deny;
            view.DownloadStarting += (_, args) => { args.Cancel = true; args.Handled = true; };
            view.NavigationStarting += (_, args) =>
            {
                args.Cancel = movie is null ? Website.TryAddress(args.Uri) is null
                    : !string.Equals(args.Uri, movie.Address.AbsoluteUri, StringComparison.Ordinal);
                if (IsDisposed || args.Cancel) return;
                navigation = args.NavigationId;
                retry.Stop();
                Health = "Loading…";
            };
            view.LaunchingExternalUriScheme += (_, args) => args.Cancel = true;
            view.ProcessFailed += (_, _) => Failure("The browser stopped. Reload Webby to try again.");
            view.NavigationCompleted += async (_, args) =>
            {
                if (IsDisposed || args.NavigationId != navigation ||
                    args.WebErrorStatus == CoreWebView2WebErrorStatus.OperationCanceled) return;
                if (!args.IsSuccess || args.HttpStatusCode >= 400)
                {
                    if (movie is not null)
                    {
                        Failure("Video unavailable. Choose another wallpaper.");
                        return;
                    }
                    bool disconnected = args.WebErrorStatus is CoreWebView2WebErrorStatus.ServerUnreachable
                        or CoreWebView2WebErrorStatus.Timeout or CoreWebView2WebErrorStatus.ConnectionAborted
                        or CoreWebView2WebErrorStatus.ConnectionReset or CoreWebView2WebErrorStatus.Disconnected
                        or CoreWebView2WebErrorStatus.CannotConnect or CoreWebView2WebErrorStatus.HostNameNotResolved;
                    int seconds = recovery.NextDelay(args.HttpStatusCode, disconnected);
                    ShowStatus("Webby couldn’t load this website.");
                    if (seconds > 0)
                    {
                        Health = $"Retrying in {seconds}s";
                        retry.Interval = seconds * 1000;
                        retry.Start();
                    }
                    return;
                }

                if (movie is not null)
                {
                    controller.IsVisible = Health != "Failed";
                    return;
                }
                recovery.Reset();
                Health = "Loaded";
                controller.IsVisible = true;
                if (layout is WallpaperLayout.Fill or WallpaperLayout.Tile)
                {
                    try { await view.ExecuteScriptAsync(layout == WallpaperLayout.Fill ? FillImage : TileImage); }
                    catch (Exception error) when (error is InvalidOperationException or System.Runtime.InteropServices.COMException) { }
                }
            };
            updateAddress = () =>
            {
                if (IsDisposed) return;
                Size viewport = BrowserViewport.CssSize(ClientSize, created.RasterizationScale, layout);
                if (viewport.Width <= 0 || viewport.Height <= 0) return;
                Uri? address = addressForViewport(viewport);
                if (address is null || string.Equals(address.AbsoluteUri, requestedAddress?.AbsoluteUri,
                    StringComparison.Ordinal)) return;
                requestedAddress = address;
                ReloadPage();
            };
            created.RasterizationScaleChanged += (_, _) => updateAddress?.Invoke();
            updateAddress();
        }
        catch (Exception error) when (error is InvalidOperationException or System.Runtime.InteropServices.COMException
            or WebView2RuntimeNotFoundException or IOException or UnauthorizedAccessException)
        {
            if (IsDisposed) return;
            string status = error is WebView2RuntimeNotFoundException
                ? "Install the Microsoft Edge WebView2 Runtime from the Webby tray menu to show websites."
                : "Webby couldn’t start the browser.";
            Failure(status);
        }
    }

    private void ShowStatus(string status)
    {
        if (IsDisposed) return;
        retry.Stop();
        Health = "Failed";
        message = status;
        if (controller is not null) controller.IsVisible = false;
        Invalidate();
    }

    protected override void OnPaint(PaintEventArgs args)
    {
        base.OnPaint(args);
        TextRenderer.DrawText(args.Graphics, message, Font, ClientRectangle, ForeColor,
            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.WordBreak);
    }

    protected override void OnSizeChanged(EventArgs args)
    {
        base.OnSizeChanged(args);
        if (controller is not null) controller.Bounds = ClientRectangle;
        updateAddress?.Invoke();
    }

    protected override void OnLocationChanged(EventArgs args)
    {
        base.OnLocationChanged(args);
        controller?.NotifyParentWindowPositionChanged();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            retry.Dispose();
            updateAddress = null;
            controller?.Close();
            controller = null;
        }
        base.Dispose(disposing);
    }

    private const string ImageSetup = """
        (() => {
            if (!document.contentType.startsWith('image/')) return;
            const image = document.querySelector('body > img');
            if (!image) return;
            document.body.style.cssText = 'margin:0;width:100vw;height:100vh;overflow:hidden';
        """;
    private const string FillImage = ImageSetup + """

            image.style.cssText = 'display:block;width:100vw;height:100vh;object-fit:cover;margin:0';
        })();
        """;
    private const string TileImage = ImageSetup + """

            document.body.style.backgroundImage = 'url(' + JSON.stringify(image.currentSrc || image.src) + ')';
            document.body.style.backgroundRepeat = 'repeat';
            image.style.display = 'none';
        })();
        """;
}

namespace Webby;

static class Program
{
    [STAThread]
    private static void Main(string[] args)
    {
        bool saverFile = string.Equals(Path.GetExtension(Environment.ProcessPath), ".scr", StringComparison.OrdinalIgnoreCase);
        Launch command = Launch.Parse(args, saverFile);
        ApplicationConfiguration.Initialize();
        switch (command.Mode)
        {
            case RunMode.Settings:
            case RunMode.Background:
                using (var instance = new Mutex(true, @"Local\Webby.Wallpaper", out bool created))
                {
                    if (!created)
                    {
                        if (command.Mode == RunMode.Settings)
                            MessageBox.Show("Webby is already running. Open its settings from the system tray.", "Webby");
                        return;
                    }

                    using var wallpaper = new WallpaperContext(showSettings: command.Mode == RunMode.Settings);
                    Application.Run(wallpaper);
                }
                break;
            case RunMode.ConfigureSaver:
                using (var settings = new SaverSettingsForm())
                {
                    if (Native.IsWindow(command.Parent)) settings.ShowDialog(new Owner(command.Parent));
                    else settings.ShowDialog();
                }
                break;
            case RunMode.RunSaver:
            case RunMode.PreviewSaver:
                if (command.Mode == RunMode.PreviewSaver && !Native.IsWindow(command.Parent)) return;
                using (var saver = new SaverContext(command.Parent))
                    if (saver.HasPages) Application.Run(saver);
                break;
        }
    }

    private record Owner(nint Handle) : IWin32Window;
}

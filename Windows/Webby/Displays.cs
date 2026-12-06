using System.Runtime.InteropServices;

namespace Webby;

static class Displays
{
    internal static Display[] Connected() => Screen.AllScreens
        .OrderByDescending(screen => screen.Primary)
        .ThenBy(screen => screen.DeviceName, StringComparer.Ordinal)
        .Select(screen => new Display(MonitorId(screen), screen.Bounds))
        .DistinctBy(display => display.Id, StringComparer.OrdinalIgnoreCase)
        .ToArray();

    private static string MonitorId(Screen screen)
    {
        var device = new Native.DisplayDevice { Size = Marshal.SizeOf<Native.DisplayDevice>() };
        const uint deviceInterfaceName = 1;
        for (uint index = 0; Native.EnumDisplayDevices(screen.DeviceName, index, ref device, deviceInterfaceName); index++)
        {
            const uint active = 1;
            if ((device.Flags & active) != 0 && !string.IsNullOrWhiteSpace(device.DeviceId))
                return device.DeviceId;
        }
        return screen.DeviceName;
    }
}

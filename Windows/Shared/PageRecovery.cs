namespace Webby;

sealed class PageRecovery
{
    private int delay;
    internal void Reset() => delay = 0;

    internal int NextDelay(int status, bool connectionFailure)
    {
        if (status is not (502 or 503 or 504) && (status != 0 || !connectionFailure)) return 0;
        delay = delay switch { 0 => 10, 10 => 30, _ => 60 };
        return delay;
    }
}

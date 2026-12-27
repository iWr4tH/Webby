using System.Drawing;

namespace Webby;

static class MotionCoverageTests
{
    private static void Expect(bool condition, string message)
    {
        if (!condition) throw new InvalidOperationException(message);
    }

    internal static async Task RunAsync()
    {
        Geometry();
        var commands = new List<bool>();
        var completion = new TaskCompletionSource<bool>();
        var player = new MovieVisibility(pause =>
        {
            commands.Add(pause);
            return commands.Count == 1 ? completion.Task : Task.FromResult(true);
        });
        await player.SetCovered(true);
        Expect(commands.Count == 0, "Do not interrupt startup before playback is confirmed.");
        var pending = player.Playing();
        await player.SetCovered(false);
        Expect(commands.SequenceEqual([true]), "Only one script is in flight.");
        completion.SetResult(true);
        await pending;
        await player.SetCovered(false);
        Expect(commands.SequenceEqual([true, false]), "A reveal overtaking a pause resumes exactly once.");
        await player.SetCovered(true);
        await player.SetCovered(true);
        player.Reset();
        await player.SetCovered(true);
        Expect(commands.Count == 3, "Repeated coverage and loading are quiet.");
        await player.Playing();
        await player.Playing();
        Expect(commands.SequenceEqual([true, false, true, true, true]), "Reload and fallback reapply coverage.");
        player.Reset();
        await player.SetCovered(false);
        await player.Playing();
        Expect(commands.Count == 5, "A fresh visible page needs no command.");

        commands.Clear();
        completion = new TaskCompletionSource<bool>();
        pending = player.SetCovered(true);
        player.Reset();
        await player.Playing();
        completion.SetResult(true);
        await pending;
        Expect(commands.SequenceEqual([true, true]), "A previous document cannot acknowledge a new pause.");

        commands.Clear();
        var retry = new MovieVisibility(pause =>
        {
            commands.Add(pause);
            return Task.FromResult(commands.Count != 2);
        });
        await retry.Playing();
        await retry.SetCovered(true);
        await retry.SetCovered(false);
        Expect(commands.Count == 2, "A failed command must not spin.");
        await retry.SetCovered(false);
        Expect(commands.SequenceEqual([true, false, false]), "A health check retries an unconfirmed resume.");
        Console.WriteLine("Desktop movie coverage and playback transitions passed.");
    }

    private static void Geometry()
    {
        Display[] screens = [
            new("left", new(-1920, 360, 1920, 1080)),
            new("middle", new(0, 0, 2560, 1440)),
            new("right", new(2560, 360, 1920, 1080))
        ];
        var span = WallpaperPlan.Create(screens, WallpaperLayout.Span).Single();
        var repeat = WallpaperPlan.Create(screens, WallpaperLayout.Repeat);
        var windows = screens.Select(screen => screen.Bounds).ToArray();
        Expect(MotionCoverage.IsCovered(span, windows), "Empty space above shorter displays does not count.");
        Expect(MotionCoverage.IsCovered(span, [span.Bounds]), "A single window can cover the whole span.");
        Expect(!MotionCoverage.IsCovered(span, [windows[0], windows[2]]), "Visible center keeps the entire movie playing.");
        var gap = WallpaperPlan.Create([screens[0], screens[2]], WallpaperLayout.Span).Single();
        Expect(MotionCoverage.IsCovered(gap, [windows[0], windows[2]]), "An unselected middle display does not count.");
        Expect(MotionCoverage.IsCovered(repeat[0], [windows[0]]) && !MotionCoverage.IsCovered(repeat[1], [windows[0]]),
            "Each repeat surface is independent.");
        windows[1].Width--;
        Expect(!MotionCoverage.IsCovered(span, windows), "Even one uncovered column keeps playback on.");
        var small = new Surface(new Rectangle(-5, -5, 10, 10), []);
        Rectangle left = new(-10, -10, 11, 20);
        Expect(MotionCoverage.IsCovered(small, [left, new(0, -5, 5, 10)]), "Overlapping windows can jointly cover a screen.");
        Expect(!MotionCoverage.IsCovered(small, [left, left, new(2, -5, 4, 10)]), "Duplicates cannot compensate for a gap.");
        Expect(!MotionCoverage.IsCovered(small, []) &&
            !MotionCoverage.IsCovered(small, Enumerable.Repeat(left, MotionCoverage.MaxWindows + 1).ToArray()) &&
            !MotionCoverage.IsCovered(small with { Clip = [new(-1, 0, 5, 5)] }, [small.Bounds]), "Fail open for invalid inputs.");

        // Compare rectangle subtraction with an independent, pixel-by-pixel oracle.
        var random = new Random(73);
        for (int run = 0; run < 500; run++)
        {
            var covers = Enumerable.Range(0, random.Next(1, 13)).Select(_ =>
                new Rectangle(random.Next(-12, 6), random.Next(-12, 6), random.Next(1, 16), random.Next(1, 16))).ToArray();
            bool expected = true;
            for (int y = -5; y < 5; y++)
                for (int x = -5; x < 5; x++)
                    if (!covers.Any(r => r.Contains(x, y))) expected = false;
            Expect(MotionCoverage.IsCovered(small, covers) == expected, $"Coverage disagreed with pixels on run {run}.");
        }
    }
}

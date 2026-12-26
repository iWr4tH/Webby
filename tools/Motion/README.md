# Rendering Webby’s built-in motion collection

Northern Fjord uses a terrain height field, layered aurora, starlight and rippled reflections. Orbital Dawn uses a ringed planet, moving light, evolving clouds and dust. The Metal kernels take a loop phase in the range [0, 1). The encoder skips the duplicate endpoint. Only the rendered files ship in the app.

| Suffix | Dimensions | Use |
| --- | --- | --- |
| None | 1920 × 1080 | Standard display and gallery |
| QHD | 2560 × 1440 | Standard displays above HD through QHD |
| UHD | 3840 × 2160 | Larger standard displays |
| Compact | 3840 × 900 | Small panoramas, three-display preview and wide fallback |
| Panorama | 6400 × 1500 | Panoramas above Compact through 6400 × 1500 |
| Wide | 7680 × 1800 | Large panoramas |

For each family the player uses the smallest movie covering both pixel dimensions. Panorama and QHD encode one reference frame without B-frames to limit the decoded picture buffer. If playback fails, use Compact or HD respectively. Keep those fallback files independent of the intermediate tier.

The wide camera reveals additional scenery on both sides. Keep the main subject within the center 6000 × 1440 area to protect both the 6000 × 1800 and triple-QHD crops. Check the full 20 seconds. Use square pixels and a centered aspect-fill crop. Keep motion visible across all three monitors. No dividers belong in the videos.

Run `zsh tools/Motion/render.zsh` from the repository root on Mac with Swift, Metal and FFmpeg with libx264. The script prints a temporary output directory and checks the silent H.264 streams. Review the loops before copying the MP4 and JPEG files into Motion.

Each size gets a direct render. Orbital Dawn adds fine ridges that follow the moving dust and relief on the moons. Northern Fjord samples the rock surface more precisely and adds narrower aurora rays. A mild luma sharpening pass precedes encoding. All of this runs offline. The app still decodes a single selected format at 24 fps per panorama.

For a repeatable comparison on a bottom-aligned 1920 + 2560 + 1920 setup with a 1440-pixel center display, sample frame 120 at five seconds. Compare Wide scaled uniformly to 6400 × 1500 with Panorama at native size. For each one, trim 30 pixels at the top and bottom, then take the lower 1080 rows at x = 0 and 4480. Compare the before and after crops at 100%. Check stars, moon edges, the dark dust lanes, mountain faces and moving reflections. Check the transition from frame 479 to frame 0 and test hardware decoding separately from rendering.

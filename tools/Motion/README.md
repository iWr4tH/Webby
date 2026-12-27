# Rendering Webby’s built-in motion collection

Webby plays local movies. All drawing, shading and encoding happen offline on the build Mac. Both editions ship the same media and [illustration catalog](../../Motion/Illustrations.json). The drawing tools stay out of the apps.

## Deliverables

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

## Illustrated scenes

| ID | Gallery title | Motion |
| --- | --- | --- |
| Meadow | Summer Rise | Clouds cross rolling downs as grass bends and swifts bank |
| Turtle | Astral Tide | A sea turtle paddles through stardust with a spiral turning inside its shell |
| Neon | Lumen District | Trains and airborne traffic pass the neon towers |
| Meridian | Brass Meridian | Jewel bearings, interlocking gears and clock hands turn |
| Cirrus | Sky Cathedral | Hot-air balloons climb through sunlit cloud towers |
| Grove | Viridian Falls | Water streams through vines into pools with ripples and butterflies |
| Rain | Rain on Glass | Droplets trail down the glass over defocused streetlights |
| Swell | Glass Swell | Falling spray, foam and reflections cross a curling wave |
| Selene | Mare Alba | A satellite crosses a cratered moon over mountain lights |
| Vault | Deepworks | Ore skips lift above bridges and sparks in a mined hall |
| Coupe | Second Shift | A pulsing time field surrounds a silver gull-wing sports coupe |
| Pulse | Signal Garden | A synthesized pattern animates light bars, peaks and reflections without sound |
| Mica | Mica | A stone visitor waves and blinks among levitating crystals |
| Koi | Brocade Pond | Fins, tails and wakes move between lily pads |
| Ochre | Saffron Gate | Pennants ripple above dunes, drifting sand and a flock of birds |
| Drift | Lantern Drift | Translucent jellyfish contract as their tentacles trail |
| Tram | Last Tram | Gondolas traverse a snowy mountain pass |
| Beacon | Beacon Point | A lighthouse sweeps the headland above gliding gulls |
| Poppy | Ember Bloom | Moths and pollen move between backlit petals |
| Flotilla | Paper Fleet | Folded birds beat their wings above rocking paper boats |

### Preview and encode

Use macOS with Apple Clang, Core Graphics, Python 3 and FFmpeg with libx264, ffprobe and the trace_headers filter. No downloads or additional Python packages are needed by the tools. The commands below run in **Mac zsh from the repository root**.

~~~sh
work=$(mktemp -d /private/tmp/webby-motion.XXXXXX)
echo "$work"
python3 Tests/IllustrationTests.py
python3 tools/Motion/collection.py preview "$work/proofs"
python3 tools/Motion/collection.py sample "$work/sample" --scene Meadow
~~~

`preview` draws the opening frame at UHD, Wide and Panorama. The Triple strip shows the centered 7680 × 1440 crop at quarter scale. Mixed shows the 6400 × 1440 crop at quarter scale with the space above the two bottom-aligned HD screens masked out. The `posters` subfolder holds gallery proofs from HD and Compact. The masks appear only in review strips. `sample` encodes 72 Wide frames and estimates 20 seconds from the opening second and the following two seconds. Actual sizes depend on movement throughout the loop.

For the full batch use **Mac zsh from the repository root**. Keep the printed staging path to resume a run.

~~~sh
out=$(mktemp -d /private/tmp/webby-encoded.XXXXXX)
echo "$out"
python3 tools/Motion/collection.py encode "$out"
python3 tools/Motion/collection.py check "$out"
~~~

Pass `--scene` with a single ID to limit any command. Reuse the same directory to continue an interrupted batch with unchanged sources. The tool verifies existing movies, writes new movies through a partial file and regenerates the posters. Use a fresh directory after changing art or encoder settings. Only `check` accepts the checkout as its target.

Expect 120 movies and 40 JPEGs. Review the full loops, especially frames 479 to 0, intricate gear teeth, foam, the moon rim and glass highlights. For each ID copy only the six MP4s and the two JPEGs from the verified encode directory into `Motion/`. The HD poster is 720 × 405 and the Compact poster is 1536 × 360. Keep both original scenes and the JSON catalog in place. Run `python3 tools/Motion/collection.py check Motion` on the Mac after staging, then run the [native checks](../../docs/maintainer-guide.md#moving-wallpapers).

### Drawing and budget

`illustrate.cpp` registers the paintings and animation functions. `Canvas.h` supplies native Quartz paths, gradients and parallel surface sampling. Each movie starts from a fresh raster at its own pixel dimensions. A camera height of 1000 drawing units keeps silhouettes centered while the panorama reveals additional scenery. The renderer caches the detailed background for that size and redraws moving elements at 24 fps. The 480 frames span [0, 2π) in 20 seconds. Tests also evaluate the unwrapped endpoint and the frame after it, compare the seam with adjacent steps and measure movement within each visible display.

The illustrated set uses silent H.264, square pixels, BT.709 and 4:2:0. CRF 19 with one keyframe per loop avoids repeatedly compressing the static background. The HD, QHD, UHD, Compact, Panorama and Wide ceilings are 1.1, 2.0, 3.3, 1.9, 3.9 and 5.2 Mb/s with two seconds of buffer. At those rates 20 scenes use about 870 MB before buffer variation, MP4 overhead and posters. The tool reports actual bytes and flags additions of 1 GB or more, or 1.8 GB including the original media. Check the published Windows executable separately as it also contains the application, runtime and dependencies.

## Northern Fjord and Orbital Dawn

Northern Fjord uses a terrain height field, layered aurora, starlight and rippled reflections. Orbital Dawn uses a ringed planet, moving light, evolving clouds and dust. The Metal kernels take a loop phase in the range [0, 1). The encoder skips the duplicate endpoint.

For these two originals only, run `zsh tools/Motion/render.zsh` from the repository root in Mac zsh with Swift, Metal and FFmpeg with libx264. The script prints a temporary output directory and checks the silent H.264 streams. Review the loops before copying the MP4 and JPEG files into Motion.

Each size gets a direct render. Orbital Dawn adds fine ridges that follow the moving dust and relief on the moons. Northern Fjord samples the rock surface more precisely and adds narrower aurora rays. A mild luma sharpening pass precedes encoding. All of this runs offline. The app still decodes a single selected format at 24 fps per panorama.

For a repeatable comparison on a bottom-aligned 1920 + 2560 + 1920 setup with a 1440-pixel center display, sample frame 120 at five seconds. Compare Wide scaled uniformly to 6400 × 1500 with Panorama at native size. For each one, trim 30 pixels at the top and bottom, then take the lower 1080 rows at x = 0 and 4480. Compare the before and after crops at 100%. Check stars, moon edges, the dark dust lanes, mountain faces and moving reflections. Check the transition from frame 479 to frame 0 and test hardware decoding separately from rendering.

# Rendering Webby’s built-in motion collection

Northern Fjord uses a terrain height field, layered aurora, starlight and rippled reflections. Orbital Dawn uses a ringed planet, moving light, evolving clouds and dust. The Metal kernels take a loop phase in the range [0, 1). The encoder skips the duplicate endpoint. Only the rendered files ship in the app.

| Suffix | Dimensions | Use |
| --- | --- | --- |
| None | 1920 × 1080 | Standard display and gallery |
| UHD | 3840 × 2160 | Larger standard displays |
| Compact | 3840 × 900 | Small panoramas, three-display preview and wide fallback |
| Wide | 7680 × 1800 | Large panoramas |

The wide camera reveals additional scenery on both sides. Keep the main subject within the center 6000 × 1440 area to protect both the 6000 × 1800 and triple-QHD crops. Check the full 20 seconds. Use square pixels and a centered aspect-fill crop. Keep motion visible across all three monitors. No dividers belong in the videos.

**Mac, zsh, from the repository root** — generate a fresh set in a temporary directory using Swift, Metal and FFmpeg with libx264. The HD assets originally shipped with the first scene revision. Rebuilding from the current shader can yield slight differences.

~~~sh
set -eo pipefail
out=$(mktemp -d)
swiftc -O tools/Motion/renderer.swift -o "$out/renderer"
for scene in Fjord Orbit; do
  for spec in '2560 1440 1920 1080 16 HD' '3840 2160 3840 2160 20 UHD' '7680 1800 7680 1800 20 Wide'; do
    read -r w h x y crf suffix <<< "$spec"
    if [[ "$suffix" = HD ]]; then suffix=""; fi
    "$out/renderer" "tools/Motion/$scene.metal" "$w" "$h" 480 480 0 |
      ffmpeg -v error -f rawvideo -pix_fmt rgba -s "$w"x"$h" -framerate 24 -i - \
        -an -vf "scale=$x:$y:flags=lanczos:out_color_matrix=bt709,format=yuv420p" \
        -c:v libx264 -preset fast -crf "$crf" -color_primaries bt709 -color_trc bt709 \
        -colorspace bt709 -movflags +faststart "$out/$scene$suffix.mp4"
  done
  ffmpeg -v error -i "$out/$scene"Wide.mp4 -vf scale=3840:900:flags=lanczos \
    -c:v libx264 -preset fast -crf 19 -movflags +faststart "$out/$scene"Compact.mp4
  ffmpeg -v error -i "$out/$scene.mp4" -frames:v 1 -vf scale=720:405 -q:v 2 "$out/$scene.jpg"
  ffmpeg -v error -i "$out/$scene"Compact.mp4 -frames:v 1 -vf scale=1536:360 -q:v 2 "$out/$scene"Compact.jpg
done
mv "$out/FjordWide.mp4" "$out/FjordMaster.mp4"
ffmpeg -v error -i "$out/FjordMaster.mp4" -an -c:v libx264 -preset medium -crf 21 \
  -maxrate 34M -bufsize 34M -movflags +faststart "$out/FjordWide.mp4"
echo "$out"
~~~

The large intermediate FjordMaster stays outside the app. Confirm that each clip contains 480 frames over 20 seconds and no audio, then watch the wrap point before updating Motion.

# Rendering Webby’s built-in motion collection

Northern Fjord uses a terrain height field, layered aurora, starlight and rippled reflections. Orbital Dawn uses a ringed planet, moving light, evolving clouds and dust. Both are original procedural animations. Their Metal kernels receive the loop phase in the range [0, 1). The encoder skips the duplicate endpoint.

The app decodes the H.264 files. Neither the renderer nor FFmpeg ships in the app. To generate new renders in a temporary folder, use a Metal-capable Mac with Swift and FFmpeg with libx264.

**Mac, zsh, from the repository root**

~~~sh
set -o pipefail
out=$(mktemp -d)
swiftc -O tools/Motion/renderer.swift -o "$out/renderer"
for scene in Fjord Orbit; do
  "$out/renderer" "tools/Motion/$scene.metal" 2560 1440 480 480 0 |
    ffmpeg -v error -f rawvideo -pix_fmt rgba -s 2560x1440 -framerate 24 -i - \
      -an -vf 'scale=1920:1080:flags=lanczos:out_color_matrix=bt709,format=yuv420p' \
      -c:v libx264 -preset medium -crf 16 -color_primaries bt709 -color_trc bt709 \
      -colorspace bt709 -movflags +faststart "$out/$scene.mp4"
  ffmpeg -v error -i "$out/$scene.mp4" -frames:v 1 -vf scale=720:405 -q:v 2 "$out/$scene.jpg"
  ffprobe -v error -show_entries stream=codec_name,width,height,nb_frames,duration "$out/$scene.mp4"
done
echo "$out"
~~~

Check that each result has one 1920 × 1080 video stream, 480 frames over 20 seconds and no audio. Watch the wrap point before replacing files in Motion.

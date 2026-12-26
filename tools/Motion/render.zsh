#!/bin/zsh
# Run from the repo root. Keep generated files separate until visual checks pass.
set -eo pipefail
out=$(mktemp -d)
echo "Rendering in $out"
swiftc -O tools/Motion/renderer.swift -o "$out/renderer"
for scene in Orbit Fjord; do
  for spec in '7680 1800 Wide 36' '6400 1500 Panorama 28' '3840 2160 UHD 26' '2560 1440 QHD 16' '1920 1080 HD 14' '3840 900 Compact 16'; do
    read -r w h suffix rate <<< "$spec"
    if [[ "$suffix" = HD ]]; then suffix=""; fi
    # The intermediate sizes use one reference and no frame reordering.
    # Keep the original encodes unchanged for larger and smaller displays.
    encoding=(-threads 10)
    if [[ "$suffix" = Panorama || "$suffix" = QHD ]]; then
      encoding=(-threads 8 -refs 1 -bf 0)
    fi
    name="$scene$suffix"
    echo "Encoding $name"
    "$out/renderer" "tools/Motion/$scene.metal" "$w" "$h" 480 480 0 |
      ffmpeg -v error -f rawvideo -pix_fmt rgba -s "${w}x$h" -framerate 24 -i - -an \
        -vf 'scale=out_color_matrix=bt709,format=yuv420p,unsharp=5:5:0.52' \
        -c:v libx264 "${encoding[@]}" -preset fast -crf 17 -maxrate "${rate}M" -bufsize "${rate}M" \
        -color_primaries bt709 -color_trc bt709 -colorspace bt709 -movflags +faststart "$out/$name.mp4"
    info=$(ffprobe -v error -show_entries stream=codec_name,width,height,pix_fmt,r_frame_rate,duration,nb_frames \
      -of csv=p=0 "$out/$name.mp4")
    if [[ "$info" != "h264,$w,$h,yuv420p,24/1,20.000000,480" ]]; then
      echo "Unexpected stream in $name: $info" >&2
      exit 1
    fi
  done
  ffmpeg -v error -i "$out/$scene.mp4" -frames:v 1 -vf scale=720:405 -q:v 2 "$out/$scene.jpg"
  ffmpeg -v error -i "$out/$scene"Compact.mp4 -frames:v 1 -vf scale=1536:360 -q:v 2 "$out/$scene"Compact.jpg
done

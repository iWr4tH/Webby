"""Build or inspect the additional offline Motion scenes on macOS."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MOTION = ROOT / "Motion"
# kb/s VBV ceilings. Two seconds of headroom keep the first keyframe sharp.
FORMATS = {
    "Wide": (7680, 1800, 5200),
    "Panorama": (6400, 1500, 3900),
    "UHD": (3840, 2160, 3300),
    "QHD": (2560, 1440, 2000),
    "Compact": (3840, 900, 1900),
    "": (1920, 1080, 1100),
}
POSTERS = {"": (720, 405), "Compact": (1536, 360)}
FRAMES = 480
FPS = 24
FFMPEG = ["ffmpeg", "-nostdin", "-loglevel", "error", "-xerror", "-y"]


def catalog():
    entries = json.loads((MOTION / "Illustrations.json").read_text())
    ids = [entry["id"] for entry in entries]
    titles = [entry["title"] for entry in entries]
    stems = {f"{name}{suffix}".lower() for name in ["Fjord", "Orbit", *ids] for suffix in FORMATS}
    if (len(ids) != 20 or len(set(titles)) != 20 or len(stems) != 22 * len(FORMATS)
            or not all(re.fullmatch("[A-Z][a-z]+", name) for name in ids) or not all(titles)):
        raise ValueError("Expected 20 distinct illustration IDs and titles without filename collisions")
    return ids


def compile_renderer(directory):
    binary = Path(directory) / "illustrate"
    subprocess.run(["clang++", "-std=c++17", "-fblocks", "-Wall", "-Wextra", "-O3",
                    "-framework", "CoreGraphics", HERE / "illustrate.cpp", "-o", binary], check=True)
    registered = subprocess.check_output([binary, "--list"], text=True).splitlines()
    if sorted(registered) != sorted(catalog()):
        raise ValueError("Illustration catalog and renderer disagree")
    return binary


def render(binary, scene, size, first, count, options):
    w, h = size
    cmd = [binary, scene, str(w), str(h), str(first), str(count)]
    with subprocess.Popen(cmd, stdout=subprocess.PIPE) as source:
        try:
            subprocess.run([*FFMPEG, "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{w}x{h}",
                            "-framerate", str(FPS), "-i", "-", "-an", *options],
                           stdin=source.stdout, check=True)
        finally:
            source.stdout.close()
        if source.wait():
            raise RuntimeError(f"Failed rendering {scene} {size}")


def validate(path, size, frames=None):
    streams = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_streams", "-of", "json", path]))["streams"]
    expected = {"width": size[0], "height": size[1], "codec_name": "mjpeg"}
    if frames:
        expected.update(codec_name="h264", nb_frames=str(frames), pix_fmt="yuv420p",
                        r_frame_rate="24/1", avg_frame_rate="24/1", sample_aspect_ratio="1:1",
                        color_space="bt709", color_transfer="bt709", color_primaries="bt709",
                        duration=f"{frames / FPS:.6f}")
        if size in (FORMATS["QHD"][:2], FORMATS["Panorama"][:2]):
            expected.update(has_b_frames=0)
            # Recent ffprobe versions omit refs. Check the decoder contract in the SPS.
            probe = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", path, "-c", "copy",
                                    "-bsf:v", "trace_headers", "-frames:v", "1", "-f", "null", "-"],
                                   stderr=subprocess.PIPE, text=True, check=True)
            if not re.search(r"max_num_ref_frames\s+[01]+ = 1\b", probe.stderr):
                raise ValueError(f"Expected one reference frame in {path}")
    if len(streams) != 1 or any(streams[0].get(k) != v for k, v in expected.items()):
        raise ValueError(f"Unexpected stream in {path}. Expected {expected}, got {streams}")
    return path.stat().st_size


def encode(binary, scene, suffix, target, frames):
    w, h, rate = FORMATS[suffix]
    intermediate = suffix in ("Panorama", "QHD")
    options = ["-threads", "8", "-refs", "1", "-bf", "0"] if intermediate else ["-threads", "10", "-refs", "2"]
    # Keep a single keyframe for the static painting. All variants decode independently.
    render(binary, scene, (w, h), 0, frames, [
        "-vf", ("scale=out_color_matrix=bt709,format=yuv420p,setsar=1,"
                "setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709"),
        "-c:v", "libx264", "-preset", "fast", *options, "-crf", "19",
        "-g", str(FRAMES), "-sc_threshold", "0", "-maxrate", f"{rate}k", "-bufsize", f"{rate*2}k",
        "-x264-params", "colorprim=bt709:transfer=bt709:colormatrix=bt709",
        "-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709",
        "-movflags", "+faststart", target])
    validate(target, (w, h), frames)


def preview(binary, scene, out):
    # These are independent evaluations at production sizes. Only the review
    # strips and thumbnails are reduced for convenient side-by-side viewing.
    for suffix in ("UHD", "Wide", "Panorama"):
        size = FORMATS[suffix][:2]
        file = out / f"{scene}{suffix}.jpg"
        render(binary, scene, size, 0, 1, ["-frames:v", "1", "-q:v", "1", file])
        validate(file, size)
        if suffix == "Wide":
            filters = "crop=7680:1440:0:180,scale=1920:360"
            label = "Triple"
        elif suffix == "Panorama":
            filters = ("crop=6400:1440:0:30,drawbox=x=0:y=0:w=1920:h=360:t=fill:color=black,"
                       "drawbox=x=4480:y=0:w=1920:h=360:t=fill:color=black,scale=1600:360")
            label = "Mixed"
        else:
            continue
        subprocess.run([*FFMPEG, "-i", file, "-vf", filters, "-q:v", "2", out / f"{scene}{label}.jpg"], check=True)
    preview_posters(binary, scene, out)


def preview_posters(binary, scene, out):
    # Keep proof images separate from the delivery JPEGs decoded from the MP4s.
    proofs = out / "posters"
    proofs.mkdir(exist_ok=True)
    for suffix, (w, h) in POSTERS.items():
        target = proofs / f"{scene}{suffix}.jpg"
        render(binary, scene, FORMATS[suffix][:2], 0, 1,
               ["-frames:v", "1", "-vf", f"scale={w}:{h}:flags=lanczos", "-q:v", "2", target])
        validate(target, (w, h))


def poster(movie, target, size):
    w, h = size
    subprocess.run([*FFMPEG, "-i", movie, "-frames:v", "1", "-vf", f"scale={w}:{h}:flags=lanczos",
                    "-q:v", "2", target], check=True)
    validate(target, size)


def batch(binary, scene, out, mode):
    total = 0
    for suffix, (w, h, _) in FORMATS.items():
        path = out / f"{scene}{suffix}.mp4"
        if mode == "encode" and not path.exists():
            print(f"  {path.name}", flush=True)
            partial = path.with_suffix(".partial.mp4")
            encode(binary, scene, suffix, partial, FRAMES)
            partial.replace(path)
        total += validate(path, (w, h), FRAMES)
        if suffix in POSTERS:
            image = path.with_suffix(".jpg")
            if mode == "encode":
                poster(path, image, POSTERS[suffix])
            total += validate(image, POSTERS[suffix])
    return total


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["preview", "sample", "encode", "check"])
    parser.add_argument("output", type=Path)
    parser.add_argument("--scene", choices=catalog(), help="limit run to one illustration")
    args = parser.parse_args()
    out = args.output.expanduser().resolve()
    scenes = [args.scene] if args.scene else catalog()
    if args.mode == "sample" and not args.scene:
        parser.error("sample requires --scene")
    if args.mode != "check":
        if out == ROOT or ROOT in out.parents:
            parser.error("choose a staging directory outside the checkout")
        out.mkdir(parents=True, exist_ok=True)
    print(f"{args.mode} → {out}", flush=True)
    total = 0
    with tempfile.TemporaryDirectory() as tmp:
        binary = None if args.mode == "check" else compile_renderer(tmp)
        for scene in scenes:
            print(scene, flush=True)
            if args.mode == "preview":
                preview(binary, scene, out)
            elif args.mode == "sample":
                start = time.monotonic()
                target = out / f"{scene}-sample.mp4"
                encode(binary, scene, "Wide", target, 72)
                sizes = subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "packet=size",
                                                 "-of", "csv=p=0", target], text=True).splitlines()
                # Account for the opening keyframe only once.
                estimate = target.stat().st_size + (FRAMES-72)*sum(map(int, sizes[24:]))/48
                print(f"72 frames in {time.monotonic()-start:.1f} s, projected Wide {estimate/1e6:.2f} MB")
            else:
                total += batch(binary, scene, out, args.mode)
                print(f"Verified so far {total/1e6:.2f} MB", flush=True)
    if total:
        original = sum(p.stat().st_size for name in ("Fjord", "Orbit") for p in MOTION.glob(name + "*"))
        print(f"Selected assets plus originals {(total+original)/1e6:.2f} MB")
        if total >= 1_000_000_000 or total + original >= 1_800_000_000:
            raise SystemExit("Review Motion size before packaging")


if __name__ == "__main__":
    main()

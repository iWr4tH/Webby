"""Offline rendering checks. Run from the checkout with Python 3 on macOS."""
from pathlib import Path
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "Motion"))
import collection


WIDTH, HEIGHT = 768, 180
FRAME_BYTES = WIDTH * HEIGHT * 4


def sample(renderer, name, first, count):
    data = subprocess.check_output([renderer, name, str(WIDTH), str(HEIGHT), str(first), str(count)])
    if len(data) != FRAME_BYTES * count:
        raise ValueError(f"{name}: incomplete frame")
    return [data[i:i+FRAME_BYTES] for i in range(0, len(data), FRAME_BYTES)]


def delta(a, b):
    return sum(abs(x-y) for x, y in zip(a, b)) / len(a)


def motion(a, b, left, right, top, bottom):
    changed = 0
    for j in range(top, bottom):
        for i in range(left, right):
            k = (j * WIDTH + i) * 4
            if max(abs(a[k+c] - b[k+c]) for c in range(3)) > 12:
                changed += 1
    return changed


def test_loop(renderer, name):
    zero, one = sample(renderer, name, 0, 2)
    later, = sample(renderer, name, 113, 1)
    before, last, end, after = sample(renderer, name, 478, 4)
    # The renderer evaluates unwrapped phase so an accidental non-periodic
    # component cannot pass simply because frame indices are taken modulo 480.
    endpoint = max(delta(zero, end), delta(one, after))
    step = delta(last, zero)
    neighbor = (delta(before, last) + delta(zero, one)) * .5
    if endpoint > .015 or step > 2 * neighbor + .012 or step == 0:
        raise ValueError(f"{name}: endpoint {endpoint}, seam {step}, neighbors {neighbor}")
    # Center 80% of height on three equal displays. On the mixed canvas
    # the outside panels lose the upper 360 rows as well as the 30px trim.
    panels = [(0, 256, 18, 162), (256, 512, 18, 162), (512, 768, 18, 162),
              (0, 230, 47, 176), (230, 538, 4, 176), (538, 768, 47, 176)]
    changed = [motion(zero, later, *panel) for panel in panels]
    if min(changed) < 25:
        raise ValueError(f"{name}: little visible motion on one or more screens {changed}")
    print(f"{name:10} endpoint {endpoint:.5f} seam {step:.3f} adjacent {neighbor:.3f}"
          f" changed pixels {changed}", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        binary = collection.compile_renderer(tmp)
        for scene in collection.catalog():
            test_loop(binary, scene)

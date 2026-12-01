"""Compare scratch renders with the accepted P009 files and P010 printed faces."""
import io
import json
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[4]
OUT = ROOT / "build/p010-r01"
BASELINE = "f75b7988f761f0160a89811b1e00113ce479af76"
P010 = "e92460f"


def pixels(path):
    with Image.open(path) as image:
        return np.array(image.convert("RGBA"))


def committed_pixels(path, revision=BASELINE):
    relative = path.relative_to(ROOT).as_posix()
    data = subprocess.check_output(["git", "show", f"{revision}:{relative}"], cwd=ROOT)
    return pixels(io.BytesIO(data))


def diff(before, after):
    assert before.shape == after.shape, (before.shape, after.shape)
    return int(np.any(before != after, axis=2).sum())


report = {}
changed_in_p010 = set(subprocess.check_output(
    ["git", "diff", "--name-only", BASELINE, P010, "--",
     "docs/art/reviews/p009-r01c", "docs/art/reviews/p009-r02b"],
    cwd=ROOT, text=True,
).splitlines())
for review in ("p009-r01c", "p009-r02b"):
    accepted = ROOT / "docs/art/reviews" / review
    captures = sorted((OUT / review).glob("*.png"))
    assert captures, f"Missing accepted captures in {review}"
    for rendered in captures:
        path = accepted / rendered.name
        if not path.is_file():
            continue
        changed_in_p010.discard(path.relative_to(ROOT).as_posix())
        # R02B changed the mixed fixture after the R01C golden was made.
        if review == "p009-r01c" and path.name.startswith("combat_screen_mixed_large_"):
            report[f"{review}/{path.name} (R02B fixture)"] = diff(
                committed_pixels(path, P010), pixels(rendered)
            )
        else:
            report[f"{review}/{path.name}"] = diff(committed_pixels(path), pixels(rendered))
assert not changed_in_p010, f"Missing regenerated P010-overwritten captures: {changed_in_p010}"

gpu = OUT / "gpu"
for suffix in ("1080p", "720p"):
    for view in ("closed_default", "closed_mixed_hand"):
        name = f"{view}_{suffix}.png"
        report[f"P010/{name}"] = diff(
            committed_pixels(ROOT / "docs/art/reviews/p010" / name, P010),
            pixels(gpu / name),
        )
    report["Printed face refresh/" + suffix] = diff(
        pixels(gpu / f"printed_source_before_{suffix}.png"),
        pixels(gpu / f"printed_source_after_{suffix}.png"),
    )
(OUT / "parity.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
assert not any(report.values()), {key: value for key, value in report.items() if value}
print(f"PASS {len(report)} image comparisons, zero differing pixels against matching fixtures.")

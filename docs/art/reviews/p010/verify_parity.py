"""Compare regenerated protected P009 views to the reviewed commit, then P010 printed faces."""
from pathlib import Path
import io, json, subprocess
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parent
BASELINE = "f75b7988f761f0160a89811b1e00113ce479af76"

def original(path):
    relative = path.relative_to(ROOT).as_posix()
    return np.array(Image.open(io.BytesIO(subprocess.check_output(["git","show",BASELINE+":"+relative],cwd=ROOT))))

def diff(before, after):
    assert before.shape == after.shape, (before.shape, after.shape)
    return int(np.any(before != after, axis=2).sum())

report = {}
spell = ROOT / "docs/art/reviews/p009-r01c"
for path in sorted(spell.glob("*.png")):
    if path.name.startswith(("spell_", "creature_")):
        report["Spell/" + path.name] = diff(original(path), np.array(Image.open(path)))
equipment = ROOT / "docs/art/reviews/p009-r02b"
prefixes = ("frame_", "glyph_", "mana_", "protection_", "bare_frame", "imported_mask", "equipment_hand_", "mixed_hand_")
for path in sorted(equipment.glob("*.png")):
    if path.name.startswith(prefixes):
        report["Equipment/" + path.name] = diff(original(path), np.array(Image.open(path)))
for suffix in ("1080p", "720p"):
    report["Closed mixed hand/" + suffix] = diff(original(equipment / f"mixed_hand_{suffix}.png"),
        np.array(Image.open(OUT / f"closed_mixed_hand_{suffix}.png")))
    report["Printed face refresh/" + suffix] = diff(np.array(Image.open(OUT / f"printed_source_before_{suffix}.png")),
        np.array(Image.open(OUT / f"printed_source_after_{suffix}.png")))
(OUT / "parity.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
assert not any(report.values()), {k:v for k,v in report.items() if v}
print(f"PASS {len(report)} image comparisons, zero differing pixels. Baseline {BASELINE}.")


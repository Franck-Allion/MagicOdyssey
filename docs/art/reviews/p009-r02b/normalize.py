"""Deterministic Equipment alpha normalization. RGB and source bytes are protected."""
from pathlib import Path
import hashlib, json
import numpy as np
from PIL import Image, ImageFilter
ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parent

def main():
    source = ROOT / "assets/_source/lot1/cards/frames/mo_card_frame_equipment_v01.png"
    runtime = ROOT / "assets/textures/cards/mo_card_frame_equipment_v01.png"
    image = Image.open(source)
    assert image.mode == "RGBA" and image.size == (1086, 1448)
    before = np.array(image)
    alpha = before[:, :, 3]
    core = np.array(Image.fromarray((alpha >= 250).astype("uint8") * 255).filter(ImageFilter.MinFilter(5))) > 0
    after = before.copy()
    after[:, :, 3][core] = 255
    after[:, :, 3][alpha <= 1] = 0
    assert np.array_equal(before[:, :, :3], after[:, :, :3])
    for x,y,r,b in [(180,910,906,948),(140,990,946,1280),(100,120,200,190)]:
        assert after[y:b,x:r,3].min() == 255
    Image.fromarray(after).save(runtime)
    report = {
        "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
        "runtime_sha256": hashlib.sha256(runtime.read_bytes()).hexdigest(),
        "size": image.size, "mode": image.mode,
        "source_alpha_histogram": np.bincount(alpha.ravel(), minlength=256).tolist(),
        "runtime_alpha_histogram": np.bincount(after[:,:,3].ravel(), minlength=256).tolist(),
        "source_groups": {"0": int((alpha==0).sum()), "1": int((alpha==1).sum()),
                          "2-253": int(((alpha>=2)&(alpha<=253)).sum()),
                          "254": int((alpha==254).sum()), "255": int((alpha==255).sum())},
        "opaque_core_pixels": int(core.sum()), "alpha1_removed": int((alpha==1).sum()),
        "rgb_changes": 0, "transition_pixels_preserved": int(((alpha>1)&~core).sum()),
        "rule": "5x5 neighborhood all alpha>=250 becomes 255. Alpha<=1 becomes 0. Other alpha is preserved."
    }
    (OUT/"alpha.json").write_text(json.dumps(report,indent=2)+"\n")
    art = Image.open(ROOT/"assets/_source/lot1/cards/illustrations/mo_illustration_arcane_knight_test_v01.png").convert("RGBA")
    for name, bg in [("dark",Image.new("RGBA",image.size,(15,18,25,255))),
                     ("light",Image.new("RGBA",image.size,(245,245,238,255))),
                     ("illustrated",art.resize(image.size))]:
        for label, arr in [("before",before),("after",after)]:
            Image.alpha_composite(bg,Image.fromarray(arr)).save(OUT/f"alpha_{name}_{label}.png")
    print(json.dumps({k:v for k,v in report.items() if "histogram" not in k},indent=2))
if __name__ == "__main__":
    main()

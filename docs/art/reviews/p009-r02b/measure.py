"""Mask-wide and raster-ink checks against independently traced source contours."""
from pathlib import Path
import json
import numpy as np
from PIL import Image,ImageDraw
OUT=Path(__file__).resolve().parent
def arr(name):return np.array(Image.open(OUT/(name+".png")).convert("RGBA"))
def poly(points):
    im=Image.new("L",(2172,2896))
    ImageDraw.Draw(im).polygon([(2*x,2*y) for x,y in points],fill=255)
    return np.array(im)[1::2,1::2]>0
def bounds(mask):
    y,x=np.where(mask)
    return [int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)]
contours={"crown":[(543,23),(566,48),(543,84),(522,48)],
          "bridge":[(543,823),(569,851),(543,890),(517,851)],
          "footer":[(543,1323),(569,1354),(543,1395),(517,1354)]}
regions={k:poly(v) for k,v in contours.items()}
mask=arr("imported_mask")[:,:,0]
union=np.logical_or.reduce(list(regions.values()))
assert (mask[~union]==0).all(), "Mask leaks outside traced crystals"
gems={}
for name,region in regions.items():
    coverage=float(mask[region].sum())/255/region.sum()
    assert coverage>.8,(name,coverage)
    gems[name]={"crystal_xyxy":bounds(region),"area":int(region.sum()),"mask_coverage_percent":round(100*coverage,2)}
bare=arr("bare_frame")
rarities={}
for name in ["common","uncommon","rare","epic","legendary"]:
    rendered=arr("frame_"+name)
    change=np.any(rendered[:,:,:3]!=bare[:,:,:3],axis=2)
    outside=int((change&~union).sum())
    alpha=int((rendered[:,:,3]!=bare[:,:,3]).sum())
    assert outside==alpha==0,(name,outside,alpha)
    rarities[name]={"outside_crystals":outside,"alpha_changes":alpha,
        "gem_changes":{k:int((v&change).sum()) for k,v in regions.items()}}
glyph={}
for name in ["weapon","protection"]:
    image=arr("glyph_"+name)
    ink=(image[:,:,0]>100)&(image[:,:,3]>=32)
    box=bounds(ink)
    assert box[1]>905 and box[3]<951 and box[0]>200 and box[2]<886,box
    glyph[name]={"ink_xyxy":box,"center":[(box[0]+box[2])/2,(box[1]+box[3])/2],
                 "margins_to_plate":[box[0]-200,box[1]-898,886-box[2],951-box[3]]}
(OUT/"measurements.json").write_text(json.dumps({"crystal_contours":contours,"gems":gems,
    "mask_outside_crystals":int((mask[~union]>0).sum()),"rarities":rarities,"glyph":glyph},indent=2)+"\n")
print(json.dumps({"gems":gems,"glyph":glyph},indent=2))

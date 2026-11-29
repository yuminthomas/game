"""문서용 스프라이트 시트: python3 tools/art/sheets.py → docs/screenshots/sheet_*.png (2배 확대, 이름 없음)."""
import glob
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
SPR = os.path.join(ROOT, "assets", "sprites")
OUT = os.path.join(ROOT, "docs", "screenshots")
BG = (63, 135, 70, 255)


def sheet(patterns, out, scale=2, width=1400):
    files = []
    for p in patterns:
        files += sorted(f for f in glob.glob(os.path.join(SPR, p)) if not f.endswith("_n.png"))
    ims = [Image.open(f).convert("RGBA") for f in files]
    x = y = 6
    rowh = 0
    pos = []
    for im in ims:
        w, h = im.size[0] * scale, im.size[1] * scale
        if x + w > width:
            x = 6; y += rowh + 6; rowh = 0
        pos.append((x, y)); x += w + 6; rowh = max(rowh, h)
    img = Image.new("RGBA", (width, y + rowh + 6), BG)
    for im, p in zip(ims, pos):
        img.alpha_composite(im.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST), p)
    img.save(os.path.join(OUT, out))
    return len(ims)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    print("trees", sheet(["nature/tree_*_[0-3]_l_*.png", "nature/tree_oak_0_[ms]_*.png"], "sheet_trees.png"))
    print("bushes", sheet(["nature/bush_*.png"], "sheet_bushes.png", 3))
    print("buildings", sheet(["props/bld_*_full.png"], "sheet_buildings.png"))
    print("props", sheet(["props/" + k + "*.png" for k in ("barrel", "crate", "cart", "woodpile", "bench", "lamp_post", "signpost", "mailbox", "basket",
                                                         "chicken_coop", "bucket", "haystack", "scarecrow", "fence", "flower_pot", "flowerbed", "field", "crop",
                                                         "well", "swing", "dining", "laundry", "cloth", "statue", "windmill")], "sheet_village_props.png", 3))

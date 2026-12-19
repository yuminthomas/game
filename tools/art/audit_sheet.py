"""15단계 [4] 그래픽 전수 조사용 모음 그림: 종류별로 모든 스프라이트를 이름표와 함께 한 장에.
python3 tools/art/audit_sheet.py <폴더>   (예: docs/screenshots/audit/before)
바탕은 게임 풀밭 색(T2)에 가깝게, 2배 확대. 이름표는 그림 아래.
"""
import os
import re
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SPR = os.path.join(ROOT, "assets", "sprites")

# 종류: (모음 이름, 폴더, 이름 정규식)
GROUPS = [
    ("01_structures_ruins", "props", r"^(pillar|ruin_wall|ruin_house|arch|block|rubble|relic|stairs|fence_broken|statue_|fountain|well|stone_table|windmill)"),
    ("02_structures_giant", "props", r"^(giant_|meridian_remnant|chronolith|chrono_shard|portal_gate|plaza_crystal)"),
    ("03_structures_village", "props", r"^v_"),
    ("04_structures_kit", "structures", r"^st_"),
    ("05_small_props", "props", r"^(brazier|torch|lantern|workbench|storage|chest|swing|laundry|cloth|device|crystal|sword|fire_)"),
    ("06_bushes", "nature", r"^bush_"),
    ("07_rocks", "nature", r"^rock_"),
    ("08_ground_decor", "nature", r"^(grass|tuft|flower|mushroom|glowplant|pebble|leaves)"),
    ("09_trees", "nature", r"^tree_.*_0$"),
    ("10_tiles", "tiles", r"."),
]
BG = (31, 98, 100, 255)        # 풀밭(T2) 바탕


def sprites(folder, pat):
    d = os.path.join(SPR, folder)
    out = []
    for fn in sorted(os.listdir(d)):
        if not fn.endswith(".png") or fn.endswith("_n.png"):
            continue
        nm = fn[:-4]
        if re.search(pat, nm):
            out.append((nm, os.path.join(d, fn)))
    return out


def sheet(items, scale=2, width=1600):
    font = ImageFont.load_default()
    ims = [(nm, Image.open(p).convert("RGBA")) for nm, p in items]
    pad, lab = 10, 14
    x = y = pad
    rowh = 0
    pos = []
    for nm, im in ims:
        w = max(im.width * scale, len(nm) * 6 + 4)
        h = im.height * scale + lab
        if x + w > width and x > pad:
            x = pad; y += rowh + pad; rowh = 0
        pos.append((x, y, w)); x += w + pad; rowh = max(rowh, h)
    sh = Image.new("RGBA", (width, y + rowh + pad), BG)
    dr = ImageDraw.Draw(sh)
    for (nm, im), (px, py, w) in zip(ims, pos):
        sh.alpha_composite(im.resize((im.width * scale, im.height * scale), Image.NEAREST), (px, py))
        dr.text((px, py + im.height * scale + 2), nm, fill=(238, 241, 245, 255), font=font)
    return sh


def main(out):
    os.makedirs(out, exist_ok=True)
    total = 0
    for name, folder, pat in GROUPS:
        items = sprites(folder, pat)
        if not items:
            continue
        scale = 1 if name in ("09_trees", "02_structures_giant") else 2
        sheet(items, scale).save(os.path.join(out, name + ".png"))
        total += len(items)
        print(name, len(items))
    print("합계", total)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "screenshots", "audit", "before"))

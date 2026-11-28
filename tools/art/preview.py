"""생성된 그림을 한 장에 모아 보기: python3 preview.py <폴더 또는 접두어> <출력.png> [배율]"""
import glob, os, sys
from PIL import Image
root = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites")
pat, out = sys.argv[1], sys.argv[2]
scale = int(sys.argv[3]) if len(sys.argv) > 3 else 3
files = sorted(f for f in glob.glob(os.path.join(root, pat + "*.png")) if not f.endswith("_n.png"))
ims = [Image.open(f) for f in files]
W = 900
x = y = rowh = 4
pos = []
for im in ims:
    w, h = im.size[0] * scale, im.size[1] * scale
    if x + w > W: x = 4; y += rowh + 4; rowh = 0
    pos.append((x, y)); x += w + 4; rowh = max(rowh, h)
sheet = Image.new("RGBA", (W, y + rowh + 4), (63, 135, 70, 255))
for im, p in zip(ims, pos):
    sheet.alpha_composite(im.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST), p)
sheet.save(out); print(len(ims), "images", sheet.size)

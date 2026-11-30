"""색보정 LUT 만들기: python3 tools/art/luts.py → assets/luts/<스타일>_<시간대>_<날씨>.png
32×32×32 색 격자를 1024×32 한 장에 펼친다 (가로: 파랑 칸 32개 × 빨강 32, 세로: 초록). 값은 data/luts.json.
그림자는 푸르게, 밝은 곳은 따뜻하게(스플릿 톤), 약한 S 곡선, 날씨별 채도·대비·색온도."""
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "assets", "luts")


def grade(rgb, t, w, st):
    lum = (rgb @ np.array([0.299, 0.587, 0.114]))[..., None]
    sh = (1.0 - lum) ** 2
    hi = lum ** 2
    c = rgb + np.array(t["shadow"]) * sh * 1.6 + np.array(t["highlight"]) * hi * 1.6
    temp = w["temp"] + st["temp"]
    c = c + np.array([temp, temp * 0.25, -temp]) * lum
    con = t["contrast"] * w["contrast"]
    # 부드러운 S 곡선 (0.5 중심)
    c = 0.5 + (c - 0.5) * con
    c = c + (c - c ** 2) * (con - 1.0) * 0.0
    lum2 = (c @ np.array([0.299, 0.587, 0.114]))[..., None]
    sat = t["sat"] * w["sat"] * st["sat"]
    c = lum2 + (c - lum2) * sat
    lift = np.array(t["lift"]) + w["lift"]
    c = lift + c * (1.0 - lift)
    c = c * t["gain"] * w["gain"]
    return np.clip(c, 0, 1)


def build():
    cfg = json.load(open(os.path.join(ROOT, "data", "luts.json"), encoding="utf-8"))
    os.makedirs(OUT, exist_ok=True)
    g = np.linspace(0, 1, 32)
    b, gg, r = np.meshgrid(g, g, g, indexing="ij")     # [b, g, r]
    rgb = np.stack([r, gg, b], -1)                      # (32b, 32g, 32r, 3)
    n = 0
    for sn, st in cfg["styles"].items():
        for tn, t in cfg["times"].items():
            for wn, w in cfg["weathers"].items():
                out = grade(rgb, t, w, st)
                img = np.zeros((32, 1024, 3), np.uint8)
                for bi in range(32):
                    img[:, bi * 32:(bi + 1) * 32] = (out[bi] * 255 + 0.5).astype(np.uint8)
                Image.fromarray(img, "RGB").save(os.path.join(OUT, f"{sn}_{tn}_{wn}.png"))
                n += 1
    return n


if __name__ == "__main__":
    print("LUT", build())

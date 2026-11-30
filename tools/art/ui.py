"""UI 틀·커서 (docs/ART_STYLE.md 8장, 원칙 0: 둥근 모서리 없음, 꺾인 모서리).

ui/panel 24×24 (여백 6) · ui/tip 24×24 · ui/btn_* 12×12 (여백 4) · ui/slot·slot_rim 20×20 (여백 4) · ui/bar 16×10 (여백 4)
ui/divider 24×3 · ui/gem 7×9 · ui/gem_big 9×11 · ui/cursor 12×14 (끝점 0,0) · ui/cursor_attack 13×13 (가운데)
반투명이 필요해 Canvas(불리언 알파) 대신 RGBA 배열에 팔레트 색 + 알파로 그린다. 색은 팔레트 검사를 거친다.
"""
import os

import numpy as np
from PIL import Image

from palette import ALL, COLORS

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites", "ui")


class Img:
    def __init__(self, w, h):
        self.a = np.zeros((h, w, 4), np.uint8)
        self.w, self.h = w, h

    def r(self, x, y, w, h, c, alpha=255):
        x0, y0, x1, y1 = max(0, x), max(0, y), min(self.w, x + w), min(self.h, y + h)
        if x1 <= x0 or y1 <= y0: return
        self.a[y0:y1, x0:x1, :3] = COLORS[c]
        self.a[y0:y1, x0:x1, 3] = alpha

    def clear(self, x, y, w=1, h=1):
        self.a[y:y + h, x:x + w] = 0

    def save(self, name):
        rgb = {tuple(int(v) for v in p[:3]) for p in self.a.reshape(-1, 4) if p[3] > 0}
        bad = rgb - ALL
        if bad: raise ValueError(f"{name}: 팔레트 밖 색 {sorted(bad)[:3]}")
        os.makedirs(OUT, exist_ok=True)
        Image.fromarray(self.a, "RGBA").save(os.path.join(OUT, name + ".png"))


def frame(w, h, fill, fill_a, line, outer="D0", cut=2, tick=None, inner_shadow=False):
    """판: 바깥 1px 어두운 테, 안쪽 1px 선, 모서리를 cut px 계단으로 잘라냄."""
    im = Img(w, h)
    im.r(0, 0, w, h, outer, 230)
    im.r(1, 1, w - 2, h - 2, line, 255)
    im.r(2, 2, w - 4, h - 4, fill, fill_a)
    if inner_shadow: im.r(2, 2, w - 4, 1, "D0", 200)
    for (cx, cy, dx, dy) in ((0, 0, 1, 1), (w - 1, 0, -1, 1), (0, h - 1, 1, -1), (w - 1, h - 1, -1, -1)):
        for k in range(cut):           # 꺾인 모서리: 바깥 cut×cut 을 지우고 안쪽 선을 한 칸 들임
            for j in range(cut - k):
                im.clear(cx + dx * k, cy + dy * j)
        im.r(cx + dx * cut if dx > 0 else cx + dx * cut, cy + dy * 1 if dy > 0 else cy - 1, 1, 1, outer, 230)
        im.r(cx + dx * 1 if dx > 0 else cx - 1, cy + dy * cut if dy > 0 else cy + dy * cut, 1, 1, outer, 230)
        im.r(cx + dx * cut if dx > 0 else cx - cut, cy + dy * cut if dy > 0 else cy - cut, 1, 1, line, 255)
    if tick:
        im.r(cut + 1, 1, 3, 1, tick, 255)
        im.r(1, cut + 1, 1, 2, tick, 255)
    return im


def gem(w, h, core):
    """계단 마름모 결정 (위아래 뾰족, 2단 계단)."""
    im = Img(w, h)
    cx = w // 2
    rows = []
    half = h // 2
    for y in range(h):
        d = abs(y - half)
        wd = max(1, (w // 2) - (d * (w // 2)) // max(1, half - 0))
        rows.append(wd)
    # 계단을 2줄씩 묶어 1px 지그재그 대신 2px 계단
    for y in range(h):
        wd = rows[y - (y % 2)] if y < half else rows[min(h - 1, y + (y % 2))]
        im.r(cx - wd, y, wd * 2 + 1, 1, "D0", 255)
    for y in range(1, h - 1):
        wd = max(0, (rows[y - (y % 2)] if y < half else rows[min(h - 1, y + (y % 2))]) - 1)
        im.r(cx - wd, y, wd * 2 + 1, 1, "B4", 255)
        im.r(cx - wd, y, max(1, wd), 1, "B5", 255)
    im.r(cx, half - 1, 1, 3, core, 255)
    return im


def build():
    n = 0
    frame(24, 24, "D1", 225, "T4", tick="P3").save("panel"); n += 1
    frame(24, 24, "D0", 240, "B4").save("tip"); n += 1
    frame(12, 12, "D2", 235, "T3", cut=1).save("btn_normal"); n += 1
    frame(12, 12, "D3", 245, "T6", cut=1).save("btn_hover"); n += 1
    frame(12, 12, "T1", 250, "B5", cut=1).save("btn_pressed"); n += 1
    frame(12, 12, "D1", 180, "S1", cut=1).save("btn_disabled"); n += 1
    frame(20, 20, "D0", 190, "D3", cut=1, inner_shadow=True).save("slot"); n += 1
    rim = Img(20, 20)                                   # 등급 테두리: 흰 선 + 모서리 눈금 (코드에서 물들임)
    rim.r(1, 1, 18, 1, "S6"); rim.r(1, 18, 18, 1, "S6"); rim.r(1, 1, 1, 18, "S6"); rim.r(18, 1, 1, 18, "S6")
    for (x, y) in ((0, 0), (17, 0), (0, 17), (17, 17)):
        rim.r(x, y + (0 if y == 0 else 2), 3, 1, "S6"); rim.r(x + (0 if x == 0 else 2), y, 1, 3, "S6")
    rim.save("slot_rim"); n += 1
    bar = Img(16, 10)
    bar.r(0, 0, 16, 10, "D0", 220); bar.r(1, 1, 14, 8, "T3"); bar.r(2, 2, 12, 6, "D0", 0)
    bar.a[2:8, 2:14] = 0
    bar.save("bar"); n += 1
    dv = Img(24, 3)
    for x in range(24):
        d = abs(x - 11.5)
        a = 255 if d < 6 else (170 if d < 9 else 90)
        if d >= 9 and x % 2 == 0: continue             # 끝으로 갈수록 끊기듯
        dv.r(x, 1, 1, 1, "T4", a)
    # 가운데(늘어나는 칸)는 청록 선만, 마젠타는 양 끝 여백 안의 작은 마름모 (늘려도 분홍이 번지지 않게)
    for x0 in (7, 15):
        dv.r(x0, 0, 2, 3, "P3"); dv.r(x0 - 1, 1, 4, 1, "P3")
    dv.save("divider"); n += 1
    gem(7, 9, "P3").save("gem"); n += 1
    gem(9, 11, "P3").save("gem_big"); n += 1
    # 커서: 계단 화살표 (2줄마다 1px 넓어짐 → 2px 계단), 남색 테두리
    cur = Img(12, 14)
    widths = [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 3, 2, 2, 1]
    for y, wd in enumerate(widths):
        cur.r(0, y, wd + 2, 1, "D0")
    for y, wd in enumerate(widths[:-1]):
        if y == 0: continue
        cur.r(1, y, wd, 1, "S6")
    cur.r(1, 2, 1, 7, "B5")
    cur.r(4, 11, 2, 3, "D0"); cur.r(4, 11, 1, 2, "S6")    # 꼬리
    cur.save("cursor"); n += 1
    ca = Img(13, 13)                                  # 공격 커서: 마젠타 네 모서리 괄호 + 가운데 점
    for (x, y, sx, sy) in ((0, 0, 1, 1), (12, 0, -1, 1), (0, 12, 1, -1), (12, 12, -1, -1)):
        for k in range(4):
            ca.r(x + sx * k, y, 1, 1, "P3"); ca.r(x, y + sy * k, 1, 1, "P3")
    ca.r(5, 5, 3, 3, "D0"); ca.r(6, 6, 1, 1, "P4")
    ca.save("cursor_attack"); n += 1
    return n


if __name__ == "__main__":
    print("ui:", build())

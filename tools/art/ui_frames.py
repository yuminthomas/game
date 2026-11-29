"""UI 틀 (docs/ART_STYLE.md 8장 '메리디안 유물'): python3 tools/art/ui_frames.py → assets/sprites/ui/*.png
9-슬라이스용 작은 그림. 팔레트 색만, 바탕은 반투명. 노멀맵 없음(UI 는 광원을 받지 않음)."""
import numpy as np
from PIL import Image

from lib import save
from palette import COLORS


def C(name, a=255):
    r, g, b = COLORS[name]
    return (r, g, b, a)


def blank(w, h):
    return np.zeros((h, w, 4), np.uint8)


def frame(w, h, fill, border_hi, border_lo, inner=None, outer="O0", corner=True, gem=True, fill_a=230, inner_a=255):
    a = blank(w, h)
    a[:, :] = C(fill, fill_a)
    if inner:
        a[2, 2:w - 2] = C(inner, inner_a); a[2:h - 2, 2] = C(inner, inner_a)
    # 금 테두리: 위·왼쪽 밝게, 아래·오른쪽 어둡게
    a[1, 1:w - 1] = C(border_hi); a[1:h - 1, 1] = C(border_hi)
    a[h - 2, 1:w - 1] = C(border_lo); a[1:h - 1, w - 2] = C(border_lo)
    # 바깥 어두운 선 (모서리 1px 깎음)
    a[0, 1:w - 1] = C(outer); a[h - 1, 1:w - 1] = C(outer); a[1:h - 1, 0] = C(outer); a[1:h - 1, w - 1] = C(outer)
    for (y, x) in [(0, 0), (0, w - 1), (h - 1, 0), (h - 1, w - 1)]:
        a[y, x] = (0, 0, 0, 0)
    if corner:
        # 모서리 장식: 금 L 자 + 결정 1px
        for (cy, cx, sy, sx) in [(1, 1, 1, 1), (1, w - 2, 1, -1), (h - 2, 1, -1, 1), (h - 2, w - 2, -1, -1)]:
            a[cy + sy, cx + sx] = C("L2")
            a[cy + 2 * sy, cx + sx] = C(border_hi); a[cy + sy, cx + 2 * sx] = C(border_hi)
            if gem: a[cy + 2 * sy, cx + 2 * sx] = C("C1")
    return a


def put(a, rel):
    save(Image.fromarray(a, "RGBA"), "ui/" + rel, with_normal=False)


def gem(w=7, h=9):
    """결정 마름모 (크로노포스·제목 장식)."""
    a = blank(w, h)
    cx, cy = w // 2, h // 2
    for y in range(h):
        for x in range(w):
            d = abs(x - cx) / (w / 2) + abs(y - cy) / (h / 2)
            if d <= 1.0:
                a[y, x] = C("W3")
                if x < cx and y < cy: a[y, x] = C("C1")
                elif x >= cx and y >= cy: a[y, x] = C("W2")
                if d > 0.78: a[y, x] = C("W1") if (x >= cx or y >= cy) else C("C0")
    a[cy - 1, cx - 1] = C("S5")
    return a


def divider(w=24):
    a = blank(w, 3)
    for x in range(w):
        k = min(x, w - 1 - x) / (w / 2)
        if k > 0.15: a[1, x] = C("E3" if k < 0.5 else "E4")
    cx = w // 2
    a[0, cx] = C("L2"); a[2, cx] = C("L2"); a[1, cx - 1] = C("L2"); a[1, cx + 1] = C("L2"); a[1, cx] = C("C1")
    return a


def bar_frame(w=16, h=10):
    a = blank(w, h)
    a[0, 1:w - 1] = C("O0"); a[h - 1, 1:w - 1] = C("O0"); a[1:h - 1, 0] = C("O0"); a[1:h - 1, w - 1] = C("O0")
    a[1, 1:w - 1] = C("E4"); a[h - 2, 1:w - 1] = C("E2"); a[1:h - 1, 1] = C("E4"); a[1:h - 1, w - 2] = C("E2")
    a[2:h - 2, 2:w - 2] = C("O0", 200)
    # 양 끝 장식 단추
    for x in (1, w - 2):
        a[h // 2 - 1:h // 2 + 1, x] = C("L2")
    return a


if __name__ == "__main__":
    put(frame(24, 24, "N0", "E4", "E2", inner="N1", fill_a=232), "panel")
    put(frame(24, 24, "O0", "E4", "E2", inner="N0", fill_a=245, gem=False), "tip")
    put(frame(12, 12, "N1", "E3", "E1", inner="N2", corner=False, fill_a=240, inner_a=200), "btn_normal")
    put(frame(12, 12, "N1", "L2", "E3", inner="B2", corner=False, fill_a=250, inner_a=230), "btn_hover")
    b = frame(12, 12, "N0", "C0", "W2", inner="O1", corner=False, fill_a=250)
    put(b, "btn_pressed")
    put(frame(12, 12, "O1", "S1", "S0", corner=False, fill_a=220), "btn_disabled")
    s = frame(20, 20, "O0", "E2", "E1", outer="O0", corner=False, fill_a=215)
    s[2, 2:18] = C("O1"); s[2:18, 2] = C("O1"); s[17, 2:18] = C("N1", 220); s[2:18, 17] = C("N1", 220)
    put(s, "slot")
    w = frame(20, 20, "S5", "S5", "S4", outer="O0", corner=False, fill_a=0)        # 등급색으로 물들일 흰 테두리
    w[2:18, 2:18] = (0, 0, 0, 0)
    put(w, "slot_rim")
    put(bar_frame(), "bar")
    put(gem(), "gem")
    put(gem(9, 11), "gem_big")
    put(divider(), "divider")
    print("ui frames ok")

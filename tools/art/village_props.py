"""4단계 마을 소품·밭 (docs/ART_STYLE.md 7장).
통, 상자, 수레, 장작더미, 빨래 바구니, 벤치, 꺼진 가로등, 빈 표지판, 화분, 화단, 우체통, 닭장, 두레박,
건초더미, 허수아비, 밭(고랑 조각), 작물(밀·양배추·당근 잎), 세로 울타리, 물레방아 없는 대신 풍차는 props.py."""
import math

import numpy as np

from lib import Sprite, jag, save, seeded
from palette import COLORS, ramp
from buildings import wall_texture


def wood(sp, m, bias=0.0, rmp="wood"):
    sp.blob(m, rmp, bias=bias, height=0.6, flat_top=True)


def barrel(v):
    sp = Sprite(14, 18)
    body = sp.ellipse(7, 9.5, 5.5, 7.5) & sp.rect(1, 3, 12, 14)
    sp.blob(body, "wood" if v == 0 else "tile_brown", bias=0.05, height=1.0)
    for y in (5, 13):
        sp.flat(sp.rect(1, y, 12, 1) & body, "S1")
        sp.pixel(3, y, "S3")
    top = sp.ellipse(7, 4, 5, 1.8)
    sp.blob(top, "wood", bias=0.3, height=0.3, flat_top=True)
    sp.flat(sp.ellipse(7, 4, 3.5, 1.0), "E1" if v == 0 else "W1")   # v1: 물 담긴 통
    sp.outline("K0")
    return sp


def crate(v):
    sp = Sprite(16, 16)
    front = sp.rect(1, 5, 14, 10)
    top = sp.rect(1, 2, 14, 3)
    wood(sp, front, -0.05)
    wood(sp, top, 0.3)
    sp.n[top] = (0, -0.7, 0.7)
    cols = ramp("wood")
    for x in (1, 14):
        sp.flat(sp.rect(x, 5, 1, 10), "E1")
    sp.flat(sp.rect(1, 5, 14, 1), "E1"); sp.flat(sp.rect(1, 14, 14, 1), "E1")
    sp.flat(sp.line_mask([(2, 13), (13, 6)], 1), "E1")
    if v == 1:     # 위에 작은 상자
        sp.flat(sp.rect(4, 0, 7, 2), "E3")
    sp.outline("K0")
    return sp


def cart():
    sp = Sprite(40, 26)
    bed = sp.rect(3, 6, 28, 10)
    wood(sp, bed, 0.0, "tile_brown")
    for x in range(5, 31, 4):
        sp.flat(sp.rect(x, 6, 1, 10), "E0")
    sp.flat(sp.rect(3, 6, 28, 1), "E3")
    shafts = sp.line_mask([(30, 13), (39, 17)], 1)
    wood(sp, shafts, 0.1)
    for wx in (9, 25):
        wh = sp.ellipse(wx, 18, 5, 5.5)
        sp.blob(wh, "timber", bias=0.0, height=0.6)
        sp.flat(sp.ellipse(wx, 18, 3, 3.4) & ~sp.ellipse(wx, 18, 2, 2.3), "E2")
        sp.flat(sp.rect(wx - 3, 18, 7, 1) | sp.rect(wx, 15, 1, 7), "E1")
        sp.pixel(wx, 18, "S3")
    # 실린 건초
    hay = jag(sp.ellipse(17, 6, 12, 4), np.random.default_rng(3), 0.4) & sp.rect(4, 0, 26, 7)
    sp.blob(hay, "thatch", bias=0.1, height=0.8)
    sp.outline("K0")
    return sp


def woodpile():
    sp = Sprite(30, 18)
    rng = np.random.default_rng(5)
    for row, (y, n, x0) in enumerate([(13, 5, 2), (9, 4, 5), (5, 3, 8)]):
        for i in range(n):
            cx = x0 + i * 5.2
            end = sp.ellipse(cx, y, 2.6, 2.6)
            sp.flat(end, "E1")                              # 껍질
            sp.flat(sp.ellipse(cx, y, 1.7, 1.7), "E4")      # 나이테 단면
            sp.pixel(int(cx), int(y), "E3")
            sp.pixel(int(cx) - 1, int(y) - 1, "E5")
    # 뒤로 뻗은 통나무 몸통
    sp.outline("K0")
    return sp


def bench():
    sp = Sprite(30, 16)
    seat = sp.rect(1, 6, 28, 3)
    back = sp.rect(1, 1, 28, 3)
    wood(sp, back, 0.1)
    wood(sp, seat, 0.25)
    for x in (3, 25):
        sp.flat(sp.rect(x, 9, 2, 6), "E1")
        sp.flat(sp.rect(x, 3, 2, 3), "E1")
    sp.outline("K0")
    return sp


def lamp_post():
    sp = Sprite(12, 40)
    pole = sp.rect(5, 10, 2, 28)
    sp.blob(pole, "timber", bias=0.1, height=0.5)
    base = sp.rect(3, 35, 6, 4)
    sp.blob(base, "stone", bias=0.1, height=0.4, flat_top=True)
    arm = sp.rect(5, 6, 6, 1)
    sp.flat(arm, "O1")
    cage = sp.rect(1, 3, 6, 8)
    sp.flat(cage, "O1")
    sp.flat(sp.rect(2, 5, 4, 5), "N0")          # 꺼진 유리
    sp.pixel(2, 5, "N1")
    sp.flat(sp.rect(0, 2, 8, 1), "S0")
    sp.outline("K0")
    return sp


def signpost(v):
    sp = Sprite(20, 28)
    post = sp.rect(9, 6, 2, 21)
    wood(sp, post, 0.0, "timber")
    boards = [sp.poly([(2, 5), (16, 5), (19, 8), (16, 11), (2, 11)])]
    if v == 1:
        boards.append(sp.poly([(18, 13), (4, 13), (1, 16), (4, 19), (18, 19)]))
    for b in boards:
        wood(sp, b, 0.15)                       # 글씨 없는 빈 표지판
        ys, xs = np.nonzero(b)
        sp.flat(b & (sp.grid()[1] == ys.max()), "E2")
    sp.outline("K0")
    return sp


def flower_pot(v):
    sp = Sprite(12, 14)
    pot = sp.poly([(2, 7), (10, 7), (9, 13), (3, 13)])
    sp.blob(pot, "brick", bias=0.1, height=0.6)
    sp.flat(sp.rect(2, 7, 8, 1), "R3")
    leaves = jag(sp.ellipse(6, 5, 4.5, 3.5), np.random.default_rng(v), 0.4)
    sp.blob(leaves, "bush_green", bias=0.05, height=0.8)
    fc = [("P0", "P1"), ("L1", "L2"), ("S4", "S5"), ("V0", "V1")][v % 4]
    for (x, y) in [(4, 3), (7, 2), (8, 5), (5, 6)][: 3 + v % 2]:
        sp.pixel(x, y, fc[1]); sp.pixel(x + 1, y, fc[0])
    sp.outline("K0")
    return sp


def flowerbed(v):
    sp = Sprite(34, 14)
    rng = np.random.default_rng(10 + v)
    border = sp.rect(1, 4, 32, 9)
    sp.blob(border, "stone", bias=0.1, height=0.4, flat_top=True)
    soil = sp.rect(3, 5, 28, 6)
    sp.flat(soil, "E1")
    sp.flat(sp.rect(3, 5, 28, 1), "E0")
    fc = [("P0", "P1"), ("L1", "L2"), ("S4", "S5"), ("V0", "V1")]
    for i in range(14):
        x = 4 + int(rng.random() * 26); y = 3 + int(rng.random() * 6)
        sp.pixel(x, y + 1, "G2"); sp.pixel(x, y + 2, "G3")
        c = fc[(i + v) % 4]
        sp.pixel(x, y, c[1]); sp.pixel(x - 1, y, c[0])
    sp.outline("K0")
    return sp


def mailbox():
    sp = Sprite(12, 22)
    post = sp.rect(5, 9, 2, 12)
    wood(sp, post, 0.0, "timber")
    box = sp.rect(1, 3, 10, 7) | sp.ellipse(6, 3.5, 5, 2.5)
    box &= sp.rect(1, 1, 10, 9)
    sp.blob(box, "slate", bias=0.1, height=0.6)
    sp.flat(sp.rect(2, 6, 3, 1), "O1")
    sp.flat(sp.rect(9, 2, 1, 4), "R2")          # 깃발
    sp.outline("K0")
    return sp


def basket(v):
    sp = Sprite(16, 12)
    b = sp.ellipse(8, 7, 6.5, 4) & sp.rect(1, 4, 14, 8)
    sp.blob(b, "thatch", bias=0.0, height=0.6)
    for x in range(2, 15, 2):
        sp.flat(sp.rect(x, 5, 1, 6) & b, "E2")
    sp.flat(sp.ellipse(8, 4.5, 6, 1.6), "E1")
    if v == 0:          # 빨래 바구니
        sp.blob(jag(sp.ellipse(8, 3.5, 5, 2), np.random.default_rng(1), 0.4), "cloth_white", bias=0.1, height=0.5)
    else:               # 사과
        for x in (5, 8, 11):
            sp.flat(sp.ellipse(x, 3.5, 1.5, 1.5), "R2"); sp.pixel(x - 1, 3, "R3")
    sp.outline("K0")
    return sp


def chicken_coop():
    sp = Sprite(34, 30)
    body = sp.rect(4, 12, 26, 14)
    wall_texture(sp, body, "plank", np.random.default_rng(4))
    roof = sp.poly([(1, 13), (33, 13), (29, 4), (5, 4)])
    sp.blob(roof, "tile_red", bias=0.05, height=0.4, flat_top=True)
    for y in range(6, 13, 3):
        sp.flat(sp.rect(2, y, 30, 1) & roof, "R0")
    hole = sp.ellipse(17, 21, 3, 3.5) & sp.rect(14, 17, 7, 9)
    sp.flat(hole, "O1")
    ramp_m = sp.line_mask([(17, 26), (24, 29)], 2)
    sp.blob(ramp_m, "wood", bias=0.1, height=0.3, flat_top=True)
    for x in (5, 28):
        sp.flat(sp.rect(x, 26, 2, 3), "E1")
    sp.outline("K0")
    return sp


def bucket():
    sp = Sprite(10, 10)
    b = sp.poly([(1, 3), (9, 3), (8, 9), (2, 9)])
    sp.blob(b, "wood", bias=0.05, height=0.6)
    sp.flat(sp.rect(1, 5, 8, 1) & b, "S1")
    sp.flat(sp.ellipse(5, 3, 3.5, 1), "E0")      # 비어 있는 두레박
    sp.flat(sp.line_mask([(1, 3), (5, 0), (9, 3)], 1), "S2")
    sp.outline("K0")
    return sp


def haystack(v):
    sp = Sprite(30 + v * 6, 24)
    rng = np.random.default_rng(20 + v)
    w = sp.w
    m = jag(sp.ellipse(w / 2, 15, w / 2 - 2, 10) & sp.rect(0, 0, w, 22), rng, 0.4)
    sp.blob(m, "thatch", bias=0.1, height=1.0)
    ys, xs = np.nonzero(m)
    cols = ramp("thatch")
    for j in rng.choice(len(xs), size=len(xs) // 4, replace=False):
        x, y = int(xs[j]), int(ys[j])
        for q in range(3):
            if y + q < sp.h and m[y + q, x]:
                sp.rgb[y + q, x] = cols[int(rng.integers(1, 5))]
    sp.flat(sp.rect(0, 21, w, 1) & m, "E1")
    sp.outline("K0")
    return sp


def scarecrow():
    sp = Sprite(24, 40)
    pole = sp.rect(11, 8, 2, 31)
    wood(sp, pole, 0.0, "timber")
    arm = sp.rect(2, 14, 20, 2)
    wood(sp, arm, 0.1, "timber")
    coat = sp.poly([(6, 14), (18, 14), (19, 28), (5, 28)])
    sp.blob(coat, "cloth_blue", bias=0.0, height=0.6)
    for y in (18, 23):
        sp.pixel(12, y, "L1")
    patch = sp.rect(14, 22, 3, 3)
    sp.flat(patch, "R1")
    for x in (4, 19):               # 소매 끝 짚
        sp.flat(sp.rect(x, 16, 2, 3), "L2")
    head = sp.ellipse(12, 9, 4, 4)
    sp.blob(head, "cloth_white", bias=0.1, height=0.8)
    sp.pixel(10, 9, "O1"); sp.pixel(13, 9, "O1")
    hat = sp.rect(6, 5, 12, 2) | sp.rect(8, 1, 8, 4)
    sp.blob(hat, "thatch", bias=0.1, height=0.4, flat_top=True)
    sp.outline("K0")
    return sp


def field(v):
    """밭 한 조각(32×24): 가로 고랑. 장식(바닥)으로 이어 깐다."""
    sp = Sprite(32, 24)
    rng = np.random.default_rng(30 + v)
    sp.flat(sp.rect(0, 0, 32, 24), "E2")
    for y in range(0, 24, 6):
        sp.flat(sp.rect(0, y + 3, 32, 2), "E1")    # 고랑
        sp.flat(sp.rect(0, y + 5, 32, 1), "E0")
        sp.flat(sp.rect(0, y, 32, 1), "E3")        # 두둑 윗면
    for i in range(18):
        sp.pixel(int(rng.random() * 32), int(rng.random() * 24), "E3" if rng.random() < 0.5 else "E1")
    return sp


def crop(kind, v):
    """작물 한 줄(32×14). wheat 밀, cabbage 양배추, carrot 당근 잎."""
    sp = Sprite(32, 14)
    rng = np.random.default_rng(40 + v + len(kind))
    if kind == "wheat":
        for x in range(1, 31, 2):
            hgt = 7 + int(rng.random() * 4)
            for y in range(hgt):
                sp.pixel(x, 13 - y, "G4" if y < hgt - 3 else ("L2" if y % 2 else "E5"))
            sp.pixel(x + (1 if x % 4 == 1 else -1), 13 - hgt, "E4")
    elif kind == "cabbage":
        for x in range(4, 30, 8):
            m = sp.ellipse(x, 9, 3.5, 3)
            sp.blob(m, "oak_lime", bias=0.1, height=1.0)
            sp.pixel(x - 1, 8, "G6")
            sp.flat(sp.rect(x - 3, 11, 7, 1) & m, "G2")
    else:
        for x in range(3, 31, 5):
            for dx, hgt in ((-1, 4), (0, 6), (1, 5)):
                for y in range(hgt):
                    sp.pixel(x + dx, 12 - y, "G3" if y < hgt - 1 else "G5")
            sp.pixel(x, 13, "L0")
    return sp


def fence_v():
    sp = Sprite(8, 20)
    sp.blob(sp.rect(3, 0, 2, 19), "wood", bias=0.05, height=0.5, flat_top=True)
    sp.blob(sp.rect(2, 0, 4, 3), "wood", bias=0.25, height=0.3, flat_top=True)
    sp.outline("K0")
    return sp


def build():
    out = {"props/barrel_0": barrel(0), "props/barrel_1": barrel(1), "props/crate_0": crate(0), "props/crate_1": crate(1),
           "props/cart": cart(), "props/woodpile": woodpile(), "props/bench": bench(), "props/lamp_post": lamp_post(),
           "props/signpost_0": signpost(0), "props/signpost_1": signpost(1), "props/mailbox": mailbox(),
           "props/basket_0": basket(0), "props/basket_1": basket(1), "props/chicken_coop": chicken_coop(),
           "props/bucket": bucket(), "props/haystack_0": haystack(0), "props/haystack_1": haystack(1),
           "props/scarecrow": scarecrow(), "props/fence_v": fence_v()}
    for v in range(4):
        out[f"props/flower_pot_{v}"] = flower_pot(v)
    for v in range(2):
        out[f"props/flowerbed_{v}"] = flowerbed(v)
        out[f"props/field_{v}"] = field(v)
    for k in ("wheat", "cabbage", "carrot"):
        out[f"props/crop_{k}"] = crop(k, 0)
    for k, sp in out.items():
        save(sp, k)
    return len(out)


if __name__ == "__main__":
    print("village props:", build())

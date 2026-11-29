"""4단계 라일라 마을 건물 (docs/ART_STYLE.md 7장).

3/4 시점: 위쪽은 지붕 면, 아래쪽은 앞 벽. 지붕(굴뚝 포함)은 따로 bld_<이름>_roof 로 저장해
플레이어가 건물 뒤로 가면 지붕만 반투명해진다 (Prop, data/props.json 의 occlude: "roof").
지붕 재질 5: slate tile_red tile_brown(나무 판자) thatch shingle_green
벽 재질 4: timber(회반죽+목조 골조) stone brick plank
충돌·부속 규칙은 이 스크립트가 data/props.json 의 ^bld_ 항목으로 다시 쓴다.
"""
import json
import os

import numpy as np

from lib import Sprite, jag, save, seeded
from palette import COLORS, ramp

ROOF_RAMP = {"slate": "slate", "tile_red": "tile_red", "tile_brown": "tile_brown", "thatch": "thatch", "shingle_green": "shingle_green"}
WALL_RAMP = {"timber": "plaster", "stone": "stone_wall", "brick": "brick", "plank": "wood"}
FLOWERS = [("P0", "P1"), ("L1", "L2"), ("S4", "S5"), ("V0", "V1")]


def col(name):
    return COLORS[name]


def darker(sp, mask, rmp, steps=1):
    """mask 안의 색을 같은 램프에서 steps 단계 어둡게."""
    cols = ramp(rmp)
    idx = {c: i for i, c in enumerate(cols)}
    ys, xs = np.nonzero(mask & sp.alpha)
    for y, x in zip(ys, xs):
        i = idx.get(tuple(sp.rgb[y, x]))
        if i is not None:
            sp.rgb[y, x] = cols[max(0, i - steps)]


# ---------------------------------------------------------------- 지붕
def roof_texture(sp, m, mat, rng, worn=0.0):
    rmp = ROOF_RAMP[mat]
    cols = ramp(rmp)
    sp.blob(m, rmp, bias=0.05, height=0.5, flat_top=True)
    ys, xs = np.nonzero(m)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    if mat in ("tile_red", "slate", "shingle_green", "tile_brown"):
        rh, tw = {"tile_red": (4, 5), "slate": (3, 4), "shingle_green": (3, 5), "tile_brown": (5, 3)}[mat]
        for r, y in enumerate(range(y0 + 2, y1 + 1, rh)):
            off = (r % 2) * (tw // 2)
            for x in range(x0, x1 + 1):
                if m[y, x]:
                    sp.rgb[y, x] = cols[1]                      # 줄 아래 그늘
                    if y - 1 >= 0 and m[y - 1, x] and mat != "tile_brown":
                        sp.rgb[y - 1, x] = cols[2]
                if (x + off) % tw == 0:
                    for q in range(1, rh):
                        if y - q >= 0 and m[y - q, x]:
                            sp.rgb[y - q, x] = cols[1] if mat != "tile_brown" else cols[2]
                elif (x + off) % tw == 1 and y - rh + 1 >= 0 and m[y - rh + 1, x]:
                    sp.rgb[y - rh + 1, x] = cols[-2]            # 기와 윗머리 하이라이트
            # 판자·슬레이트는 조각마다 색이 조금 다르다
            if mat in ("slate", "tile_brown", "shingle_green"):
                for x in range(x0 - off, x1 + 1, tw):
                    if rng.random() < 0.3:
                        c = cols[int(rng.integers(2, len(cols) - 1))]
                        for xx in range(x + 1, x + tw):
                            for q in range(1, rh - 1):
                                if 0 <= xx < sp.w and m[y - q, xx]:
                                    sp.rgb[y - q, xx] = c
    elif mat == "thatch":
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if m[y, x] and rng.random() < 0.28:
                    L = int(rng.integers(2, 5))
                    c = cols[int(rng.integers(1, 5))]
                    for q in range(L):
                        if y + q <= y1 and m[y + q, x]:
                            sp.rgb[y + q, x] = c
        for y in range(y0 + 5, y1 + 1, 6):                      # 이엉 층
            for x in range(x0, x1 + 1):
                if m[y, x]:
                    sp.rgb[y, x] = cols[1]
                    if rng.random() < 0.4 and y + 1 <= y1 and m[y + 1, x]:
                        sp.rgb[y + 1, x] = cols[0]
    # 처마 끝선 (가장 아래 2줄) 어둡게, 맨 위 용마루 밝게
    bottom = m & ~np.roll(m, -1, axis=0)
    bottom2 = np.roll(bottom, -1, axis=0) & m
    sp.rgb[bottom] = cols[0]
    sp.rgb[bottom2 & ~bottom] = cols[1]
    # 낡은 지붕: 빠진 기와(어두운 구멍), 이끼
    if worn > 0:
        for i in range(int(worn * 6)):
            x = int(rng.integers(x0 + 3, x1 - 3)); y = int(rng.integers(y0 + 3, y1 - 3))
            hole = sp.rect(x, y, int(rng.integers(2, 4)), 2) & m
            sp.rgb[hole] = cols[0]
        moss = ramp("moss")
        for i in range(int(worn * 10)):
            x = int(rng.integers(x0, x1)); y = int(y1 - rng.integers(1, 6))
            blob = jag(sp.ellipse(x, y, 2.5, 1.5), rng, 0.4) & m
            sp.rgb[blob] = moss[int(rng.integers(0, 3))]


def gable_roof(sp, x0, x1, top, eave, mat, rng, worn, ridge_inset=4):
    """옆으로 누운 박공지붕: 앞 경사면이 크게 보이고 용마루 위로 뒤 경사면이 얇게 보인다."""
    back_h = 4
    front = sp.poly([(x0, eave), (x1, eave), (x1 - ridge_inset, top + back_h), (x0 + ridge_inset, top + back_h)])
    back = sp.poly([(x0 + ridge_inset, top + back_h + 1), (x1 - ridge_inset, top + back_h + 1), (x1 - ridge_inset - 1, top), (x0 + ridge_inset + 1, top)])
    roof_texture(sp, front, mat, rng, worn)
    cols = ramp(ROOF_RAMP[mat])
    sp.blob(back, ROOF_RAMP[mat], bias=0.2, height=0.3, flat_top=True)
    sp.rgb[back] = cols[-2]
    ridge = sp.rect(x0 + ridge_inset, top + back_h - 1, x1 - x0 - 2 * ridge_inset, 2)
    sp.rgb[ridge] = cols[-1]
    sp.n[ridge] = (0, -0.7, 0.7)
    sp.n[front] = (0, 0.25, 0.97)
    sp.n[back] = (0, -0.6, 0.8)
    # 박공 끝 (양옆 삼각면): 지붕 아래 벽이 살짝 보임
    return front | back | ridge


def front_gable_roof(sp, x0, x1, top, eave, mat, rng, worn, gable_h):
    """앞으로 향한 박공: 왼쪽 경사(밝음)·오른쪽 경사(어두움), 가운데 앞에 삼각 박공벽."""
    cx = (x0 + x1) / 2
    whole = sp.rect(x0, top, x1 - x0, eave - top + 1)
    tri = sp.poly([(x0 + 3, eave + 1), (x1 - 3, eave + 1), (cx, eave - gable_h)])
    m = whole & ~tri
    roof_texture(sp, m, mat, rng, worn)
    xx = sp.grid()[0]
    right = m & (xx > cx)
    darker(sp, right, ROOF_RAMP[mat], 1)
    sp.n[m & (xx <= cx)] = (-0.5, -0.2, 0.84)
    sp.n[right] = (0.5, -0.2, 0.84)
    ridge = sp.line_mask([(cx, top), (cx, eave - gable_h)], 2)
    sp.rgb[ridge & m] = ramp(ROOF_RAMP[mat])[-1]
    # 박공 테두리 (판자)
    edge = sp.line_mask([(x0 + 2, eave + 1), (cx, eave - gable_h - 1), (x1 - 2, eave + 1)], 2)
    sp.blob(edge, "timber", bias=0.1, height=0.3, flat_top=True)
    return (m | edge), tri


# ---------------------------------------------------------------- 벽
def wall_texture(sp, m, mat, rng, floors=1, floor_y=None):
    rmp = WALL_RAMP[mat]
    cols = ramp(rmp)
    sp.blob(m, rmp, bias=0.1, height=0.3, flat_top=True)
    sp.n[m] = (0, 0, 1)
    ys, xs = np.nonzero(m)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    if mat == "stone":
        y = y0
        r = 0
        while y <= y1:
            hgt = int(rng.integers(3, 5))
            x = x0 - int(rng.integers(0, 5))
            while x <= x1:
                wd = int(rng.integers(4, 8))
                c = cols[int(rng.integers(2, 5))]
                st = sp.rect(x + 1, y + 1, wd - 1, hgt - 1) & m
                sp.rgb[st] = c
                sp.pixel(x + 1, y + 1, cols[5]) if m[min(y + 1, sp.h - 1), min(max(x + 1, 0), sp.w - 1)] else None
                sp.rgb[sp.rect(x, y, wd, 1) & m] = cols[1]
                sp.rgb[sp.rect(x, y, 1, hgt) & m] = cols[1]
                x += wd
            y += hgt
            r += 1
    elif mat == "brick":
        for r, y in enumerate(range(y0, y1 + 1, 3)):
            sp.rgb[sp.rect(x0, y, x1 - x0 + 1, 1) & m] = cols[0]
            for x in range(x0 + (r % 2) * 3, x1 + 1, 6):
                sp.rgb[sp.rect(x, y, 1, 3) & m] = cols[0]
                if rng.random() < 0.25:
                    sp.rgb[sp.rect(x + 1, y + 1, 5, 2) & m] = cols[int(rng.integers(1, 4))]
    elif mat == "plank":
        for i, x in enumerate(range(x0, x1 + 1, 4)):
            c = cols[2 + (i * 7 % 3 == 0)]
            sp.rgb[sp.rect(x + 1, y0, 3, y1 - y0 + 1) & m] = c
            sp.rgb[sp.rect(x, y0, 1, y1 - y0 + 1) & m] = cols[0]
            for k in range(2):
                ny = int(rng.integers(y0 + 2, y1))
                sp.pixel(x + 2, ny, cols[1]) if m[ny, min(x + 2, sp.w - 1)] else None
    elif mat == "timber":
        tim = "timber"
        beams = sp.rect(x0, y0, 2, y1 - y0 + 1) | sp.rect(x1 - 1, y0, 2, y1 - y0 + 1) | sp.rect(x0, y0, x1 - x0 + 1, 2)
        n_div = max(2, int((x1 - x0) / 16))
        posts = []
        for i in range(1, n_div):
            px = int(x0 + (x1 - x0) * i / n_div)
            posts.append(px)
            beams |= sp.rect(px, y0, 2, y1 - y0 + 1)
        if floor_y is not None:
            beams |= sp.rect(x0, floor_y, x1 - x0 + 1, 2)
        # 대각 버팀대 몇 칸
        edges = [x0] + posts + [x1]
        for i in range(len(edges) - 1):
            if rng.random() < 0.45:
                ya = floor_y if (floor_y is not None and rng.random() < 0.5) else y0
                yb = (floor_y if (floor_y is not None and ya == y0) else y1)
                if i % 2 == 0:
                    beams |= sp.line_mask([(edges[i] + 1, yb), (edges[i + 1], ya + 1)], 1)
                else:
                    beams |= sp.line_mask([(edges[i] + 1, ya + 1), (edges[i + 1], yb)], 1)
        beams &= m
        sp.blob(beams, tim, bias=0.15, height=0.3, flat_top=True)
        # 회반죽 얼룩
        for i in range(int((x1 - x0) * (y1 - y0) / 60)):
            x = int(rng.integers(x0, x1)); y = int(rng.integers(y0, y1))
            if m[y, x] and not beams[y, x]:
                sp.rgb[y, x] = cols[2]


def cracks(sp, m, rng, n, color="S0"):
    ys, xs = np.nonzero(m)
    for i in range(n):
        j = int(rng.integers(0, len(xs)))
        x, y = int(xs[j]), int(ys[j])
        for k in range(int(rng.integers(3, 7))):
            if 0 <= x < sp.w and 0 <= y < sp.h and m[y, x]:
                sp.rgb[y, x] = col(color)
            y += 1; x += int(rng.integers(-1, 2))


def door(sp, x, y_base, w=10, h=16, double=False, arch=False):
    frame = sp.rect(x - 1, y_base - h - 1, w + 2, h + 1)
    sp.blob(frame, "timber", bias=0.1, height=0.3, flat_top=True)
    d = sp.rect(x, y_base - h, w, h)
    if arch:
        d |= sp.ellipse(x + w / 2 - 0.5, y_base - h, w / 2, 3)
        d &= sp.rect(x, 0, w, sp.h)
    sp.blob(d, "tile_brown", bias=-0.05, height=0.3, flat_top=True)
    cols = ramp("tile_brown")
    for xx in range(x + 2, x + w, 3):
        sp.rgb[sp.rect(xx, y_base - h - 3, 1, h + 3) & d] = cols[0]
    if double:
        sp.rgb[sp.rect(x + w // 2, y_base - h - 3, 1, h + 3) & d] = col("O1")
        sp.pixel(x + w // 2 - 2, y_base - h // 2, "L1"); sp.pixel(x + w // 2 + 2, y_base - h // 2, "L1")
    else:
        sp.pixel(x + w - 3, y_base - h // 2, "L1")
    sp.n[d] = (0, 0, 1)
    # 문턱 돌
    step = sp.rect(x - 2, y_base, w + 4, 2)
    sp.blob(step, "stone", bias=0.15, height=0.3, flat_top=True)


def window(sp, x, y, w=8, h=8, shutters=False, box=None, rng=None, lit_frame="timber"):
    sp.blob(sp.rect(x - 1, y - 1, w + 2, h + 2), lit_frame, bias=0.1, height=0.3, flat_top=True)
    g = sp.rect(x, y, w, h)
    sp.flat(g, "N0")
    sp.flat(sp.rect(x, y + h - 2, w, 2), "O1")
    sp.flat(sp.rect(x + w // 2, y, 1, h), "E1")
    sp.flat(sp.rect(x, y + h // 2, w, 1), "E1")
    sp.pixel(x + 1, y + 1, "W1"); sp.pixel(x + 2, y + 1, "N1"); sp.pixel(x + 1, y + 2, "N1")
    if shutters:
        for sx in (x - 4, x + w + 1):
            sh = sp.rect(sx, y - 1, 3, h + 2)
            sp.blob(sh, "shingle_green" if (x // 7) % 2 else "tile_brown", bias=0.05, height=0.3, flat_top=True)
            sp.flat(sp.rect(sx + 1, y + 1, 1, h - 2), "K0")
    if box is not None:
        b = sp.rect(x - 2, y + h + 1, w + 4, 3)
        sp.blob(b, "tile_brown", bias=0.1, height=0.4, flat_top=True)
        fc = FLOWERS[box % 4]
        for xx in range(x - 1, x + w + 2):
            sp.pixel(xx, y + h, "G3" if xx % 2 else "G2")
            if rng is not None and rng.random() < 0.45:
                sp.pixel(xx, y + h - 1 - int(rng.random() < 0.3), fc[int(rng.random() < 0.5)])


def chimney(sp, x, top, h, mat="stone"):
    m = sp.rect(x, top, 7, h)
    wall_texture(sp, m, mat, np.random.default_rng(x))
    cap = sp.rect(x - 1, top, 9, 2)
    sp.blob(cap, "stone", bias=0.2, height=0.3, flat_top=True)
    sp.flat(sp.rect(x + 1, top, 5, 1), "O1")
    return m | cap


def foundation(sp, x0, x1, y):
    m = sp.rect(x0 - 1, y - 3, x1 - x0 + 2, 4)
    wall_texture(sp, m, "stone", np.random.default_rng(int(x0 * 3 + y)))
    sp.n[m] = (0, 0.3, 0.95)


def moss_base(sp, x0, x1, y, rng, n=4):
    moss = ramp("moss")
    for i in range(n):
        x = int(rng.integers(x0, x1))
        b = jag(sp.ellipse(x, y - 1, rng.uniform(2, 4), 1.6), rng, 0.4) & sp.alpha
        sp.rgb[b] = moss[int(rng.integers(0, 3))]


# ---------------------------------------------------------------- 건물 조립
class Bld:
    def __init__(self, W, Hw, Dr, top_pad=12, side=5):
        self.W, self.Hw, self.Dr = W, Hw, Dr
        self.w = W + side * 2
        self.h = top_pad + Dr + Hw + 3
        self.sp = Sprite(self.w, self.h)
        self.x0 = side                          # 벽 왼쪽
        self.x1 = side + W                      # 벽 오른쪽
        self.top = top_pad                      # 지붕 맨 위
        self.eave = top_pad + Dr                # 처마선 (벽 위)
        self.base = self.h - 3                  # 벽 바닥 (발밑)
        self.roof = np.zeros((self.h, self.w), bool)


def make(spec):
    rng, _ = seeded("bld4", spec["name"])
    W, Hw, Dr = spec["W"], spec["Hw"], spec["Dr"]
    b = Bld(W, Hw, Dr)
    sp = b.sp
    worn = spec.get("worn", 0.4)
    # 벽
    wall = sp.rect(b.x0, b.eave - 2, W, b.base - b.eave + 2)
    floor_y = b.eave + (Hw // 2) if spec.get("floors", 1) == 2 else None
    wall_texture(sp, wall, spec["wall"], rng, spec.get("floors", 1), floor_y)
    if spec.get("floors", 1) == 2 and spec["wall"] != "timber":
        sp.blob(sp.rect(b.x0, floor_y, W, 2), "timber", bias=0.1, height=0.3, flat_top=True)
    foundation(sp, b.x0, b.x1, b.base)
    # 처마 그늘
    darker(sp, sp.rect(b.x0, b.eave, W, 3), WALL_RAMP[spec["wall"]], 2)
    darker(sp, sp.rect(b.x0, b.eave, W, 3), "timber", 1)
    cracks(sp, wall, rng, int(worn * 4))
    # 지붕
    sp_roof_before = sp.alpha.copy()
    rx0, rx1 = b.x0 - 4, b.x1 + 4
    if spec.get("gable") == "front":
        gh = spec.get("gable_h", Dr // 2 + 4)
        rm, tri = front_gable_roof(sp, rx0, rx1, b.top, b.eave, spec["roof"], rng, worn, gh)
        # 박공벽은 벽 재질(지붕과 함께 숨지 않음)
        trim = tri & sp.rect(0, 0, sp.w, b.eave + 1)
        wall_texture(sp, trim, "timber" if spec["wall"] in ("timber", "plank") else spec["wall"], rng)
        if spec.get("loft", True):
            window(sp, int((rx0 + rx1) / 2) - 3, b.eave - gh // 2, 6, 6)
        b.roof |= rm
    else:
        b.roof |= gable_roof(sp, rx0, rx1, b.top, b.eave + 1, spec["roof"], rng, worn)
    if spec.get("chimney") is not None:
        cxp = int(b.x0 + W * spec["chimney"])
        b.roof |= chimney(sp, cxp, b.top - 9, Dr * 0.55 + 9, spec.get("chimney_mat", "stone"))
    # 문·창
    for d in spec.get("doors", []):
        door(sp, b.x0 + d[0], b.base - 2, d[1], d[2], double=len(d) > 3 and d[3], arch=spec["wall"] == "stone")
    for i, wdef in enumerate(spec.get("windows", [])):
        x, y = b.x0 + wdef[0], b.eave + wdef[1]
        window(sp, x, y, wdef[2], wdef[3], shutters=len(wdef) > 4 and wdef[4], box=(i + len(spec["name"])) if (len(wdef) > 5 and wdef[5]) else None, rng=rng)
    if spec.get("sign"):
        sx, sy = b.x0 + spec["sign"][0], b.eave + spec["sign"][1]
        sp.blob(sp.rect(sx, sy, 8, 1), "timber", bias=0.1, height=0.2, flat_top=True)
        sp.flat(sp.rect(sx + 1, sy + 1, 1, 2), "O1"); sp.flat(sp.rect(sx + 6, sy + 1, 1, 2), "O1")
        board = sp.rect(sx - 1, sy + 3, 10, 7)
        sp.blob(board, "wood", bias=0.1, height=0.4, flat_top=True)       # 빈 간판 (글씨 없음)
    if spec.get("lean_to"):         # 대장간: 옆 차양 + 열린 작업장
        lx = b.x1
        sp2 = sp.rect(lx - 2, b.eave + 2, 1, 1)
    moss_base(sp, b.x0, b.x1, b.base - 3, rng, int(2 + worn * 6))
    sp.outline("K0")
    # 외곽선 중 지붕에 붙은 것은 지붕 몫
    nb = np.zeros_like(b.roof)
    nb[1:, :] |= b.roof[:-1, :]; nb[:-1, :] |= b.roof[1:, :]; nb[:, 1:] |= b.roof[:, :-1]; nb[:, :-1] |= b.roof[:, 1:]
    outline_px = sp.alpha & np.all(sp.rgb == np.array(col("K0"), np.uint8), axis=-1)
    roof_full = (b.roof | (nb & outline_px & ~wall_region(b))) & sp.alpha
    roof_sp = Sprite(b.w, b.h)
    roof_sp.rgb[:] = sp.rgb; roof_sp.n[:] = sp.n; roof_sp.alpha[:] = roof_full
    body = Sprite(b.w, b.h)
    body.rgb[:] = sp.rgb; body.n[:] = sp.n; body.alpha[:] = sp.alpha & ~roof_full
    return sp, body, roof_sp, b


def wall_region(b):
    m = np.zeros((b.h, b.w), bool)
    m[b.eave + 3:, b.x0 - 1:b.x1 + 1] = True
    return m


# 건물 목록. W 벽 너비, Hw 앞 벽 높이, Dr 지붕 면 깊이(px).
# doors: [x, w, h, double?]  windows: [x, y(처마 기준), w, h, 덧창?, 꽃상자?]
SPECS = [
    # 작은 집 6
    dict(name="small_0", W=48, Hw=26, Dr=26, wall="timber", roof="tile_red", chimney=0.72, doors=[[8, 10, 16]], windows=[[28, 6, 8, 7, True, True]], worn=0.3),
    dict(name="small_1", W=44, Hw=26, Dr=28, wall="stone", roof="thatch", doors=[[26, 10, 16]], windows=[[7, 6, 8, 7, False, True]], worn=0.6),
    dict(name="small_2", W=52, Hw=24, Dr=24, wall="plank", roof="tile_brown", chimney=0.2, doors=[[20, 10, 15]], windows=[[5, 5, 7, 7], [38, 5, 7, 7, False, True]], worn=0.5),
    dict(name="small_3", W=46, Hw=28, Dr=30, wall="timber", roof="slate", gable="front", gable_h=18, doors=[[18, 10, 16]], windows=[[4, 8, 7, 7, True], [35, 8, 7, 7, True]], worn=0.2),
    dict(name="small_4", W=50, Hw=26, Dr=26, wall="brick", roof="shingle_green", chimney=0.8, doors=[[6, 10, 16]], windows=[[24, 6, 8, 7, False, True], [37, 6, 8, 7]], worn=0.4),
    dict(name="small_5", W=44, Hw=26, Dr=28, wall="stone", roof="tile_red", gable="front", gable_h=16, doors=[[17, 10, 16]], windows=[[4, 7, 7, 7, False, True], [33, 7, 7, 7, False, True]], worn=0.7),
    # 2층 집 5
    dict(name="tall_0", W=56, Hw=46, Dr=30, floors=2, wall="timber", roof="slate", chimney=0.18, doors=[[23, 10, 17]], windows=[[6, 5, 8, 8, True], [42, 5, 8, 8, True], [6, 27, 8, 8, False, True], [42, 27, 8, 8, False, True]], worn=0.3),
    dict(name="tall_1", W=60, Hw=44, Dr=32, floors=2, wall="stone", roof="tile_red", gable="front", gable_h=20, chimney=0.82, doors=[[25, 10, 17]], windows=[[8, 6, 8, 8], [44, 6, 8, 8], [26, 6, 8, 8, True, True], [8, 26, 8, 8, False, True], [44, 26, 8, 8]], worn=0.5),
    dict(name="tall_2", W=52, Hw=44, Dr=30, floors=2, wall="brick", roof="tile_brown", chimney=0.75, doors=[[6, 10, 17]], windows=[[22, 5, 8, 8, True, True], [38, 5, 8, 8, True, True], [26, 26, 8, 8], [40, 26, 8, 8]], worn=0.4),
    dict(name="tall_3", W=58, Hw=46, Dr=30, floors=2, wall="timber", roof="thatch", doors=[[38, 10, 17]], windows=[[6, 5, 8, 8, False, True], [24, 5, 8, 8, False, True], [44, 5, 8, 8, False, True], [8, 27, 8, 8, True]], worn=0.6),
    dict(name="tall_4", W=54, Hw=44, Dr=32, floors=2, wall="plank", roof="shingle_green", gable="front", gable_h=20, chimney=0.15, doors=[[22, 10, 17]], windows=[[6, 6, 8, 8, True], [40, 6, 8, 8, True], [6, 26, 8, 8, False, True], [40, 26, 8, 8, False, True]], worn=0.3),
    # 큰 건물: 여관, 대장간, 창고 2
    dict(name="inn", W=104, Hw=48, Dr=36, floors=2, wall="timber", roof="tile_red", chimney=0.1, chimney_mat="brick", doors=[[46, 14, 19, True]],
         windows=[[8, 6, 9, 9, True, True], [30, 6, 9, 9, True, True], [64, 6, 9, 9, True, True], [86, 6, 9, 9, True, True], [10, 28, 10, 9, False, True], [28, 28, 10, 9], [68, 28, 10, 9], [86, 28, 10, 9, False, True]],
         sign=[64, 22], worn=0.3),
    dict(name="smithy", W=80, Hw=32, Dr=30, wall="stone", roof="slate", chimney=0.75, chimney_mat="brick", doors=[[8, 22, 20, True]], windows=[[40, 7, 8, 7], [56, 7, 8, 7]], sign=[36, 4], worn=0.5),
    dict(name="barn_0", W=84, Hw=38, Dr=38, wall="plank", roof="thatch", gable="front", gable_h=26, doors=[[30, 24, 26, True]], windows=[[6, 8, 7, 7], [70, 8, 7, 7]], worn=0.6, loft=True),
    dict(name="barn_1", W=76, Hw=34, Dr=32, wall="plank", roof="tile_brown", doors=[[26, 22, 24, True]], windows=[[6, 6, 8, 7], [60, 6, 8, 7]], worn=0.7),
]


def build():
    n = 0
    rules = []
    for s in SPECS:
        full, body, roof, b = make(s)
        save(body, f"props/bld_{s['name']}")
        save(roof, f"props/bld_{s['name']}_roof")
        save(full, f"props/bld_{s['name']}_full", with_normal=False)     # 미리 보기·시트용
        n += 3
        depth = max(10, int(b.Dr * 0.6))
        rules.append({"match": f"^bld_{s['name']}$", "dir": "props",
                      "collider": {"rect": [b.W, depth]}, "collider_offset": [0, -depth // 2 - 1],
                      "occlude": "roof", "shadow": True, "bottom": 3,
                      "parts": [{"tex": f"props/bld_{s['name']}_roof", "pos": [-b.w // 2, -b.h + 3], "pivot": [0, 0], "anim": "roof"}],
                      "footprint": [b.W, b.Dr + b.Hw]})
    # data/props.json 의 ^bld_ 규칙을 다시 쓴다 (다른 규칙은 그대로)
    path = os.path.join(os.path.dirname(__file__), "..", "..", "data", "props.json")
    d = json.load(open(path, encoding="utf-8"))
    d["rules"] = [r for r in d["rules"] if not r["match"].startswith("^bld_")] + rules
    json.dump(d, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    return n


if __name__ == "__main__":
    print("buildings:", build())

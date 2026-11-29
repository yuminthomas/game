"""4단계 나무·덤불 (docs/ART_STYLE.md 7장).

나무 4종 × 모양 4 × 크기 3 × 색 2~4:
  oak      떡갈나무형: 굵게 비틀린 줄기, 퍼지는 뿌리, 수관 사이로 보이는 가지, 넓은 퍼프 수관
  round    둥근 나무: 콜리플라워처럼 둥근 수관, 짧은 줄기
  pine     침엽수: 층층 삼각, 끝이 처진 잎
  umbrella 우산형: 가는 줄기 + 넓고 납작한 수관, 일부는 덩굴
덤불 5종 × 변형 4 × 색 3: round_s(지나감) round_l(막힘) shrub(지나감) flower(지나감) hedge(막힘)
"""
import math

import numpy as np

from lib import Sprite, jag, save, seeded
from palette import COLORS, ramp

TREE_COLORS = {"oak": ["oak_green", "oak_lime", "oak_teal", "oak_autumn"],
               "round": ["oak_green", "oak_lime", "oak_teal", "oak_autumn"],
               "pine": ["pine", "pine_dark"],
               "umbrella": ["oak_green", "oak_lime", "oak_teal"]}
BARKS = ["bark2", "bark2", "bark_grey", "bark2"]
SIZE = {"s": 0.6, "m": 0.8, "l": 1.0}


# ---------------------------------------------------------------- 공용
def leaf_marks(sp, mask, cols, rng, density=0.10, light_only=False):
    """잎 질감: 2~3px 비스듬한 조각. 빛 받는 쪽은 한 단계 밝게, 반대쪽은 한 단계 어둡게."""
    ys, xs = np.nonzero(mask)
    if len(xs) == 0:
        return
    idx_of = {c: i for i, c in enumerate(cols)}
    n = int(len(xs) * density)
    for j in rng.choice(len(xs), size=n, replace=False):
        x, y = int(xs[j]), int(ys[j])
        nx, ny = sp.n[y, x, 0], sp.n[y, x, 1]
        lit = -nx * 0.6 - ny * 0.8
        cur = tuple(sp.rgb[y, x])
        i = idx_of.get(cur, len(cols) // 2)
        if lit > 0.15:
            ni = min(len(cols) - 1, i + 1)
        elif light_only:
            continue
        else:
            ni = max(0, i - 1)
        c = cols[ni]
        d = 1 if rng.random() < 0.5 else -1
        for k in range(2 + int(rng.random() < 0.4)):
            px, py = x + k * d, y - k
            if 0 <= px < sp.w and 0 <= py < sp.h and mask[py, px]:
                sp.rgb[py, px] = c


def puff(sp, cx, cy, r, rmp, rng, bias=0.0):
    """잎 뭉치 하나: 울퉁불퉁한 원 + 빛 셰이딩 + 오른쪽 아래 가장자리 어둡게 + 잎 조각."""
    m = sp.ellipse(cx, cy, r, r * 0.9)
    # 가장자리 작은 혹 (잎 끝)
    for k in range(int(4 + r)):
        a = rng.random() * math.tau
        m |= sp.ellipse(cx + math.cos(a) * r * 0.95, cy + math.sin(a) * r * 0.85, 1.6, 1.4)
    m = jag(m, rng, 0.25)
    cols = ramp(rmp)
    sp.blob(m, cols, bias=bias, height=1.2, noise=0.0)
    rim = m.copy(); rim[:-1, :] &= ~m[1:, :]
    rim2 = m.copy(); rim2[:, :-1] &= ~m[:, 1:]
    sp.rgb[(rim | rim2) & m] = cols[1]
    leaf_marks(sp, m, cols, rng, 0.12)
    return m


def contact_shade(sp, mask_above, cols, depth=4):
    """수관 바로 아래 줄기·가지에 그늘."""
    pass


def trunk_poly(sp, cx, base, top_y, w_base, w_top, lean, rng, rmp, roots=3):
    pts = [(cx - w_base / 2, base), (cx + w_base / 2, base), (cx + w_top / 2 + lean, top_y), (cx - w_top / 2 + lean, top_y)]
    m = sp.poly(pts)
    # 비틀림: 가운데가 살짝 휜다
    mid = (base + top_y) / 2
    m |= sp.ellipse(cx + lean * 0.5 + rng.normal(0, 0.6), mid, w_top / 2 + 1, (base - top_y) * 0.3)
    # 뿌리: 바닥으로 퍼짐
    for i in range(roots):
        side = -1 if i % 2 == 0 else 1
        L = w_base * (0.9 + 0.6 * rng.random())
        x0 = cx + side * w_base * 0.25
        rp = [(x0, base - 3 - rng.random() * 2), (x0 + side * L, base + rng.random()), (x0 + side * L * 0.4, base + 1)]
        m |= sp.poly(rp)
    cols = ramp(rmp)
    sp.blob(m, cols, bias=0.0, height=1.5)
    # 결 무늬
    ys, xs = np.nonzero(m)
    for x in range(int(xs.min()) + 2, int(xs.max()) - 1, 3):
        y = int(top_y) + 2 + int(rng.integers(0, 4))
        while y < base - 2:
            L = int(rng.integers(3, 8))
            for q in range(L):
                if 0 <= x < sp.w and y + q < sp.h and m[y + q, x]:
                    sp.rgb[y + q, x] = cols[1] if sp.n[y + q, x, 0] > -0.2 else cols[2]
            y += L + int(rng.integers(2, 5))
            x += int(rng.integers(-1, 2)) if rng.random() < 0.3 else 0
    return m


def branch(sp, x0, y0, x1, y1, w, rmp):
    m = sp.line_mask([(x0, y0), (x1, y1)], max(1, int(w)))
    sp.blob(m, ramp(rmp), bias=-0.05, height=0.6)


def canopy(sp, centers, rmp, rng, back_rx, back_ry, bcx, bcy, branches=None, bark=None):
    cols = ramp(rmp)
    back = sp.ellipse(bcx, bcy + back_ry * 0.12, back_rx * 0.82, back_ry * 0.8)
    for (x, y, r) in centers:
        back |= sp.ellipse(x + 1, y + 2, r * 1.1, r * 1.05)
    back = jag(back, rng, 0.35)
    sp.blob(back, cols[:3], bias=-0.1, height=0.8)       # 보라·남색 그림자 덩어리
    if branches:
        for b in branches:
            branch(sp, *b, bark)
    order = sorted(centers, key=lambda c: c[1])           # 뒤(위)부터 그려 앞(아래)이 위에
    for i, (x, y, r) in enumerate(order):
        top = 1.0 - (y - bcy + back_ry) / (2 * back_ry + 1)   # 위쪽일수록 밝게
        puff(sp, x, y, r, rmp, rng, bias=-0.08 + 0.16 * top)
    # 밝은 면 하이라이트 점 (노랑기)
    ys, xs = np.nonzero(sp.alpha & (sp.n[..., 0] < -0.3) & (sp.n[..., 1] < -0.3))
    for j in rng.choice(len(xs), size=min(len(xs), len(xs) // 18 + 1), replace=False) if len(xs) else []:
        if tuple(sp.rgb[ys[j], xs[j]]) in [tuple(c) for c in cols[-3:]]:
            sp.rgb[ys[j], xs[j]] = cols[-1]


def scatter_puffs(rng, cx, cy, rx, ry, n, rmin, rmax):
    pts = []
    for i in range(n):
        a = rng.random() * math.tau
        d = math.sqrt(rng.random())
        pts.append((cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d, rmin + (rmax - rmin) * rng.random()))
    return pts


# ---------------------------------------------------------------- 나무
def oak(shape, size, color, seed):
    k = SIZE[size]
    w, h = int(84 * k) + 6, int(100 * k) + 6
    sp = Sprite(w, h)
    rng, _ = seeded("oak4", shape, size, color, seed)
    rmp = TREE_COLORS["oak"][color]
    bark = BARKS[(shape + color) % 4]
    cx = w / 2
    base = h - 4
    crx, cry = w * (0.44 - 0.02 * (shape % 2)), h * (0.33 + 0.02 * (shape // 2))
    ccx, ccy = cx + (shape - 1.5) * 2 * k, cry + 3
    lean = (shape - 1.5) * 2.5 * k
    trunk_poly(sp, cx, base, ccy + cry * 0.2, 14 * k + 2, 8 * k + 1, lean, rng, bark, roots=4)
    br = []
    for i in range(2 + shape % 3):
        side = -1 if i % 2 == 0 else 1
        br.append((cx + lean * 0.7, ccy + cry * 0.45, ccx + side * crx * (0.45 + 0.25 * rng.random()), ccy + cry * 0.2 * rng.random(), 2 * k + 1))
    puffs = scatter_puffs(rng, ccx, ccy - cry * 0.05, crx * 0.72, cry * 0.62, 9 + shape * 2, 9 * k + 2, 13 * k + 3)
    canopy(sp, puffs, rmp, rng, crx, cry, ccx, ccy, br, bark)
    # 뿌리 주변 풀
    for i in range(4):
        x = int(cx + rng.normal(0, 8 * k)); y = base - int(rng.random() * 2)
        sp.pixel(x, y, "G3"); sp.pixel(x, y - 1, "G4")
    sp.outline("K0")
    return sp


def round_tree(shape, size, color, seed):
    k = SIZE[size]
    w, h = int(70 * k) + 6, int(86 * k) + 6
    sp = Sprite(w, h)
    rng, _ = seeded("round4", shape, size, color, seed)
    rmp = TREE_COLORS["round"][color]
    bark = BARKS[(shape * 3 + color) % 4]
    cx = w / 2
    base = h - 4
    cr = min(w * 0.45, h * 0.38)
    cy = cr + 3
    trunk_poly(sp, cx, base, cy + cr * 0.5, 10 * k + 2, 7 * k + 1, (shape - 1.5) * 1.2, rng, bark, roots=3)
    puffs = scatter_puffs(rng, cx, cy - cr * 0.05, cr * 0.62, cr * 0.6, 8 + shape * 2, 8 * k + 2, 12 * k + 3)
    canopy(sp, puffs, rmp, rng, cr, cr * 0.95, cx, cy)
    if shape == 3:          # 열매가 달린 나무
        ys, xs = np.nonzero(sp.alpha)
        for i in range(10):
            j = rng.integers(0, len(xs))
            if ys[j] < cy + cr * 0.6: sp.pixel(int(xs[j]), int(ys[j]), "P1" if color != 3 else "L2")
    sp.outline("K0")
    return sp


def pine(shape, size, color, seed):
    k = SIZE[size]
    w, h = int(56 * k) + 6, int(104 * k) + 6
    sp = Sprite(w, h)
    rng, _ = seeded("pine4", shape, size, color, seed)
    rmp = TREE_COLORS["pine"][color]
    cols = ramp(rmp)
    cx = w / 2
    base = h - 4
    trunk_poly(sp, cx, base, base - h * 0.2, 7 * k + 2, 5 * k + 1, 0, rng, "bark2", roots=2)
    tiers = 4 + shape % 2 + (1 if size == "l" else 0)
    top, bottom = 3, base - h * 0.13
    for i in range(tiers):
        t0, t1 = i / tiers, (i + 1) / tiers
        y_top = top + (bottom - top) * t0 * 0.82
        y_bot = top + (bottom - top) * (t1 * 0.82 + 0.18)
        half = (w * 0.47) * (0.3 + 0.7 * t1) * (1 - 0.04 * (shape % 3))
        pts = [(cx + rng.normal(0, 0.4), y_top)]
        steps = 9
        for s in range(steps + 1):
            fx = -half + 2 * half * s / steps
            droop = (abs(fx) / half) ** 1.5 * 3
            pts.append((cx + fx, y_bot + droop - (2.5 if s % 2 else 0)))
        m = jag(sp.poly(pts), rng, 0.25)
        sp.blob(m, cols, bias=-0.05 + 0.1 * (1 - t1), height=1.1)
        # 층 아래쪽 그늘
        under = m & ~np.roll(m, -2, axis=0)
        sp.rgb[under] = cols[0]
        leaf_marks(sp, m, cols, rng, 0.1)
    sp.outline("K0")
    return sp


def umbrella(shape, size, color, seed):
    k = SIZE[size]
    w, h = int(78 * k) + 6, int(96 * k) + 6
    sp = Sprite(w, h)
    rng, _ = seeded("umb4", shape, size, color, seed)
    rmp = TREE_COLORS["umbrella"][color]
    cx = w / 2
    base = h - 4
    lean = [-6, 4, 8, -3][shape] * k
    crx, cry = w * 0.46, h * 0.2
    ccx, ccy = cx + lean, cry + 4
    trunk_poly(sp, cx, base, ccy + cry * 0.4, 9 * k + 2, 5 * k + 1, lean, rng, BARKS[shape], roots=4)
    br = [(cx + lean * 0.8, ccy + cry * 0.6, ccx - crx * 0.6, ccy, 2 * k + 1), (cx + lean * 0.8, ccy + cry * 0.6, ccx + crx * 0.6, ccy, 2 * k + 1)]
    puffs = scatter_puffs(rng, ccx, ccy, crx * 0.78, cry * 0.5, 10 + shape, 7 * k + 2, 10 * k + 2)
    canopy(sp, puffs, rmp, rng, crx, cry, ccx, ccy, br, BARKS[shape])
    if shape % 2 == 1:      # 덩굴 (참고 나무 2)
        cols = ramp(rmp)
        for i in range(5 + shape):
            x = int(ccx + rng.uniform(-crx * 0.8, crx * 0.8))
            y = int(ccy + cry * 0.5)
            for j in range(int(rng.uniform(6, 18) * k)):
                yy = y + j
                if yy < base - 2 and 0 <= x < w:
                    sp.rgb[yy, x] = cols[2 + (j % 2)]
                    sp.alpha[yy, x] = True
                if rng.random() < 0.2: x += 1 if rng.random() < 0.5 else -1
    sp.outline("K0")
    return sp


# ---------------------------------------------------------------- 덤불
BUSH_COLORS = ["bush_green", "bush_lime", "bush_teal"]
BUSH_SIZE = {"round_s": (20, 15), "round_l": (32, 24), "shrub": (36, 14), "flower": (24, 18), "hedge": (44, 24)}
FLOWERS = [("P0", "P1"), ("L1", "L2"), ("S4", "S5"), ("V0", "V1")]


def bush(kind, variant, color):
    """반구형 잎 뭉치 덤불. 나무 수관과 같은 퍼프 방식으로 그려 숲과 어울리게 한다."""
    rng, _ = seeded("bush4", kind, variant, color)
    bw, bh = BUSH_SIZE[kind]
    bw += variant * 2
    sp = Sprite(bw + 6, bh + 6)
    rmp = BUSH_COLORS[color]
    cols = ramp(rmp)
    base = bh + 3
    cx = sp.w / 2
    # 반구 위에 퍼프를 얹는다: 아래쪽은 넓게, 위로 갈수록 좁게
    r = {"round_s": 5, "round_l": 7, "shrub": 5, "flower": 5, "hedge": 7}[kind]
    centers = []
    rows = max(1, int((bh - r) / (r * 1.1)) + 1)
    for row in range(rows):
        y = base - r * 0.9 - row * r * 1.05
        shrink = 0.35 if kind == "hedge" else 0.95
        half = (bw / 2 - r) * math.sqrt(max(0.0, 1 - ((row + 0.5) / rows) ** 2 * shrink))
        n = max(1, int(2 * half / (r * 1.3)) + 1)
        for i in range(n):
            x = cx - half + (2 * half * i / (n - 1) if n > 1 else half) + rng.normal(0, 0.8)
            centers.append((x, y + rng.normal(0, 0.6), r * (0.85 + 0.3 * rng.random())))
    back = sp.ellipse(cx, base - 1, bw / 2, bh * 0.95) & sp.rect(0, 0, sp.w, base + 1)
    if kind == "hedge":
        back = sp.ellipse(cx, base - bh * 0.45, bw / 2, bh * 0.55) & sp.rect(0, 0, sp.w, base + 1)
    back = jag(back, rng, 0.3)
    sp.blob(back, cols[:3], bias=-0.1, height=0.6)
    for (x, y, rr) in sorted(centers, key=lambda c: c[1]):
        m = puff(sp, x, y, rr, rmp, rng, bias=0.05 * (base - y) / bh)
    # 아랫단은 그늘
    yy = sp.grid()[1]
    low = sp.alpha & (yy >= base - 2)
    sp.rgb[low] = cols[0]
    sp.alpha[yy > base] = False
    if kind == "flower":
        fc = FLOWERS[variant % 4]
        ys, xs = np.nonzero(sp.alpha & (yy < base - bh * 0.35))
        for j in rng.choice(len(xs), size=min(len(xs), 8 + variant * 2), replace=False):
            sp.pixel(int(xs[j]), int(ys[j]), fc[1])
            sp.pixel(int(xs[j]) + 1, int(ys[j]), fc[0])
            sp.pixel(int(xs[j]), int(ys[j]) + 1, fc[0])
    sp.outline("K0")
    return sp


# ---------------------------------------------------------------- 빌드
TYPES = {"oak": oak, "round": round_tree, "pine": pine, "umbrella": umbrella}


def build():
    n = 0
    for t, fn in TYPES.items():
        for shape in range(4):
            for size in ("s", "m", "l"):
                for ci in range(len(TREE_COLORS[t])):
                    save(fn(shape, size, ci, shape * 7 + ci), f"nature/tree_{t}_{shape}_{size}_{ci}")
                    n += 1
    for kind in BUSH_SIZE:
        for v in range(4):
            for c in range(3):
                save(bush(kind, v, c), f"nature/bush_{kind}_{v}_{c}")
                n += 1
    return n


if __name__ == "__main__":
    print("trees+bushes:", build())

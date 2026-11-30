"""나무 (docs/ART_STYLE.md 4장). '기둥 + 공' 금지: 줄기 → 재귀 가지 → 가지 끝 잎 덩어리 → 아래쪽 그늘에 드러나는 가지.

종류 4 × 변형 6 × 크기 3 × 색 3:
  broad  : 넓게 퍼지는 큰 활엽수 (낮게 갈라져 옆으로 퍼짐, 큰 덩어리)
  tall   : 키 크고 가지가 위로 뻗는 나무 (좁은 각도, 세로로 긴 덩어리)
  willow : 가지가 축 늘어진 버드나무형 (덩어리 아래로 잎 줄기가 드리움)
  old    : 잎이 듬성한 고목 (굵고 비틀린 줄기, 작은 덩어리, 마른 가지 많음)
파일: nature/tree_<종류>_<변형 0~5>_<s|m|l>_<색 0~2>.png, 밑동 가운데가 그림 아래 4px 위.
"""
import math

import numpy as np

from lib import Canvas, col, distance, rng_for, rough_blob, save, stroke, ellipse_mask
from palette import MIX

SIZE = {"s": 0.6, "m": 0.8, "l": 1.0}
TYPES = {
    #  캔버스(w,h), 줄기 높이(키 대비), 굵기, 분기 수, 깊이, 퍼짐 각, 첫 가지 길이(키 대비), 덩어리 반지름(키 대비 %), 덩어리 세로비, 마른 가지 비율
    "broad":  dict(w=112, h=104, trunk=0.22, tw=11, kids=(2, 4), depth=2, spread=1.5, blen=0.26, clump=(17, 26), vy=0.72, dry=0.08),
    "tall":   dict(w=72, h=128, trunk=0.26, tw=9, kids=(2, 3), depth=3, spread=0.6, blen=0.24, clump=(11, 16), vy=1.2, dry=0.1),
    "willow": dict(w=104, h=108, trunk=0.26, tw=10, kids=(3, 4), depth=2, spread=1.3, blen=0.24, clump=(13, 19), vy=0.7, dry=0.04),
    "old":    dict(w=92, h=100, trunk=0.30, tw=13, kids=(2, 3), depth=2, spread=1.2, blen=0.26, clump=(8, 13), vy=0.85, dry=0.4),
}
COLORS = {"broad": ["leaf", "leaf_mint", "leaf_blue"], "tall": ["leaf_deep", "leaf", "leaf_blue"],
          "willow": ["leaf_mint", "leaf", "leaf_deep"], "old": ["leaf", "leaf_deep", "leaf_dusk"]}


def grow(rng, p, ang, length, width, depth, cfg, out_branches, tips):
    """재귀 분기. 가지는 2~3마디로 계단식으로 꺾인다."""
    segs = int(rng.integers(2, 4))
    pts = [p]
    widths = [width]
    a = ang
    x, y = p
    for s in range(segs):
        a += (rng.random() - 0.5) * 0.7
        L = length / segs
        x += math.cos(a) * L
        y += math.sin(a) * L
        pts.append((x, y))
        widths.append(max(0.008, width * (1.0 - 0.35 * (s + 1) / segs)))
    out_branches.append((pts, widths, depth))
    if depth <= 0 or width < 0.012:
        tips.append(((x, y), a, depth))
        return
    k = int(rng.integers(cfg["kids"][0], cfg["kids"][1] + 1))
    if depth == 1: k = max(1, k - 1)
    base = a
    for i in range(k):
        off = (i - (k - 1) / 2) / max(1, (k - 1) / 2) if k > 1 else 0.0
        na = base + off * cfg["spread"] * 0.5 + (rng.random() - 0.5) * 0.5
        # 위로 향하도록 살짝 끌어당김 (버드나무는 옆으로)
        up = -math.pi / 2
        pull = 0.15 if cfg is not TYPES["willow"] else 0.02
        na += (up - na) * pull
        nl = length * (0.62 + rng.random() * 0.22)
        grow(rng, (x, y), na, nl, width * (0.58 + rng.random() * 0.12), depth - 1, cfg, out_branches, tips)


def skeleton(kind, rng, cfg):
    """추상 좌표(밑동 (0,0), 위가 음수)에서 줄기·가지·잎 덩어리를 만든다. 나중에 캔버스에 맞춰 늘이고 줄인다."""
    lean = (rng.random() - 0.5) * (0.35 if kind != "old" else 0.6)
    th = cfg["trunk"] * (0.9 + rng.random() * 0.25)
    tw = 0.10 * cfg["tw"] / 11.0
    tpts, tws = [], []
    n = 5
    bend_a = (rng.random() - 0.5) * 0.08
    for i in range(n + 1):
        t = i / n
        tpts.append((lean * th * t + math.sin(t * math.pi) * bend_a, -th * t))
        tws.append(tw * (1.0 - 0.45 * t) * (1.25 if i == 0 else 1.0))
    branches, tips = [], []
    grow(rng, tpts[-1], -math.pi / 2 + lean, cfg["blen"] * (0.9 + rng.random() * 0.2), tw * 0.72, cfg["depth"], cfg, branches, tips)
    if kind in ("broad", "old") and rng.random() < 0.8:
        i = int(rng.integers(2, 4))
        side = -1 if rng.random() < 0.5 else 1
        grow(rng, tpts[i], -math.pi / 2 + side * (0.9 + rng.random() * 0.3), cfg["blen"] * 0.6, tw * 0.45, 1, cfg, branches, tips)
    clumps, dry = [], []
    r0, r1 = cfg["clump"]
    for (p, a, d) in tips:
        if rng.random() < cfg["dry"]:
            dry.append((p, a)); continue
        r = (r0 + rng.random() * (r1 - r0)) / 100.0
        for j in range(int(rng.integers(1, 4))):
            rr = r * (1.0 if j == 0 else 0.55 + rng.random() * 0.3)
            ox = (rng.random() - 0.5) * r * 1.4 if j else 0
            oy = (rng.random() - 0.7) * r * 0.9 if j else -r * 0.3
            clumps.append([p[0] + ox, p[1] + oy, rr, rr * cfg["vy"] * (0.85 + rng.random() * 0.3)])
    return dict(tpts=tpts, tws=tws, branches=branches, clumps=clumps, dry=dry, tw=tw, th=th)


def make(kind, var, size, ci):
    cfg = TYPES[kind]
    k = SIZE[size]
    W, H = int(cfg["w"] * k) + 8, int(cfg["h"] * k) + 8
    cv = Canvas(W, H)
    rng = rng_for("tree6", kind, var, size, ci)
    leaf = MIX[COLORS[kind][ci]]
    bark = ["D0", "V0", "V1"]
    sk = skeleton(kind, rng, cfg)
    # ---------- 캔버스에 맞추기: 밑동은 아래 가운데, 가장 넓은 쪽이 캔버스를 채우게
    xs = [c[0] - c[2] for c in sk["clumps"]] + [c[0] + c[2] for c in sk["clumps"]] + [p[0] for b in sk["branches"] for p in b[0]]
    ys = [c[1] - c[3] for c in sk["clumps"]] + [p[1] for b in sk["branches"] for p in b[0]]
    minx, maxx, miny = min(xs + [-0.05]), max(xs + [0.05]), min(ys + [-0.3])
    base_y = H - 5
    sc = min((H - 10) / -miny, (W - 8) / max(1e-3, 2 * max(-minx, maxx)))
    cx = W / 2 - (minx + maxx) / 2 * sc * 0.3
    T = lambda p: (cx + p[0] * sc, base_y + p[1] * sc)
    tpts = [T(p) for p in sk["tpts"]]
    tws = [max(2.0, w * sc) for w in sk["tws"]]
    tw = tws[0]
    th = base_y - tpts[-1][1]

    # ---------- 1. 줄기 + 뿌리
    trunk = stroke(W, H, tpts, tws)
    roots = np.zeros_like(trunk)
    for r in range(int(rng.integers(2, 5))):
        side = -1 if r % 2 == 0 else 1
        rl = (4 + rng.random() * 6) * k + tw * 0.4
        sx = tpts[0][0] + side * tw * (0.15 + rng.random() * 0.25)
        pts = [(sx, base_y - 2 - rng.random() * 2), (sx + side * rl * 0.55, base_y + 0.5), (sx + side * rl, base_y + 1.5 + rng.random())]
        roots |= stroke(W, H, pts, [tw * 0.45, tw * 0.25, 1.0])
    # ---------- 2. 가지
    branches = [([T(p) for p in pts], [max(1.0, w * sc) for w in ws], d) for pts, ws, d in sk["branches"]]
    bmask = np.zeros((H, W), bool)
    for pts, ws, d in branches:
        bmask |= stroke(W, H, pts, ws)
    # ---------- 3. 잎 덩어리
    clumps = sorted([(T(c[:2])[0], T(c[:2])[1], c[2] * sc, c[3] * sc) for c in sk["clumps"]], key=lambda c: c[1])
    canopy = np.zeros((H, W), bool)
    cmasks = []
    for (x, y, rx, ry) in clumps:
        big = rx > 6
        m = rough_blob(W, H, x, y, rx, ry, rng, wobble=0.25, step=2, bite=0.25 if big else 0.0, scatter=0.03 if big else 0.0, flat_bottom=0.3)
        cmasks.append(m)
        canopy |= m
    dry_tips = [(T(p), a) for p, a in sk["dry"]]

    # ---------- 칠하기
    wood = trunk | roots
    cv.shade_flat(wood, bark, bias=-0.05, step=1, base_h=0.6, bulge=3, top_light=0.0)
    # 왼쪽 밝은 면 1px 선, 껍질 줄, 옹이, 아래쪽 이끼
    left = wood & ~np.roll(wood, 1, axis=1)
    cv.rgb[left & trunk] = col("E2")
    ys_, xs_ = np.nonzero(trunk)
    for i in range(int(2 + tw * 0.6)):
        j = rng.integers(0, len(ys_))
        x, y = xs_[j], ys_[j]
        for q in range(int(rng.integers(2, 5))):
            if trunk[min(H - 1, y + q), x] and not left[min(H - 1, y + q), x]: cv.px(x, y + q, "D0", 0.6)
    yy, xx = np.mgrid[0:H, 0:W]
    moss = trunk & (yy > base_y - th * 0.4) & (rng.random((H, W)) < 0.3) & ~left
    cv.rgb[moss & (xx < tpts[0][0])] = col("T1")
    cv.shade_flat(bmask & ~wood, bark, bias=-0.1, step=1, base_h=1.4, bulge=2, top_light=0.0)

    for m in cmasks:
        cv.shade_flat(m, leaf, bias=-0.04 + rng.random() * 0.06, step=2, base_h=2.0, bulge=7, top_light=0.55)
        under = m & np.roll(~m, -2, axis=0) & (distance(m) <= 2)
        cv.rgb[under] = col(leaf[0])

    cys = np.nonzero(canopy)[0]
    if len(cys):
        ctop, cbot = cys.min(), cys.max()
        low = canopy & (yy > ctop + (cbot - ctop) * 0.6)
        near_b = np.zeros_like(canopy)
        for pts, ws, d in branches:
            near_b |= stroke(W, H, pts, [w + 4 * k for w in ws])
        shade = canopy & (low | near_b) & (yy > ctop + (cbot - ctop) * 0.4)
        cv.rgb[shade] = col(leaf[0])
        vis_b = bmask & shade
        cv.rgb[vis_b] = col(bark[0])
        ring = (np.roll(vis_b, 1, 0) | np.roll(vis_b, -1, 1)) & shade & ~vis_b & (rng.random((H, W)) < 0.35)
        cv.rgb[ring] = col("D0")

    for (p, a) in dry_tips:
        L = (5 + rng.random() * 8) * k
        pts = [p, (p[0] + math.cos(a) * L * 0.6, p[1] + math.sin(a) * L * 0.6), (p[0] + math.cos(a + 0.4) * L, p[1] + math.sin(a + 0.4) * L)]
        cv.fill(stroke(W, H, pts, [1.5, 1.0, 1.0]), bark[1], 1.5)
    top_edge = canopy & ~np.roll(canopy, 1, axis=0)
    ys_, xs_ = np.nonzero(top_edge)
    for j in rng.permutation(len(ys_))[: max(2, len(ys_) // 9)]:
        cv.px(xs_[j], ys_[j] + 1, leaf[-1], 2.5)
    for j in rng.permutation(len(ys_))[: max(1, len(ys_) // 25)]:
        cv.px(xs_[j], ys_[j] - 1, leaf[-2], 2.5)
        cv.px(xs_[j] + 1, ys_[j] - 2, leaf[-2], 2.5)

    if kind == "willow":
        for (x, y, rx, ry) in clumps:
            for s_ in range(int(rng.integers(2, 5))):
                sx = x + (rng.random() - 0.5) * rx * 1.4
                sy = y + ry * 0.4
                L = (10 + rng.random() * 18) * k
                pts = [(sx, sy)]
                for q in range(3):
                    sx += (rng.random() - 0.5) * 2
                    sy += L / 3
                    pts.append((sx, sy))
                sm = stroke(W, H, pts, [2.4, 2.0, 1.6, 1.0]) & ~canopy
                cv.fill(sm, leaf[1], 1.6)
                cv.rgb[sm & ~np.roll(sm, -1, axis=1)] = col(leaf[0])

    if var == 5:
        for j in range(int(3 + 4 * k)):
            pts, ws, d = branches[rng.integers(0, len(branches))]
            x, y = pts[-1]
            x, y = int(x + (rng.random() - 0.5) * 6), int(y + (rng.random() - 0.5) * 6)
            for dx, dy, c in [(0, -1, "B5"), (0, 0, "B4"), (-1, 0, "B3"), (1, 0, "B4"), (0, 1, "B2")]:
                cv.px(x + dx, y + dy, c, 2.6)
    if var == 4:
        ys_, xs_ = np.nonzero(canopy)
        for j in rng.permutation(len(ys_))[: int(6 + 8 * k)]:
            if rng.random() < 0.6:
                cv.px(xs_[j], ys_[j], "P3", 2.6); cv.px(xs_[j] + 1, ys_[j], "P2", 2.6)
    cv.outline_bottom(bark[0], wood)
    return cv


def build(only=None):
    n = 0
    for kind in TYPES:
        if only and kind not in only: continue
        for var in range(6):
            for size in ("s", "m", "l"):
                for ci in range(3):
                    save(make(kind, var, size, ci), f"nature/tree_{kind}_{var}_{size}_{ci}")
                    n += 1
    return n


if __name__ == "__main__":
    import sys
    print("trees:", build(sys.argv[1:] or None))

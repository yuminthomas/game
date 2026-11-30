"""나무 (docs/ART_STYLE.md 4장, 원칙 0: 모든 선은 수평·수직).

구조: 계단처럼 좁아지는 줄기 → ㄱ·ㄴ자로 꺾이는 재귀 가지 → 가지 끝마다 각진 잎 덩어리(직각 계단 윤곽)
      → 덩어리 아래 그늘에 드러나는 짙은 가지 → 위쪽 직사각형 하이라이트, 마른 가지, 꽃·결정.
종류 4 × 변형 6 × 크기 3 × 색 3:
  broad  : 넓게 퍼지는 큰 활엽수
  tall   : 키 크고 가지가 위로 뻗는 나무
  willow : 버드나무형 (늘어진 가지 = 수직 막대 다발)
  old    : 잎이 듬성한 고목 (굵고 꺾인 줄기, 마른 가지 많음)
파일: nature/tree_<종류>_<변형 0~5>_<s|m|l>_<색 0~2>.png, 밑동 가운데가 그림 아래 4px 위.
변형 4 = 빛나는 분홍 꽃, 변형 5 = 청백 결정.
"""
import numpy as np

from lib import (Canvas, band_tones, clean_zigzag, col, ortho_blob, paint_index, rect_stroke, rng_for, runs, save)
from palette import MIX

SIZE = {"s": 0.6, "m": 0.8, "l": 1.0}
TYPES = {
    #  캔버스, 줄기 높이(캔버스 높이 대비), 밑동 굵기, 분기 수, 깊이, 가지 수평 뻗음(캔버스 폭 대비), 가지 수직(높이 대비), 덩어리 폭·높이(px, l 기준), 마른 가지 비율
    "broad":  dict(w=120, h=100, trunk=0.2, tw=12, kids=(2, 3), depth=2, reach=0.2, rise=0.11, clump=((32, 48), (24, 36)), dry=0.08, mid=0.7),
    "tall":   dict(w=84, h=128, trunk=0.18, tw=10, kids=(2, 2), depth=3, reach=0.14, rise=0.15, clump=((20, 30), (18, 28)), dry=0.12, mid=1.6),
    "willow": dict(w=108, h=108, trunk=0.26, tw=11, kids=(2, 3), depth=2, reach=0.19, rise=0.09, clump=((28, 40), (18, 26)), dry=0.05, mid=0.6),
    "old":    dict(w=96, h=96, trunk=0.3, tw=14, kids=(2, 3), depth=2, reach=0.2, rise=0.12, clump=((16, 24), (12, 18)), dry=0.45, mid=0.3),
}
COLORS = {"broad": ["leaf", "leaf_mint", "leaf_blue"], "tall": ["leaf_deep", "leaf", "leaf_blue"],
          "willow": ["leaf_mint", "leaf", "leaf_deep"], "old": ["leaf", "leaf_deep", "leaf_dusk"]}
BARK = ["D0", "V0", "V1", "E2"]       # 어두운 면 → 밝은 면 (+ 왼쪽 밝은 줄)


def trunk_rects(rng, cx, base_y, height, w0, lean):
    """계단처럼 좁아지는 줄기: 구간마다 폭이 1~2px 줄고, 기울기는 구간마다 1~2px 옆으로 옮김."""
    rects = []
    y = base_y
    x = cx
    w = w0
    for L in runs(rng, int(height), 4, 9):
        rects.append((int(round(x - w / 2)), int(y - L), int(w), int(L)))
        y -= L
        w = max(3, w - int(rng.integers(1, 3)))
        if rng.random() < 0.55: x += lean * int(rng.integers(1, 3))
    return rects, (x, y, w)


def branch(rng, x, y, w, dirx, depth, cfg, W, H, segs, tips):
    """ㄱ·ㄴ자 가지: 위로 a → 옆으로 b (또는 옆 → 위). 끝에서 다시 갈라진다."""
    reach = cfg["reach"] * W * (0.6 + rng.random() * 0.6) * (0.75 ** (cfg["depth"] - depth))
    rise = cfg["rise"] * H * (0.6 + rng.random() * 0.6) * (0.8 ** (cfg["depth"] - depth))
    if cfg is TYPES["tall"]: reach *= 0.6; rise *= 1.4
    nx = int(round(x + dirx * reach))
    ny = int(round(y - rise))
    nx = max(6, min(W - 6, nx)); ny = max(10, ny)
    if rng.random() < 0.6:
        path = [(x, y, x, ny), (x, ny, nx, ny)]               # ㄱ: 위로 → 옆으로
    else:
        mid = int(round(x + dirx * reach * 0.5))
        path = [(x, y, mid, y), (mid, y, mid, ny), (mid, ny, nx, ny)]   # 옆 → 위 → 옆
    for p in path:
        segs.append((p, max(1, w)))
    if depth <= 1 or w <= 2:
        tips.append((nx, ny, w))
        return
    k = int(rng.integers(cfg["kids"][0], cfg["kids"][1] + 1))
    dirs = [-1, 1] if k == 2 else [-1, 0, 1]
    if k == 2 and rng.random() < 0.3: dirs = [dirx, -dirx * 0.3]
    for d in dirs:
        branch(rng, nx, ny, max(1, w - int(rng.integers(1, 3))), d if d != 0 else 0.25 * dirx, depth - 1, cfg, W, H, segs, tips)


def make(kind, var, size, ci):
    cfg = TYPES[kind]
    k = SIZE[size]
    W, H = int(cfg["w"] * k) + 8, int(cfg["h"] * k) + 8
    cv = Canvas(W, H)
    rng = rng_for("tree7", kind, var, size, ci)
    leaf = MIX[COLORS[kind][ci]]
    base_y = H - 5
    cx = W // 2 + int(rng.integers(-3, 4))
    lean = int(rng.choice([-1, 0, 1])) if kind != "old" else int(rng.choice([-1, 1]))
    tw = max(4, int(cfg["tw"] * k * (0.9 + rng.random() * 0.25)))

    # ---------- 1. 줄기 + 뿌리
    trects, (fx, fy, fw) = trunk_rects(rng, cx, base_y, H * cfg["trunk"] * (0.9 + rng.random() * 0.2), tw, lean)
    trunk = np.zeros((H, W), bool)
    for (x, y, w, h) in trects:
        trunk[max(0, y):y + h, max(0, x):x + w] = True
    roots = np.zeros((H, W), bool)
    for side in (-1, 1):
        for r in range(int(rng.integers(1, 3))):
            L = int(rng.integers(3, 8 + int(tw * 0.4)))
            ry = base_y - 1 - r * int(rng.integers(1, 3))
            x0 = cx + side * (tw // 2)
            xa, xb = (x0 - L, x0) if side < 0 else (x0, x0 + L)
            roots[ry:ry + 2, max(0, xa):min(W, xb)] = True                         # 수평으로 뻗고
            xe = xa if side < 0 else xb - 1
            roots[ry:min(H, ry + 2 + int(rng.integers(1, 3))), max(0, xe):xe + 1 + (r == 0)] = True  # 직각으로 꺾여 박힘
    # ---------- 2. 가지 (재귀, ㄱ·ㄴ자)
    segs, tips = [], []
    fx, fy = int(round(fx)), int(round(fy))
    first = [-1, 1] if rng.random() < 0.5 else [1, -1]
    for d in first[: int(rng.integers(2, 3))]:
        branch(rng, fx, fy + 2, max(2, fw - 1), d, cfg["depth"], cfg, W, H, segs, tips)
    if kind in ("broad", "tall") and rng.random() < 0.7:          # 가운데로 곧게 오르는 가지
        branch(rng, fx, fy + 2, max(2, fw - 2), 0.2 * first[0], cfg["depth"], cfg, W, H, segs, tips)
    if kind in ("broad", "old") and len(trects) > 3 and rng.random() < 0.8:   # 줄기 중간의 낮은 가지
        x, y, w, h = trects[len(trects) // 2]
        branch(rng, x + (w if first[0] > 0 else 0), y + h // 2, 2, first[0], 1, cfg, W, H, segs, tips)
    bmask = rect_stroke(W, H, [s[0] for s in segs], [s[1] for s in segs])

    # ---------- 3. 잎 덩어리 (가지 끝마다 1~3개, 크기 제각각)
    (cw0, cw1), (ch0, ch1) = cfg["clump"]
    clumps = []
    dry = []
    for (x, y, w) in tips:
        if rng.random() < cfg["dry"]:
            dry.append((x, y)); continue
        for j in range(int(rng.integers(1, 4))):
            s = 1.0 if j == 0 else 0.5 + rng.random() * 0.3
            cw = int((cw0 + rng.random() * (cw1 - cw0)) * k * s)
            chh = int((ch0 + rng.random() * (ch1 - ch0)) * k * s)
            ox = int(rng.integers(-cw // 2, cw // 2 + 1)) if j else int(rng.integers(-cw // 5, cw // 5 + 1))
            oy = int(rng.integers(-chh // 2, chh // 3 + 1)) if j else -int(chh * 0.35)
            x0 = max(1, x + ox - cw // 2); y0 = max(1, y + oy - chh // 2)
            x1 = min(W - 1, x0 + cw); y1 = min(H - 8, y0 + chh)
            if x1 - x0 > 5 and y1 - y0 > 4:
                clumps.append((x0, y0, x1, y1))
    # 가지 중간 마디에도 덩어리 (잎이 가지를 따라 붙음, 수관이 한 덩어리가 아니게)
    for (seg, w) in segs:
        if rng.random() < cfg["mid"] * 0.5:
            x, y = seg[2], seg[3]
            cw = int((cw0 + rng.random() * (cw1 - cw0)) * k * (0.45 + rng.random() * 0.25))
            chh = int((ch0 + rng.random() * (ch1 - ch0)) * k * (0.45 + rng.random() * 0.25))
            x0 = max(1, x - cw // 2); y0 = max(1, y - chh // 2 - 2)
            x1 = min(W - 1, x0 + cw); y1 = min(H - 8, y0 + chh)
            if x1 - x0 > 5 and y1 - y0 > 4 and y1 < H * (0.8 if kind == "tall" else 0.75): clumps.append((x0, y0, x1, y1))
    clumps.sort(key=lambda c: c[1])                  # 뒤(위)부터 → 앞(아래)이 위에 그려짐
    canopy = np.zeros((H, W), bool)
    cmasks = []
    for (x0, y0, x1, y1) in clumps:
        big = (x1 - x0) > 12
        m = ortho_blob(W, H, x0, y0, x1, y1, rng, lo=2 if not big else 3, hi=5 if not big else 8,
                       tips=0.035 if big else 0.0, notches=0.5 if big else 0.0, flat_bottom=0.3)
        cmasks.append(m)
        canopy |= m

    # ---------- 칠하기: 뿌리·줄기 (세로로 나뉜 밝은 면·어두운 면)
    wood = trunk | roots
    cv.fill(wood, BARK[1], 0.6)
    for (x, y, w, h) in trects:
        dark_w = max(1, w // 3)
        cv.rgb[max(0, y):y + h, x + w - dark_w:x + w][wood[max(0, y):y + h, x + w - dark_w:x + w]] = col(BARK[0])
        cv.rgb[max(0, y):y + h, x:x + 1][wood[max(0, y):y + h, x:x + 1]] = col(BARK[3])   # 왼쪽 밝은 줄
    cv.rgb[roots & ~trunk] = col(BARK[0])
    # 옹이·껍질·이끼: 직사각형 조각
    for (x, y, w, h) in trects:
        if h > 5 and w > 4 and rng.random() < 0.5:
            ky = y + int(rng.integers(1, h - 2)); kx = x + int(rng.integers(1, max(2, w - 3)))
            cv.rgb[ky:ky + 2, kx:kx + 2] = col("D0")
        if rng.random() < 0.35:
            sy = y + int(rng.integers(0, max(1, h - 3))); sx = x + 1 + int(rng.integers(0, max(1, w - 3)))
            cv.rgb[sy:sy + int(rng.integers(2, 4)), sx:sx + 1] = col(BARK[0])
    lowest = trects[0]
    if rng.random() < 0.8:
        mx, my = lowest[0] + 1, lowest[1] + int(rng.integers(1, max(2, lowest[3] - 2)))
        cv.rgb[my:my + 2, mx:mx + int(rng.integers(2, 4))] = col("T2")
    cv.fill(bmask & ~wood, BARK[1], 1.4)
    edge_r = bmask & ~np.roll(bmask, -1, axis=1)
    cv.rgb[edge_r & ~wood] = col(BARK[0])

    # ---------- 잎 덩어리: 수평 경계 명암 3단계 + 덩어리 아래 가장자리 어둡게
    for m in cmasks:
        idx = band_tones(m, 3, rng, lo=5, hi=12, top_frac=0.14, bot_frac=0.22, jitter=0.6)
        paint_index(cv, m, idx, leaf[1:], 2.0)
        p = np.pad(m, 1)
        bottom = m & ~p[2:, 1:-1]
        bottom2 = m & ~np.pad(m, ((0, 2), (0, 0)))[2:, :]
        cv.rgb[bottom | bottom2] = col(leaf[0])
    # 아래쪽 그늘: 수관 아래 1/3 + 가지 둘레 → 가장 어두운 잎색, 그 위로 짙은 가지가 드러남
    yy = np.mgrid[0:H, 0:W][0]
    cys = np.nonzero(canopy)[0]
    if len(cys):
        ctop, cbot = cys.min(), cys.max()
        near = rect_stroke(W, H, [s[0] for s in segs], [s[1] + int(4 * k) for s in segs])
        shade = canopy & ((yy > ctop + (cbot - ctop) * 0.62) | (near & (yy > ctop + (cbot - ctop) * 0.35)))
        shade = clean_zigzag(shade)
        cv.rgb[shade] = col(leaf[0])
        vis = bmask & shade
        cv.rgb[vis] = col(BARK[0])
    # 마른 가지: 잎 밖으로 삐져나온 ㄱ자 가는 가지
    for (x, y) in dry:
        a, b = int(rng.integers(3, 8)), int(rng.integers(2, 6))
        d = 1 if rng.random() < 0.5 else -1
        m = rect_stroke(W, H, [(x, y, x, y - a), (x, y - a, x + d * b, y - a)], 1)
        cv.fill(m, BARK[1], 1.5)
    # 위쪽 직사각형 하이라이트 (몇 개만), 튀어나온 잎
    p = np.pad(canopy, 1)
    top_edge = canopy & ~p[:-2, 1:-1]
    ys, xs = np.nonzero(top_edge)
    for j in rng.permutation(len(ys))[: max(2, len(ys) // 20)]:
        w_ = int(rng.integers(2, 4))
        cv.rgb[ys[j] + 1:ys[j] + 2, xs[j]:xs[j] + w_] = col(leaf[-1])
    # 버드나무: 덩어리 아래로 드리운 수직 막대 다발 (끝만 한 칸 옆으로)
    if kind == "willow":
        for (x0, y0, x1, y1) in clumps:
            cols_ = list(range(x0 + 1, max(x0 + 2, x1 - 1), 3))
            rng.shuffle(cols_)
            for sx in cols_[: int(rng.integers(2, 6))]:
                sy = y1 - 2
                L = int((8 + rng.random() * 16) * k)
                ww = 2 if rng.random() < 0.5 else 1
                strand = np.zeros((H, W), bool)
                strand[sy:min(H - 6, sy + L), sx:sx + ww] = True
                hook = sx + (ww if rng.random() < 0.5 else -1)
                if sy + L < H - 6: strand[sy + L - 1:sy + L, max(0, hook):hook + 1] = True
                strand &= ~canopy
                cv.fill(strand, leaf[2], 1.6)
                cv.rgb[strand & ~np.roll(strand, -1, axis=1)] = col(leaf[1])
    # 변형 4: 빛나는 분홍 꽃 (2×1), 변형 5: 청백 결정 (각진 기둥)
    if var == 4:
        ys, xs = np.nonzero(canopy & ~shade if len(cys) else canopy)
        for j in rng.permutation(len(ys))[: int(5 + 7 * k)]:
            cv.rgb[ys[j], xs[j]:xs[j] + 2] = col("P3")
            cv.rgb[ys[j] + 1, xs[j]:xs[j] + 1] = col("P2")
    if var == 5:
        for j in range(int(3 + 3 * k)):
            (x0, y0, x1, y1), wseg = segs[rng.integers(0, len(segs))]
            x, y = (x0 + x1) // 2, (y0 + y1) // 2 - 2
            for (xx, ya, yb, c) in ((x, y - 2, y + 1, "B5"), (x + 1, y - 1, y + 2, "B3")):
                m = np.zeros((H, W), bool); m[max(0, ya):yb, xx:xx + 1] = True
                cv.fill(m, c, 2.6)
    cv.alpha &= True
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

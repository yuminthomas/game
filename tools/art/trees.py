"""나무 — 7단계 '상자 세계' (기준: docs/reference/trees/tree_target.png, docs/ART_STYLE.md 4장).

나무 하나 = 상자 목록(x, y, 가로, 세로, 윗면 높이) + 가지 경로(직각 꺾임 점 목록) + 줄기.
원·곡선·노이즈 없음. 면마다 한 색, 질감 없음.

종류 (kind)
  target : 기준 이미지형 — 가늘고 긴 줄기, 위쪽 상자 덩어리, 잎 아래로 길게 드러나는 직각 가지 (가장 많이 배치)
  broad  : 넓은 나무 — 상자를 옆으로 넓게, 줄기 짧게, 가지는 옆으로 길게
  tall   : 키 큰 나무 — 상자를 위로 2~3층
  old    : 고목 — 상자 1~2개, 잎 없는 직각 가지가 많이 드러남
파일: nature/tree_<kind>_<변형 0~5>_<s|m|l>_<색 0~2>.png (+ _n 노멀맵)
  변형 4 = 분홍 결정 상자 하나, 변형 5 = 청백 결정 상자 하나 (발광)
그림자: nature/tree_shadows.json — 파일 이름 → 바닥 그림자 직사각형 [x, y, w, h] (발밑 기준, 게임이 짙은 남색 35% 로 그림)
밑동 가운데 = 그림 아래 3px 위 (props.json bottom 3).
"""
import json
import os

from lib import Canvas, N_FRONT, box, face, rng_for, save, OUT_ROOT

KINDS = ["target", "broad", "tall", "old"]
SIZES = {"s": 0.6, "m": 0.8, "l": 1.0}
# (윗면, 앞면, 옆면) — 탁한 초록 / 청록 / 짙은 녹청 (ART_STYLE 2장 G·M)
COLORS = [("G3", "M3", "M1"), ("G2", "M3", "M1"), ("G1", "M2", "M0")]
BARK_LIGHT, BARK = "M4", "M2"
# 종류별 기본 크기 (큰 나무 기준 캔버스) · 잎 덩어리 높이 비율 · 상자 수
SPEC = {
    "target": dict(W=80, H=104, canopy=0.5, n=(4, 6), big=0.46),
    "broad": dict(W=100, H=84, canopy=0.48, n=(5, 7), big=0.28),
    "tall": dict(W=64, H=124, canopy=0.56, n=(3, 5), big=0.5),
    "old": dict(W=56, H=88, canopy=0.3, n=(1, 2), big=0.34),
}
TRUNK_W = {"s": 2, "m": 3, "l": 4}
BRANCH_W = {"s": 1, "m": 2, "l": 2}


def R(cv, x, y, w, h, c):
    face(cv, x, y, w, h, c, N_FRONT, 0.8)


def layout(kind, rng, W, cb, k):
    """잎 상자 목록 [(x, y, w, h)]. 기준 이미지 배치를 따른다: 가운데 큰 정육면체, 그 위로 솟은 작은 상자,
    왼쪽에 계단처럼 두 단으로 내려오는 상자, 오른쪽 아래로 처진 상자. 상자마다 높이를 어긋나게 해 앞면이 따로 보인다."""
    sp = SPEC[kind]
    n = int(rng.integers(sp["n"][0], sp["n"][1] + 1))
    cx = W // 2 + int(rng.integers(-2, 3))
    big = max(6, int(W * sp["big"] * rng.uniform(0.92, 1.08)))
    flat = 0.7 if kind == "broad" else 0.95                 # 세로/가로 (정육면체 ≈ 0.95)
    boxes = []

    def add(x, y, w, h=None):
        h = int(w * flat) if h is None else h
        x = max(1, min(W - w - 2, int(x)))
        boxes.append((x, max(1, int(y)), int(w), int(h)))

    if kind == "old":
        add(cx - big // 2 + int(rng.integers(-5, 6)), 2, big)
        if n > 1:
            w = int(big * 0.6)
            add(cx + (big // 3 if rng.random() < 0.5 else -big // 3 - w), 2 + big // 3 + int(rng.integers(0, 4)), w)
        return boxes
    if kind == "tall":
        layers = 3 if n >= 6 else 2
        y = cb
        w = big
        for L in range(layers):
            h = int(w * flat)
            y -= int(h * 0.62)
            add(cx - w // 2 + int(rng.integers(-3, 4)), y, w)
            if len(boxes) < n:
                sw = int(w * 0.5)
                sd = 1 if (L + var_side(rng)) % 2 else -1
                add(cx + sd * int(w * 0.45) - sw // 2, y + int(h * 0.45), sw)
            w = int(w * 0.74)
        return boxes[:max(n, 3)]
    spread = 0.44 if kind == "target" else 0.8
    bh = int(big * flat)
    y0 = cb - bh - int(big * 0.25)
    off = int(rng.integers(-big // 8, big // 8 + 1))
    add(cx - big // 2 + off, y0, big)                                       # 가운데 큰 상자
    m = int(big * rng.uniform(0.55, 0.7))
    add(cx - int(big * spread) - m // 2 + off, y0 + int(bh * 0.2), m)        # 왼쪽 위
    if n >= 5:
        m2 = int(m * rng.uniform(0.8, 1.0))
        add(cx - int(big * spread * 1.25) - m2 // 2 + off, y0 + int(bh * 0.55), m2)   # 왼쪽 아래 (계단)
    m3 = int(big * rng.uniform(0.5, 0.65))
    add(cx + int(big * spread) - m3 // 2 + off, y0 + int(bh * 0.6), m3)     # 오른쪽 아래로 처짐
    if n >= 6 or kind == "broad":
        m4 = int(big * rng.uniform(0.45, 0.6))
        add(cx + int(big * spread * 1.35) - m4 // 2 + off, y0 + int(bh * 0.15), m4)
    sm = int(big * rng.uniform(0.38, 0.5))
    add(cx + int(big * rng.uniform(0.0, 0.3)) - sm // 2 + off, y0 - int(sm * 0.6), sm)   # 위로 솟은 작은 상자
    return boxes[:max(n, 4)]


def var_side(rng):
    return int(rng.integers(0, 2))


def trunk_path(rng, tx, ground, top, lean):
    """줄기 수직 구간들: [(x, y0, y1)] — 기울면 2~3구간이 한 칸씩 옆으로."""
    segs = []
    n = 1 if lean == 0 else int(rng.integers(2, 4))
    ys = sorted(rng.integers(top + 4, ground - 4, size=n - 1).tolist()) if n > 1 else []
    edges = [top] + ys + [ground]
    x = tx
    for i in range(n):
        segs.append((x, edges[i], edges[i + 1]))
        x += lean
    segs.reverse()                                          # 아래 구간부터
    return segs


def make(kind, var, size, ci):
    sp = SPEC[kind]
    k = SIZES[size]
    W, H = int(sp["W"] * k), int(sp["H"] * k)
    rng = rng_for("tree8", kind, var, size, ci)
    cv = Canvas(W, H)
    top, front, side = COLORS[ci]
    ground = H - 3
    cb = int(H * sp["canopy"] * rng.uniform(0.92, 1.06))     # 잎 덩어리 아래 끝
    boxes = layout(kind, rng, W, cb, k)
    tw = TRUNK_W[size]
    bw = BRANCH_W[size]
    lean = 0 if var % 3 else (1 if var % 2 else -1)
    tx = W // 2 - tw // 2 + int(rng.integers(-1, 2))
    # 줄기가 닿을 가운데 상자 (줄기 x 와 가장 가까운 큰 상자)
    main = min(boxes, key=lambda b: abs(b[0] + b[2] / 2 - (tx + tw / 2)) - b[2] * 0.3)
    main_y = main[1] + main[3] - 2
    segs = trunk_path(rng, tx, ground, main_y, lean)
    top_x = segs[-1][0]
    # ---------- 가지: 줄기 → 상자 앞면 아래 가운데. 바깥 상자일수록 낮은 곳에서 갈라짐 (서로 안 겹침) ----------
    branches = []
    blen = int((ground - cb) * (0.55 if kind != "broad" else 0.45))
    for sgn in (-1, 1):
        sideboxes = [b for b in boxes if b is not main and (b[0] + b[2] / 2 - (top_x + tw / 2)) * sgn > 0]
        sideboxes.sort(key=lambda b: abs(b[0] + b[2] / 2 - top_x))         # 안쪽부터
        last_y = cb + 2
        for j, b in enumerate(sideboxes):
            ax = int(b[0] + b[2] / 2) + int(rng.integers(-1, 2))
            ay = b[1] + b[3] - 1
            yb = min(ground - 8, max(last_y + 6 + bw, ay + 5, cb + int(blen * (0.45 + 0.35 * j))))
            last_y = yb
            sx = top_x + (tw if sgn > 0 else -bw)
            pts = [(ax, ay), (ax, yb), (sx, yb)]
            # 바깥 가지 일부는 한 번 더 꺾임 (줄기 쪽으로 3~5px 옮겨 내려감)
            room = abs(ax - sx)
            if room > 12 and rng.random() < 0.6:
                jx = ax - sgn * int(rng.integers(3, 6))
                ym = ay + max(3, (yb - ay) // 2)
                pts = [(ax, ay), (ax, ym), (jx, ym), (jx, yb), (sx, yb)]
            branches.append(pts)
    # 잎에 닿지 않는 가지 1~2개: 낮은 곳에서 옆으로 짧게 → 위로 꺾여 끝
    if kind == "old":                                       # 고목: 잎 없는 가지가 직각으로 두 번 꺾여 위로 뻗음
        for d in range(3 + var % 2):
            sgn = 1 if (d + var) % 2 else -1
            ys = cb + int((ground - cb) * (0.15 + 0.14 * d))
            L1 = int(rng.integers(4, 7 + int(8 * k)))
            up1 = int(rng.integers(6, 10 + int(8 * k)))
            L2 = int(rng.integers(3, 5 + int(4 * k)))
            sx = top_x + (tw if sgn > 0 else -bw)
            x1 = sx + sgn * L1
            y1 = max(3, ys - up1)
            branches.append([(sx, ys), (x1, ys), (x1, y1), (x1 + sgn * L2, y1), (x1 + sgn * L2, max(2, y1 - int(rng.integers(3, 7))))])
    for d in range(1 if kind != "old" else 0):
        sgn = 1 if (d + var) % 2 else -1
        ys = ground - int((ground - cb) * rng.uniform(0.18, 0.3)) - d * 7
        L = int(rng.integers(3, 6 + int(6 * k)))
        up = int(rng.integers(3, 7 + int(4 * k)))
        sx = top_x + (tw if sgn > 0 else -1)
        # 이 높이 위 줄기 구간에 맞춰 x
        for (x, y0, y1) in segs:
            if y0 <= ys <= y1: sx = x + (tw if sgn > 0 else -1)
        branches.append([(sx, ys), (sx + sgn * L, ys), (sx + sgn * L, ys - up)])
    # ---------- 그리기: 가지 → 줄기 → 상자(가지가 상자 앞면 아래로 들어간다) ----------
    for pts in branches:
        for (a, b) in zip(pts[:-1], pts[1:]):
            x0, x1 = sorted((a[0], b[0])); y0, y1 = sorted((a[1], b[1]))
            if y0 == y1: R(cv, x0, y0, x1 - x0 + bw, bw, BARK)
            else: R(cv, x0, y0, bw, y1 - y0 + bw, BARK)
    for i, (x, y0, y1) in enumerate(segs):
        R(cv, x, y0, tw, y1 - y0 + 1, BARK)
        R(cv, x, y0, 1, y1 - y0 + 1, BARK_LIGHT)
        if i + 1 < len(segs):                               # 구간 잇는 가로 한 칸
            nx = segs[i + 1][0]
            R(cv, min(x, nx), y0, tw + 1, 1, BARK)
    bx = segs[0][0]
    R(cv, bx - 1, ground - 1, tw + 2, 2, BARK)                 # 밑동 한 단
    R(cv, bx - 1, ground - 1, 1, 2, BARK_LIGHT)
    order = sorted(boxes, key=lambda b: b[1] + b[3])
    gem_i = len(order) // 2 if var >= 4 else -1
    for i, (x, y, w, h) in enumerate(order):
        th = max(2, round(h * 0.4))
        if i == gem_i:                                     # 결정 상자 하나 (발광)
            gt, gf = ("P3", "P1") if var == 4 else ("B5", "B3")
            gw = max(3, w // 3)
            box(cv, x + w // 2 - gw // 2, y - gw // 2, gw, max(2, gw // 2), gw, gt, gf, hgt=1.6)
        box(cv, x, y, w, th, h - th, top, front, side if w >= 10 else None, 1 if w >= 10 else 0, 1.0)
    # 그림자 직사각형 (발밑 기준, 오른쪽 아래로 치우침)
    foot = (bx + tw / 2, ground)
    sh = []
    for (x, y, w, h) in boxes:
        rel = (y + h - cb) / max(1, H)                     # 덩어리 안에서의 높이 → 그림자 앞뒤 위치
        sx = int(x - foot[0] + 3)
        sy = int(-4 + rel * 10 + 2)
        sh.append([sx, sy, w, max(2, h // 3)])
    sh.append([int(-tw / 2 - 1), -1, tw + 3, 2])
    return cv, sh


def build(only=None):
    n = 0
    shadows = {}
    for kind in KINDS:
        if only and kind not in only: continue
        for var in range(6):
            for size in SIZES:
                for ci in range(3):
                    name = f"tree_{kind}_{var}_{size}_{ci}"
                    cv, sh = make(kind, var, size, ci)
                    save(cv, f"nature/{name}")
                    shadows[name] = sh
                    n += 1
    # 옛 이름(6단계 willow) 그림 지우기
    import glob
    for f in glob.glob(os.path.join(OUT_ROOT, "nature", "tree_willow_*")): os.remove(f)
    path = os.path.join(OUT_ROOT, "nature", "tree_shadows.json")
    old = {}
    if only and os.path.exists(path): old = json.load(open(path))
    old.update(shadows)
    json.dump(old, open(path, "w"), separators=(",", ":"))
    return n


if __name__ == "__main__":
    import sys
    print("trees:", build(sys.argv[1:] or None))

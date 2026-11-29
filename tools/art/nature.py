"""나무 3종 × 모양 4 × 크기 3 × 색 3, 덤불, 바위, 쓰러진 나무, 풀 장식, 들꽃."""
import math

import numpy as np

from lib import Sprite, jag, save, seeded
from palette import ramp

SIZES = {"s": (40, 52, 0.62), "m": (56, 72, 0.82), "l": (72, 96, 1.0)}   # 캔버스 w, h, 배율
LEAF_COLORS = {"broadleaf": ["leaf", "leaf_yellow", "leaf_teal"], "round": ["leaf", "leaf_yellow", "leaf_dark"],
               "conifer": ["conifer", "conifer_yellow", "conifer_dark"]}


def trunk(sp, cx, base_y, h, w, rng, lean=0.0):
    pts = [(cx - w / 2 - 1, base_y), (cx + w / 2 + 1, base_y), (cx + w / 2 + lean, base_y - h), (cx - w / 2 + lean, base_y - h)]
    m = sp.poly(pts)
    # 뿌리
    m |= sp.ellipse(cx - w * 0.55, base_y - 1, w * 0.5, 1.6)
    m |= sp.ellipse(cx + w * 0.6, base_y - 1, w * 0.45, 1.4)
    sp.blob(m, "bark", bias=0.05, height=1.4)
    # 세로 결
    for i in range(int(w // 2)):
        x = int(cx - w / 2 + 1 + i * 2 + rng.integers(0, 2))
        for y in range(int(base_y - h + 2), int(base_y - 1)):
            if rng.random() < 0.55 and sp.alpha[y, x]:
                sp.pixel(x, y, "E1")


def cluster_canopy(sp, centers, rmp, seed, back=None):
    """잎 뭉치 여러 개. 먼저 어두운 뒤 덩어리(back)를 깔고, 뒤쪽·아래쪽 뭉치부터 그려 앞쪽이 위에 오게."""
    rng, _ = seeded("canopy", seed)
    if back is not None:
        m = jag(back, rng, 0.4)
        sp.blob(m, rmp, bias=-0.22, height=0.8, noise=0.02, seed=seed)
    order = sorted(centers, key=lambda c: c[1] - c[0] * 0.05)
    for i, (cx, cy, r) in enumerate(order):
        m = sp.ellipse(cx, cy, r, r * 0.85)
        m = jag(m, rng, 0.4)
        sp.blob(m, rmp, bias=0.0 + 0.04 * (i / max(1, len(order) - 1)), height=1.25, noise=0.0, seed=int(cx * 7 + cy * 13 + seed))
        # 뭉치 오른쪽 아래 가장자리를 한 단계 어둡게 → 뭉치끼리 구분 (외곽선 대신)
        rim = m.copy()
        rim[:-1, :] &= ~m[1:, :]
        rim2 = m.copy()
        rim2[:, :-1] &= ~m[:, 1:]
        edge = (rim | rim2) & m
        cols = ramp(rmp)
        sp.rgb[edge] = cols[1]
    # 잎 질감: 밝은 면에 1px 하이라이트 점
    ys, xs = np.nonzero(sp.alpha & (sp.n[..., 0] < -0.25) & (sp.n[..., 1] < -0.25))
    cols = ramp(rmp)
    for j in rng.choice(len(xs), size=min(len(xs), len(xs) // 14 + 1), replace=False) if len(xs) else []:
        sp.rgb[ys[j], xs[j]] = cols[-1]
    return rng


def _canopy_points(rng, cx, cy, rx, ry, n):
    pts = []
    for i in range(n):
        a = rng.random() * math.tau
        d = math.sqrt(rng.random()) * 0.72
        pts.append((cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d))
    return pts


def broadleaf(shape, size, color, seed):
    w, h, k = SIZES[size]
    sp = Sprite(w, h)
    rng, r = seeded("broad", shape, size, color, seed)
    cx = w / 2 + (shape - 1.5)
    base = h - 3
    rx = w * (0.47 - 0.02 * (shape % 2))
    ry = h * (0.29 + 0.02 * (shape // 2))
    cy = ry + 2
    trunk(sp, w / 2, base, base - cy - ry * 0.3, max(3, 6 * k), rng, lean=(shape - 1.5) * 0.6)
    back = sp.ellipse(cx, cy + ry * 0.12, rx, ry * 0.92)
    cr = min(rx, ry) * 0.5
    centers = [(x, y, cr * (0.7 + 0.3 * rng.random())) for x, y in _canopy_points(rng, cx, cy - ry * 0.05, rx * 0.95, ry * 0.75, 7 + shape * 2)]
    cluster_canopy(sp, centers, color, seed, back)
    sp.outline()
    return sp


def round_tree(shape, size, color, seed):
    w, h, k = SIZES[size]
    sp = Sprite(w, h)
    rng, r = seeded("round", shape, size, color, seed)
    cx = w / 2
    base = h - 3
    cr = min(w * 0.42, h * 0.36)
    cy = cr + 2
    trunk(sp, cx, base, base - cy - cr * 0.5, max(3, 5 * k), rng)
    back = sp.ellipse(cx, cy, cr, cr * 0.95)
    centers = [(x, y, cr * 0.42 * (0.85 + 0.3 * rng.random())) for x, y in _canopy_points(rng, cx, cy - cr * 0.1, cr * 0.75, cr * 0.7, 4 + shape)]
    cluster_canopy(sp, centers, color, seed, back)
    if shape == 3:
        ys, xs = np.nonzero(sp.alpha)
        for i in range(10):
            j = rng.integers(0, len(xs))
            if ys[j] < cy + cr * 0.6:
                sp.pixel(int(xs[j]), int(ys[j]), "P1")
    sp.outline()
    return sp


def conifer(shape, size, color, seed):
    w, h, k = SIZES[size]
    w = int(w * 0.8)
    sp = Sprite(w, h)
    rng, r = seeded("conifer", shape, size, color, seed)
    cx = w / 2
    base = h - 3
    trunk(sp, cx, base, h * 0.2, max(2, 4 * k), rng)
    tiers = 3 + shape % 2 + (1 if size == "l" else 0)
    top = 4
    bottom = base - h * 0.14
    for i in range(tiers):
        t0 = i / tiers
        t1 = (i + 1) / tiers
        y_top = top + (bottom - top) * t0 * 0.85
        y_bot = top + (bottom - top) * (t1 * 0.85 + 0.15)
        half = (w * 0.47) * (0.35 + 0.65 * t1) * (1 - 0.05 * (shape % 3))
        pts = [(cx + rng.normal(0, 0.5), y_top)]
        steps = 7
        for s in range(steps + 1):
            fx = -half + 2 * half * s / steps
            pts.append((cx + fx, y_bot - (abs(fx) / half) * 3 + (2 if s % 2 else 0)))
        m = sp.poly([pts[0]] + pts[1:])
        m = jag(m, rng, 0.3)
        sp.blob(m, color, bias=0.0, height=1.0, noise=0.06, seed=i + seed)
    sp.outline()
    return sp


def bush(variant, color):
    rng, r = seeded("bush", variant, color)
    w, h = 28 + variant * 2, 20 + variant
    sp = Sprite(w, h)
    centers = []
    for i in range(4 + variant % 2):
        centers.append((6 + rng.random() * (w - 12), h - 7 - rng.random() * (h - 13), 5 + rng.random() * 3))
    cluster_canopy(sp, centers, color, variant * 31)
    if variant == 3:
        ys, xs = np.nonzero(sp.alpha)
        for i in range(6):
            j = rng.integers(0, len(xs))
            sp.pixel(int(xs[j]), int(ys[j]), "S5")
    sp.outline()
    return sp


def rock(variant, mossy):
    rng, r = seeded("rock", variant, mossy)
    sizes = [(18, 14), (24, 18), (14, 11), (30, 20)]
    w, h = sizes[variant]
    sp = Sprite(w + 2, h + 2)
    pts = []
    n = 7
    for i in range(n):
        a = math.tau * i / n + rng.random() * 0.3
        pts.append((w / 2 + 1 + math.cos(a) * (w / 2 - rng.random() * 2), h * 0.6 + 1 + math.sin(a) * (h * 0.48 - rng.random() * 2) - (2 if math.sin(a) < 0 else 0)))
    m = sp.poly(pts)
    sp.blob(m, "stone", bias=-0.12, height=1.6, levels=5)
    # 금
    for i in range(2):
        x = int(w * (0.3 + 0.4 * rng.random())); y = int(h * 0.4)
        for j in range(4):
            if sp.alpha[min(y + j, h), x]:
                sp.pixel(x, y + j, "S0")
            x += int(rng.integers(-1, 2))
    if mossy:
        mm = m & (sp.grid()[1] < h * 0.45 + 1)
        mm = jag(mm, rng, 0.5) & m
        sp.blob(mm, "moss", bias=0.1, height=0.6)
    sp.outline()
    return sp


def fallen_log(variant):
    rng, r = seeded("log", variant)
    w, h = (44, 16) if variant == 0 else (36, 14)
    sp = Sprite(w, h)
    body = sp.rect(4, 3, w - 9, h - 6)
    sp.blob(body, "bark", bias=0.1, height=1.2)
    for x in range(6, w - 6, 3):
        for y in range(4, h - 4):
            if rng.random() < 0.3:
                sp.pixel(x, y, "E1")
    end = sp.ellipse(w - 5, h / 2, 3.5, h / 2 - 2)
    sp.blob(end, "wood", bias=0.25, height=0.5)
    sp.pixel(w - 5, int(h / 2), "E2")
    moss = sp.rect(8 + variant * 6, 3, 10, 3)
    sp.blob(jag(moss, rng, 0.5) & body, "moss", bias=0.1, height=0.5)
    sp.outline()
    return sp


def grass_tuft(variant):
    rng, r = seeded("tuft", variant)
    sp = Sprite(12, 10)
    cols = ["G2", "G3", "G4", "G5"]
    for i in range(5 + variant):
        x = 2 + int(rng.random() * 8)
        hgt = 3 + int(rng.random() * 5)
        lean = int(rng.integers(-1, 2))
        for y in range(hgt):
            sp.pixel(x + (lean if y > hgt / 2 else 0), 9 - y, cols[min(3, y * 4 // hgt)] if y else "G1")
    return sp


def flower(color, variant):
    rng, r = seeded("flower", color, variant)
    petals = {"white": ("S4", "S5"), "yellow": ("L1", "L2"), "pink": ("P0", "P1"), "violet": ("V0", "V1"), "blue": ("W2", "C0")}[color]
    sp = Sprite(12, 10)
    n = 2 + variant
    for i in range(n):
        x = 2 + int(rng.random() * 8); y = 3 + int(rng.random() * 4)
        sp.pixel(x, y + 1, "G2"); sp.pixel(x, y + 2, "G2")
        sp.pixel(x, y, petals[1]); sp.pixel(x - 1, y, petals[0]); sp.pixel(x + 1, y, petals[0])
        if variant > 0:
            sp.pixel(x, y - 1, petals[0])
    return sp


def build():
    count = 0
    for ttype, fn in (("broadleaf", broadleaf), ("round", round_tree), ("conifer", conifer)):
        for shape in range(4):
            for size in ("s", "m", "l"):
                for ci, col in enumerate(LEAF_COLORS[ttype]):
                    save(fn(shape, size, col, shape * 7 + ci), f"nature/tree_{ttype}_{shape}_{size}_{ci}")
                    count += 1
    for v in range(4):
        for ci, col in enumerate(["leaf", "leaf_yellow", "leaf_teal"]):
            save(bush(v, col), f"nature/bush_{v}_{ci}"); count += 1
    for v in range(4):
        for moss in (0, 1):
            save(rock(v, moss), f"nature/rock_{v}_{moss}"); count += 1
    for v in range(2):
        save(fallen_log(v), f"nature/log_{v}"); count += 1
    for v in range(4):
        save(grass_tuft(v), f"nature/tuft_{v}"); count += 1
    for col in ("white", "yellow", "pink", "violet", "blue"):
        for v in range(3):
            save(flower(col, v), f"nature/flower_{col}_{v}"); count += 1
    return count


if __name__ == "__main__":
    print("nature:", build())

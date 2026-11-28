"""바닥 타일 16×16. 풀 4종 + 코너 기반 오토타일(웡 타일) 흙길·돌길·물 각 16 마스크 × 2 변형.
마스크 비트: 왼위 1, 오위 2, 오아래 4, 왼아래 8 (그 꼭짓점이 해당 지형이면 1).
타일 경계에서는 꼭짓점 값만으로 경계 위치가 정해져서 이웃 타일과 이음매 없이 맞는다."""
import numpy as np
from PIL import Image

from lib import Sprite, save, seeded
from palette import COLORS

T = 16


def grass(variant):
    rng, r = seeded("grass", variant)
    sp = Sprite(T, T)
    sp.flat(sp.rect(0, 0, T, T), "G3")
    for i in range(10 + variant * 2):
        x, y = int(rng.integers(0, T)), int(rng.integers(1, T))
        sp.pixel(x, y, "G2")
        if rng.random() < 0.6: sp.pixel(x, y - 1, "G4")
    for i in range(3 + variant):
        x, y = int(rng.integers(0, T)), int(rng.integers(0, T))
        sp.pixel(x, y, "G5" if rng.random() < 0.7 else "G1")
    if variant == 3:
        for i in range(4):
            x, y = int(rng.integers(1, T - 1)), int(rng.integers(1, T - 1))
            sp.pixel(x, y, "G4"); sp.pixel(x + 1, y, "G5")
    return sp


def membership(mask, rng):
    tl, tr, br, bl = [(mask >> i) & 1 for i in range(4)]
    ys, xs = np.mgrid[-1:T + 1, -1:T + 1].astype(float)
    u = np.clip((xs + 0.5) / T, 0, 1)
    v = np.clip((ys + 0.5) / T, 0, 1)
    val = tl * (1 - u) * (1 - v) + tr * u * (1 - v) + br * u * v + bl * (1 - u) * v
    # 값 노이즈 (경계에서는 0)
    coarse = rng.random((5, 5))
    cy = np.clip(((ys + 1) / (T + 2) * 4), 0, 3.999)
    cx = np.clip(((xs + 1) / (T + 2) * 4), 0, 3.999)
    x0, y0 = cx.astype(int), cy.astype(int)
    fx, fy = cx - x0, cy - y0
    n = (coarse[y0, x0] * (1 - fx) * (1 - fy) + coarse[y0, x0 + 1] * fx * (1 - fy) + coarse[y0 + 1, x0] * (1 - fx) * fy + coarse[y0 + 1, x0 + 1] * fx * fy) - 0.5
    edge = np.clip(np.minimum(np.minimum(xs + 0.5, T - 0.5 - xs), np.minimum(ys + 0.5, T - 0.5 - ys)) / 6.0, 0, 1)
    return (val + n * 0.55 * edge) >= 0.5      # (T+2)×(T+2), 바깥 1칸 포함


def wang_tile(kind, mask, variant):
    rng, r = seeded("wang", kind, mask, variant)
    full = membership(mask, rng)
    m = full[1:-1, 1:-1]
    up = full[:-2, 1:-1]; down = full[2:, 1:-1]; left = full[1:-1, :-2]; right = full[1:-1, 2:]
    rim_tl = m & (~up | ~left)          # 빛 반대편(위·왼쪽 경계): 풀 그림자가 지는 곳
    rim_br = m & (~down | ~right)
    sp = Sprite(T, T)
    if kind == "dirt":
        sp.flat(m, "E3")
        for i in range(18):
            x, y = int(rng.integers(0, T)), int(rng.integers(0, T))
            if m[y, x]: sp.pixel(x, y, "E2" if rng.random() < 0.6 else "E4")
        for i in range(3):
            x, y = int(rng.integers(1, T - 1)), int(rng.integers(1, T - 1))
            if m[y, x] and m[y, x + 1]:
                sp.pixel(x, y, "E5"); sp.pixel(x + 1, y, "E4"); sp.pixel(x, y + 1, "E2")
        sp.rgb[rim_tl] = COLORS["G1"]
        sp.rgb[rim_br & ~rim_tl] = COLORS["E2"]
        # 경계에 삐져나온 풀잎
        ys, xs = np.nonzero(rim_tl)
        for j in range(len(xs)):
            if rng.random() < 0.35: sp.pixel(int(xs[j]), int(ys[j]), "G3")
    elif kind == "meadow":
        sp.flat(m, "G4")
        for i in range(14):
            x, y = int(rng.integers(0, T)), int(rng.integers(1, T))
            if m[y, x]:
                sp.pixel(x, y, "G3"); 
                if y > 0 and m[y - 1, x]: sp.pixel(x, y - 1, "G5")
        for i in range(3):
            x, y = int(rng.integers(0, T)), int(rng.integers(0, T))
            if m[y, x]: sp.pixel(x, y, "G6")
        sp.rgb[rim_br & ~rim_tl] = COLORS["G3"]
    elif kind == "stone":
        sp.flat(m, "S2")
        off = 4 if variant else 0
        for y in range(T):
            for x in range(T):
                if not m[y, x]: continue
                row = y // 8
                if y % 8 == 7 or (x + off + row * 4) % 8 == 7:
                    sp.pixel(x, y, "S1")
                elif y % 8 == 0 or (x + off + row * 4) % 8 == 0:
                    sp.pixel(x, y, "S3")
        for i in range(5):
            x, y = int(rng.integers(0, T)), int(rng.integers(0, T))
            if m[y, x]: sp.pixel(x, y, "E4" if rng.random() < 0.5 else "S1")
        sp.rgb[rim_tl] = COLORS["G1"]
        sp.rgb[rim_br & ~rim_tl] = COLORS["S1"]
    elif kind == "water":
        d = np.zeros((T, T), int)
        cur = m.copy(); k = 0
        while cur.any() and k < 6:
            k += 1; d[cur] = k
            e = cur.copy(); e[1:] &= cur[:-1]; e[:-1] &= cur[1:]; e[:, 1:] &= cur[:, :-1]; e[:, :-1] &= cur[:, 1:]
            cur = e
        # 가장자리까지 거리로 둑·거품·얕은 물·깊은 물 (타일 밖 이웃도 물일 수 있어 경계 근처만 거리 계산이 맞음)
        sp.flat(m, "W1")
        sp.rgb[m & (d >= 3)] = COLORS["W1"]
        sp.rgb[m & (d == 2)] = COLORS["W2"]
        sp.rgb[m & (d <= 1)] = COLORS["W3"]
        edge1 = m & (~up | ~left | ~down | ~right)
        sp.rgb[edge1] = COLORS["E2"]
        inner = m & ~edge1
        e2 = inner & (~np.roll(inner, 1, 0) | ~np.roll(inner, -1, 0) | ~np.roll(inner, 1, 1) | ~np.roll(inner, -1, 1)) & (d == 2)
        sp.rgb[e2] = COLORS["W4"]
        if mask == 15:
            sp.flat(m, "W1")
        for i in range(2):
            x, y = int(rng.integers(1, T - 3)), int(rng.integers(1, T - 1))
            if mask == 15 or (m[y, x] and d[y, x] >= 3):
                sp.pixel(x, y, "W2"); sp.pixel(x + 1, y, "W2")
    sp.erase(~m)
    # 지형은 거의 평평 — 노멀은 위쪽 경계만 살짝 기울임
    sp.n[rim_tl] = (-0.3, -0.3, 0.9)
    return sp


def build():
    n = 0
    row = Sprite(T * 4, T)
    for v in range(4):
        row.paste(grass(v), v * T, 0)
    save(row, "tiles/grass"); n += 4
    for kind in ("meadow", "dirt", "stone", "water"):
        atlas = Sprite(T * 16, T * 2)
        for v in range(2):
            for mask in range(16):
                if mask == 0: continue
                atlas.paste(wang_tile(kind, mask, v), mask * T, v * T)
        save(atlas, f"tiles/wang_{kind}"); n += 32
    return n


if __name__ == "__main__":
    print("tiles:", build())

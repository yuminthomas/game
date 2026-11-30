"""덤불·풀숲·꽃·버섯·빛나는 식물·돌·떨어진 잎 (docs/ART_STYLE.md, 원칙 0).

nature/bush_<low|fern|flower|big|thicket>_<변형 0~3>_<색 0~2>.png
  low·fern·flower 는 지나갈 수 있음(스치면 흔들림), big·thicket 은 막힘
nature/grass_<0~5>      키 큰 풀숲: 길이가 다른 수직 막대 묶음, 끝만 한 칸 옆으로 꺾임
nature/tuft_<0~3>       작은 풀 포기
nature/flower_<pink|white|blue>_<0~2>  들꽃 (2×1 꽃잎)
nature/mushroom_<0~3>   버섯 (2·3 은 빛나는 청백·분홍)
nature/glowplant_<0~3>  빛나는 이끼·풀 (끝이 청백)
nature/rock_<s|m|l>_<0~2>_<이끼 0/1>  직사각형 블록 바위
nature/pebble_<0~3>, nature/leaves_<0~3>  자갈, 떨어진 잎
"""
import numpy as np

from lib import Canvas, band_tones, col, ortho_blob, paint_index, rng_for, runs, save
from palette import MIX

BUSH_COLORS = ["leaf", "leaf_mint", "leaf_deep"]
BUSH = {   # 캔버스 (w, h), 덩어리 수, 덩어리 크기 (w, h)
    "low": ((22, 14), (2, 3), (10, 8)),
    "fern": ((26, 16), (3, 4), (9, 8)),
    "flower": ((24, 16), (2, 3), (11, 9)),
    "big": ((38, 26), (3, 5), (16, 14)),
    "thicket": ((52, 24), (4, 6), (16, 13)),
}


def bush(kind, v, c):
    (W, H), (n0, n1), (cw, ch) = BUSH[kind]
    W += v * 2
    cv = Canvas(W + 4, H + 4)
    rng = rng_for("bush7", kind, v, c)
    leaf = MIX[BUSH_COLORS[c]]
    base = H + 1
    n = int(rng.integers(n0, n1 + 1))
    blobs = []
    # 덩어리들: 아래쪽은 넓게 땅에 붙고, 위로 갈수록 몇 개만 (비대칭으로 한쪽이 높게)
    lean = rng.random()
    for i in range(n):
        t = i / max(1, n - 1)
        w = int(cw * (0.7 + rng.random() * 0.5))
        h = int(ch * (0.7 + rng.random() * 0.5) * (1.0 + 0.4 * (1 - abs(t - lean))))
        x0 = int(2 + (W - w) * t + rng.integers(-2, 3))
        y1 = base - int(rng.integers(0, 3))
        blobs.append((max(1, x0), max(1, y1 - h), min(W + 3, x0 + w), y1))
    blobs.sort(key=lambda b: b[1])
    allm = np.zeros((cv.h, cv.w), bool)
    for (x0, y0, x1, y1) in blobs:
        m = ortho_blob(cv.w, cv.h, x0, y0, x1, y1, rng, lo=2, hi=5, tips=0.04, notches=0.3, flat_bottom=0.8)
        idx = band_tones(m, 3, rng, lo=3, hi=7, top_frac=0.2, bot_frac=0.3, jitter=0.6)
        paint_index(cv, m, idx, leaf[1:], 1.2)
        p = np.pad(m, 1)
        cv.rgb[m & ~p[2:, 1:-1]] = col(leaf[0])
        allm |= m
    # 아래 1~2px 은 가장 어두운 잎 (땅과 닿는 그늘)
    yy = np.mgrid[0:cv.h, 0:cv.w][0]
    cv.rgb[allm & (yy >= base - 1)] = col(leaf[0])
    # 위쪽 하이라이트 직사각형 몇 개
    p = np.pad(allm, 1)
    top = allm & ~p[:-2, 1:-1]
    ys, xs = np.nonzero(top)
    for j in rng.permutation(len(ys))[: max(1, len(ys) // 14)]:
        cv.rgb[ys[j] + 1, xs[j]:xs[j] + 2] = col(leaf[-1])
    # 꽃·열매 점 (직사각형 1~2px)
    if kind == "flower" or (kind == "big" and v == 3):
        fc = [("P2", "P3"), ("P2", "P4"), ("B4", "B5"), ("F3", "F4")][v % 4]
        ys, xs = np.nonzero(allm & (yy < base - 3))
        for j in rng.permutation(len(ys))[: 4 + v]:
            cv.rgb[ys[j], xs[j]:xs[j] + 2] = col(fc[0])
            cv.rgb[ys[j], xs[j]] = col(fc[1])
    # 고사리형: 덩어리 위로 수직 잎 막대 몇 개
    if kind == "fern":
        for j in range(3 + v):
            x = int(rng.integers(3, cv.w - 3)); L = int(rng.integers(3, 7))
            col_top = np.nonzero(allm[:, x])[0]
            if len(col_top) == 0: continue
            y = col_top.min()
            m = np.zeros_like(allm); m[max(0, y - L):y, x:x + 1] = True
            cv.fill(m, leaf[2], 1.4)
            cv.px(x + (1 if rng.random() < 0.5 else -1), y - L, leaf[3], 1.4)
    return cv


def grass(v):
    """키 큰 풀숲: 길이가 다른 수직 막대 묶음. 끝만 한 칸 옆으로 꺾임, 아래쪽 어둡게."""
    rng = rng_for("grass7", v)
    W, H = 14 + v * 2, 14 + (v % 3) * 3
    cv = Canvas(W, H)
    tones = ["T1", "T2", "T3", "T4"]
    xs = sorted(rng.choice(np.arange(1, W - 1), size=min(W - 2, 5 + v), replace=False))
    for x in xs:
        mid = abs(x - W / 2) / (W / 2)
        L = int((H - 3) * (1.0 - 0.5 * mid) * (0.55 + rng.random() * 0.45))
        for y in range(H - 1 - L, H):
            t = (H - 1 - y) / max(1, L)
            cv.px(x, y, tones[min(3, int(t * 3.2))], 0.6)
        bend = 1 if rng.random() < 0.5 else -1
        cv.px(x + bend, H - 1 - L, tones[3], 0.6)
        if rng.random() < 0.4: cv.px(x + bend, H - L, tones[2], 0.6)
    return cv


def tuft(v):
    rng = rng_for("tuft7", v)
    cv = Canvas(10, 8)
    for x in [2, 4, 5, 7][: 2 + v % 3]:
        L = int(rng.integers(2, 6))
        for y in range(7 - L, 8):
            cv.px(x, y, "T3" if y < 7 - L // 2 else "T2", 0.3)
    return cv


def flower(color, v):
    rng = rng_for("flower7", color, v)
    pet = {"pink": ("P2", "P3"), "white": ("S5", "S6"), "blue": ("B3", "B4")}[color]
    cv = Canvas(12, 10)
    for i in range(2 + v):
        x, y = int(rng.integers(2, 9)), int(rng.integers(2, 6))
        cv.px(x, y + 1, "T2"); cv.px(x, y + 2, "T2"); cv.px(x, y + 3, "T1")
        cv.px(x - 1, y, pet[0]); cv.px(x, y, pet[1]); cv.px(x + 1, y, pet[0])
    return cv


def mushroom(v):
    """버섯: 직사각형 갓(위 밝게) + 기둥. 2·3 은 빛나는 청백·분홍 (게임에서 1.0 넘게 곱함)."""
    rng = rng_for("mush7", v)
    cv = Canvas(14, 12)
    cap = [("E2", "E3", "E4"), ("V1", "V2", "P1"), ("B2", "B4", "B5"), ("P1", "P3", "P4")][v]
    for i in range(int(rng.integers(1, 4))):
        x = int(rng.integers(2, 9)); h = int(rng.integers(2, 5)); w = int(rng.integers(3, 6))
        y = 11 - h
        m = np.zeros((12, 14), bool); m[y:11, x + w // 2:x + w // 2 + 1] = True
        cv.fill(m, "S4", 0.5)
        m = np.zeros((12, 14), bool); m[y - 2:y, x:x + w] = True
        cv.fill(m, cap[1], 1.0)
        cv.rgb[y - 2, x:x + w - 1] = col(cap[2])
        cv.rgb[y - 1, x + w - 1] = col(cap[0])
    return cv


def glowplant(v):
    """빛을 내는 이끼·풀: 짙은 청록 바탕 덩어리 + 끝이 청백인 수직 잎."""
    rng = rng_for("glow7", v)
    cv = Canvas(16, 12)
    m = ortho_blob(16, 12, 1, 6, 15, 12, rng, lo=2, hi=4, flat_bottom=0.9)
    cv.fill(m, "T1", 0.4)
    cv.rgb[m & (np.mgrid[0:12, 0:16][0] < 8)] = col("T2")
    for i in range(3 + v):
        x = int(rng.integers(2, 14)); L = int(rng.integers(2, 6))
        mm = np.zeros((12, 16), bool); mm[max(0, 7 - L):7, x:x + 1] = True
        cv.fill(mm, "T3", 0.8)
        cv.px(x, max(0, 7 - L), "B5" if v % 2 == 0 else "T7", 1.0)
    return cv


def rock(size, v, moss):
    """직사각형 블록 바위: 윗면 밝게, 앞면, 오른쪽 그늘, 계단형으로 깨진 모서리, 수평 금, 이끼."""
    rng = rng_for("rock7", size, v, moss)
    W, H = {"s": (14, 11), "m": (22, 16), "l": (32, 22)}[size]
    cv = Canvas(W + 2, H + 2)
    m = ortho_blob(cv.w, cv.h, 1, 1, W + 1, H + 1, rng, lo=3, hi=6, notches=0.4, flat_bottom=0.9)
    cv.fill(m, "S2", 1.0)
    yy = np.mgrid[0:cv.h, 0:cv.w][0]
    ys = np.nonzero(m)[0]
    top_h = int((ys.max() - ys.min()) * 0.38)
    # 윗면: 위쪽 경계에서 top_h 까지 (열 구간마다 정수로 들쭉날쭉)
    idx = band_tones(m, 3, rng, lo=3, hi=7, top_frac=0.35, bot_frac=0.35, jitter=1.0)
    paint_index(cv, m, idx, ["S1", "S2", "S3"], 1.0)
    p = np.pad(m, 1)
    cv.rgb[m & ~p[:-2, 1:-1]] = col("S4")                   # 위 가장자리 밝은 줄
    cv.rgb[m & ~p[1:-1, 2:]] = col("S1")                    # 오른쪽 그늘
    cv.rgb[m & ~p[2:, 1:-1]] = col("S0")                    # 바닥 그늘
    # 금: 수평 → 수직 ㄱ자
    if size != "s":
        x, y = int(rng.integers(3, W - 6)), int(ys.min() + top_h + rng.integers(1, 3))
        a, b = int(rng.integers(3, 6)), int(rng.integers(2, 4))
        cv.rgb[y, x:x + a][m[y, x:x + a]] = col("S0")
        cv.rgb[y:y + b, x + a - 1][m[y:y + b, x + a - 1]] = col("S0")
    if moss:
        for j in range(2 + (size == "l") * 2):
            x = int(rng.integers(1, W - 3)); w = int(rng.integers(2, 6))
            col_ = np.nonzero(m[:, x])[0]
            if len(col_) == 0: continue
            y = col_.min()
            mm = np.zeros_like(m); mm[y:y + 2, x:x + w] = True
            mm &= m
            cv.rgb[mm] = col("T3")
            cv.rgb[mm & (yy == y)] = col("T4")
    return cv


def pebble(v):
    rng = rng_for("peb7", v)
    cv = Canvas(10, 6)
    for i in range(1 + v % 3):
        x, y = int(rng.integers(1, 7)), int(rng.integers(1, 4))
        w = int(rng.integers(2, 4))
        cv.rgb[y, x:x + w] = col("S3"); cv.alpha[y, x:x + w] = True
        cv.rgb[y + 1, x:x + w] = col("S1"); cv.alpha[y + 1, x:x + w] = True
    return cv


def leaves(v):
    rng = rng_for("leaves7", v)
    cv = Canvas(16, 8)
    for i in range(3 + v):
        x, y = int(rng.integers(1, 14)), int(rng.integers(1, 7))
        c = ["T3", "T4", "T2", "P1"][(i + v) % 4] if v == 3 else ["T3", "T4", "T2"][i % 3]
        cv.rgb[y, x:x + 2] = col(c); cv.alpha[y, x:x + 2] = True
    return cv


def build():
    n = 0
    for kind in BUSH:
        for v in range(4):
            for c in range(3):
                save(bush(kind, v, c), f"nature/bush_{kind}_{v}_{c}"); n += 1
    for v in range(6): save(grass(v), f"nature/grass_{v}"); n += 1
    for v in range(4): save(tuft(v), f"nature/tuft_{v}"); n += 1
    for c in ("pink", "white", "blue"):
        for v in range(3): save(flower(c, v), f"nature/flower_{c}_{v}"); n += 1
    for v in range(4): save(mushroom(v), f"nature/mushroom_{v}"); n += 1
    for v in range(4): save(glowplant(v), f"nature/glowplant_{v}"); n += 1
    for size in ("s", "m", "l"):
        for v in range(3):
            for moss in (0, 1): save(rock(size, v, moss), f"nature/rock_{size}_{v}_{moss}"); n += 1
    for v in range(4): save(pebble(v), f"nature/pebble_{v}"); n += 1
    for v in range(4): save(leaves(v), f"nature/leaves_{v}"); n += 1
    return n


if __name__ == "__main__":
    print("flora:", build())

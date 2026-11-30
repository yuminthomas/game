"""바닥·지형 타일 (16×16, docs/ART_STYLE.md 5장).

grass.png (64×16)       : 풀 바탕 4변형. 넓게 거의 한 색, 변형은 2~3px 아주 드문 무늬만 다르다
wang_<층>.png (256×64)  : 코너 오토타일. 가로 = 마스크 0~15 (왼위1 오위2 오아래4 왼아래8), 세로 = 변형 4
  meadow : 숲 바닥 (한 단계 어두운 청록, 넓은 영역에만)
  dirt   : 흙길 (먼지 낀 모브), 가장자리는 풀이 먹어 들어감
  stone  : 갈라진 돌바닥 (폐허 광장·돌길), 틈에 이끼
  water  : 빛나는 물 (안쪽 청백 빛, 물가 짙은 둑 + 밝은 테두리)
  face   : 절벽 옆면 (높은 땅 바로 아래 한 칸, 짙은 남색 + 세로 흐름 줄 + 늘어진 덩굴)
  rim    : 높은 땅 가장자리 테두리 (밝은 1px 입술)
  void   : 낭떠러지 (깊은 남색, 가장자리는 아래로 떨어지는 단)
경계: 칸 가장자리에서는 꼭짓점 값만으로 경계가 정해져(노이즈 0) 이웃 타일과 이음매 없이 맞는다.
"""
import math

import numpy as np
from PIL import Image

from lib import Canvas, col, rng_for, save, distance
from palette import COLORS

T = 16
ROWS = 4      # 변형 줄 수 (반복이 티 나지 않게)


def field(mask_bits, rng, rough=0.28, scale=1.0):
    """마스크(4 꼭짓점) → 16×16 내부 판정 값 (0~1). 가운데로 갈수록 노이즈가 커지고 칸 가장자리에선 0."""
    tl, tr, br, bl = [(mask_bits >> i) & 1 for i in (0, 1, 2, 3)]
    yy, xx = np.mgrid[0:T, 0:T]
    u = (xx + 0.5) / T
    v = (yy + 0.5) / T
    f = tl * (1 - u) * (1 - v) + tr * u * (1 - v) + br * u * v + bl * (1 - u) * v
    env = np.sin(np.pi * u) * np.sin(np.pi * v)
    # 2px 블록 노이즈 → 계단형 경계
    nz = rng.random((T // 2 + 1, T // 2 + 1))
    nz = np.repeat(np.repeat(nz, 2, 0), 2, 1)[:T, :T]
    return f + (nz - 0.5) * rough * 2 * env * scale


def put(canvas, ox, m, name):
    sub = canvas.rgb[:, ox:ox + T]
    sub[m] = col(name)
    canvas.alpha[:, ox:ox + T][m] = True


def wang(kind, painter, rough=0.28):
    cv = Canvas(T * 16, T * ROWS)
    for row in range(ROWS):
        for mbits in range(1, 16):
            rng = rng_for("wang", kind, mbits, row)
            f = field(mbits, rng, rough)
            inside = f > 0.5
            painter(cv, mbits * T, row * T, inside, f, rng, row)
    return cv


def place(cv, ox, oy, m, name, h=None):
    ys, xs = np.nonzero(m)
    cv.rgb[oy + ys, ox + xs] = col(name)
    cv.alpha[oy + ys, ox + xs] = True
    if h is not None: cv.height[oy + ys, ox + xs] = h


def edge_of(inside):
    """안쪽 가장자리 1px. 칸 바깥은 같은 값이 이어진다고 본다 (칸 경계에 선이 생기지 않게)."""
    p = np.pad(inside, 1, mode="edge")
    return inside & ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:])


# ---------------------------------------------------------------- 풀 바탕
def grass():
    cv = Canvas(T * 4, T)
    cv.fill(np.ones((T, T * 4), bool), "T2", 0.0)
    marks = [
        [],                                              # 0: 완전히 한 색
        [((3, 11), "T1"), ((4, 11), "T1"), ((4, 10), "T1")],   # 1: 작은 풀 그늘
        [((11, 5), "T3")],                               # 2: 밝은 점 하나
        [((6, 4), "T1"), ((12, 13), "T1"), ((13, 13), "T1")],  # 3: 아주 드문 무늬
    ]
    for i, mk in enumerate(marks):
        for (x, y), c in mk: cv.px(i * T + x, y, c, 0.0)
    return cv


# ---------------------------------------------------------------- 층별 칠하기
def paint_meadow(cv, ox, oy, inside, f, rng, row):
    place(cv, ox, oy, inside, "T1", 0.0)
    if row == 1:
        for _ in range(2):
            x, y = rng.integers(3, 13, 2)
            if inside[y, x]: cv.px(ox + x, oy + y, "T0")


def paint_dirt(cv, ox, oy, inside, f, rng, row):
    place(cv, ox, oy, inside, "E3", 0.0)
    # 풀과 닿는 가장자리: 한 단계 어두운 흙 + 풀이 먹어 들어온 잎끝
    e = edge_of(inside) & (f < 0.62)
    place(cv, ox, oy, e, "E2", 0.0)
    out = (~inside) & (f > 0.36)
    ys, xs = np.nonzero(out)
    for j in range(len(ys)):
        if rng.random() < 0.18:
            cv.px(ox + xs[j], oy + ys[j], "T3")
    # 드문 자갈
    if rng.random() < 0.35:
        x, y = rng.integers(3, 13, 2)
        if inside[y, x] and f[y, x] > 0.75:
            cv.px(ox + x, oy + y, "E4"); cv.px(ox + x, oy + y + 1, "E2")


def paint_stone(cv, ox, oy, inside, f, rng, row):
    """갈라진 돌바닥: 판석 줄눈은 칸마다 다르게(없는 칸도), 금·깨진 조각, 틈새 이끼"""
    place(cv, ox, oy, inside, "S2", 0.0)
    yy, xx = np.mgrid[0:T, 0:T]
    joint = np.zeros((T, T), bool)
    if rng.random() < 0.7:
        jy = int(rng.integers(4, 12))
        joint |= (yy == jy)
        if rng.random() < 0.6: joint |= (xx == int(rng.integers(3, 13))) & (yy < jy)
        if rng.random() < 0.6: joint |= (xx == int(rng.integers(3, 13))) & (yy > jy)
    place(cv, ox, oy, inside & joint, "S1", -0.2)
    hi = np.zeros_like(joint)
    hi[1:, :] |= joint[:-1, :]
    place(cv, ox, oy, inside & hi & ~joint, "S3", 0.0)
    if rng.random() < 0.5:                    # 금
        x, y = int(rng.integers(3, 12)), int(rng.integers(2, 8))
        for k in range(int(rng.integers(3, 7))):
            if 0 <= x < T and 0 <= y < T and inside[y, x]: cv.px(ox + x, oy + y, "S1", -0.2)
            y += 1; x += int(rng.integers(-1, 2))
    if rng.random() < 0.2:                    # 깨져 나간 조각 (흙이 보임)
        x, y = int(rng.integers(2, 12)), int(rng.integers(2, 12))
        for dy in range(2):
            for dx in range(3 - dy):
                if inside[y + dy, x + dx]: cv.px(ox + x + dx, oy + y + dy, "E2", -0.3)
    ys, xs = np.nonzero(inside & joint)
    if len(ys) and rng.random() < 0.5:        # 틈새 이끼
        j = rng.integers(0, len(ys))
        cv.px(ox + xs[j], oy + ys[j], "T3")
    e = edge_of(inside) & (f < 0.6)
    place(cv, ox, oy, e, "S1", -0.2)


def paint_water(cv, ox, oy, inside, f, rng, row):
    # 안쪽으로 갈수록 밝은 빛 (안에서 빛이 흘러나오는 물): 3단계 띠
    place(cv, ox, oy, inside, "B1", -0.5)
    place(cv, ox, oy, inside & (f > 0.8), "B2", -0.5)
    # 물가: 짙은 둑 + 안쪽 밝은 테두리(빛 고리)
    e = edge_of(inside)
    place(cv, ox, oy, e, "D2", -0.3)
    e2 = edge_of(inside & ~e)
    place(cv, ox, oy, e2 & (f < 0.7), "B3", -0.5)
    # 물결 짧은 줄 몇 개
    for _ in range(2):
        x, y = int(rng.integers(3, 11)), int(rng.integers(3, 13))
        if inside[y, x] and f[y, x] > 0.8:
            for k in range(int(rng.integers(2, 4))):
                if x + k < T and inside[y, x + k]: cv.px(ox + x + k, oy + y, "B3", -0.5)


def paint_face(cv, ox, oy, inside, f, rng, row):
    """절벽 옆면: 짙은 남색 바탕 + 세로 흐름 줄 + 위 가장자리 덩굴, 아래는 그늘"""
    place(cv, ox, oy, inside, "D2", 0.6)
    ys, xs = np.nonzero(inside)
    if len(ys) == 0: return
    yy, xx = np.mgrid[0:T, 0:T]
    # 세로 흐름 줄 (불규칙 간격)
    x = int(rng.integers(0, 3))
    while x < T:
        y0 = int(rng.integers(0, 6)); L = int(rng.integers(5, 13))
        m = inside & (xx == x) & (yy >= y0) & (yy < y0 + L)
        place(cv, ox, oy, m, "D1", 0.5)
        x += int(rng.integers(3, 6))
    # 밝은 면 띠 (위쪽 1/3, 왼쪽 위 빛)
    p = np.pad(inside, 1, mode="edge")
    top = inside & ~p[:-2, 1:-1]                       # 옆면 맨 윗줄 (높은 땅과 만나는 곳)
    place(cv, ox, oy, top, "D3", 0.7)
    # 늘어진 덩굴·이끼
    for _ in range(int(rng.integers(1, 3))):
        x = int(rng.integers(1, 15)); L = int(rng.integers(3, 9))
        for y in range(L):
            if inside[y, x]:
                cv.px(ox + x, oy + y, "T2" if y < L - 1 else "T3", 0.7)
            if rng.random() < 0.25: x = min(15, max(0, x + int(rng.integers(-1, 2))))
    # 아래 끝 그늘 (땅과 만나는 곳)
    bot = inside & ~p[2:, 1:-1]                        # 땅과 만나는 아래 끝 그늘
    place(cv, ox, oy, bot, "D0", 0.4)


def paint_rim(cv, ox, oy, inside, f, rng, row):
    """높은 땅 윗면: 한 단계 밝은 청록으로 높이를 읽히게. 남·동·서 가장자리만 밝은 입술(북쪽은 뒤로 넘어가 안 보임)"""
    place(cv, ox, oy, inside, "T3", 1.0)
    p = np.pad(inside, 1, mode="edge")
    south = inside & ~p[2:, 1:-1]
    side = inside & (~p[1:-1, :-2] | ~p[1:-1, 2:])
    place(cv, ox, oy, south | side, "T5", 1.2)
    # 윗면의 아주 드문 무늬
    if rng.random() < 0.3:
        x, y = rng.integers(3, 13, 2)
        if inside[y, x] and f[y, x] > 0.8: cv.px(ox + x, oy + y, "T4", 1.0)


def paint_void(cv, ox, oy, inside, f, rng, row):
    """낭떠러지: 깊은 남색, 가장자리에서 아래로 떨어지는 단 (밝은 입술 → 짙은 단 → 깊이)"""
    place(cv, ox, oy, inside, "D0", -1.0)
    e = edge_of(inside)
    place(cv, ox, oy, e, "S1", -0.2)
    e2 = edge_of(inside & ~e)
    place(cv, ox, oy, e2, "D2", -0.6)
    e3 = edge_of(inside & ~e & ~e2)
    place(cv, ox, oy, e3, "D1", -0.8)


PAINTERS = {"meadow": (paint_meadow, 0.32), "dirt": (paint_dirt, 0.34), "stone": (paint_stone, 0.26),
            "water": (paint_water, 0.3), "face": (paint_face, 0.18), "rim": (paint_rim, 0.18), "void": (paint_void, 0.3)}


def build():
    save(grass(), "tiles/grass")
    for k, (fn, rough) in PAINTERS.items():
        save(wang(k, fn, rough), f"tiles/wang_{k}")
    return 1 + len(PAINTERS)


if __name__ == "__main__":
    print("ground:", build())

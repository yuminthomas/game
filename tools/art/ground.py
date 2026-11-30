"""바닥·지형 타일 (16×16, docs/ART_STYLE.md 5장, 원칙 0: 경계는 수평·수직, 직각으로 꺾임).

grass.png (64×16)       : 풀 바탕 4변형. 넓게 거의 한 색, 변형은 아주 드문 작은 직사각형 무늬만 다르다
wang_<층>.png (256×64)  : 코너 오토타일. 가로 = 마스크 0~15 (왼위1 오위2 오아래4 왼아래8), 세로 = 변형 4
  meadow : 숲 바닥 (한 단계 어두운 청록, 넓은 영역에만)
  dirt   : 흙길 (먼지 낀 모브), 풀이 직사각형 덩어리로 먹어 들어감
  stone  : 갈라진 돌바닥 (폐허 광장·돌길)
  water  : 빛나는 물 (안쪽 청백 빛, 물가 짙은 둑 + 밝은 테두리, 수평 물결 막대)
  face   : 절벽 옆면 (짙은 남색 + 수평 돌 줄무늬 + 수직으로 늘어진 덩굴)
  rim    : 높은 땅 윗면 (한 단계 밝게, 남·동·서 가장자리 밝은 입술)
  void   : 낭떠러지 (깊은 남색, 가장자리 단)
경계 만들기: 칸을 네 사분면으로 나눠 꼭짓점 값대로 채우고, 사분면 경계선(x=8, y=8)을 구간마다 정수만큼 밀어
직선으로 달리다 직각으로 꺾이는 경계를 만든다. 칸 가장자리 2px 안에서는 밀지 않아 이웃 타일과 이음매가 맞는다.
"""
import numpy as np

from lib import Canvas, col, distance, rng_for, runs, save

T = 16
ROWS = 4


def offsets(rng, amp):
    """길이 16 의 계단 오프셋 (구간마다 정수, 칸 가장자리 근처는 0)."""
    out = np.zeros(T, int)
    x = 0
    for L in runs(rng, T, 2, 6):
        v = int(rng.integers(-amp, amp + 1))
        out[x:x + L] = v
        x += L
    out[:2] = 0; out[-2:] = 0
    # 3·4번째 칸은 반만 (가장자리 쪽으로 서서히)
    out[2] = int(np.clip(out[2], -1, 1)); out[-3] = int(np.clip(out[-3], -1, 1))
    return out


def inside_mask(mbits, rng, amp=3):
    tl, tr, br, bl = [(mbits >> i) & 1 for i in (0, 1, 2, 3)]
    dx = offsets(rng, amp)      # 세로 경계(x=8)를 행 y 마다 미는 양
    dy = offsets(rng, amp)      # 가로 경계(y=8)를 열 x 마다 미는 양
    yy, xx = np.mgrid[0:T, 0:T]
    left = xx < 8 + dx[yy]
    upper = yy < 8 + dy[xx]
    q = np.where(upper, np.where(left, tl, tr), np.where(left, bl, br))
    return q.astype(bool)


def put(cv, ox, oy, m, name, h=None):
    ys, xs = np.nonzero(m)
    cv.rgb[oy + ys, ox + xs] = col(name)
    cv.alpha[oy + ys, ox + xs] = True
    if h is not None: cv.height[oy + ys, ox + xs] = h


def rect(cv, ox, oy, inside, x, y, w, h, name, only_inside=True, hgt=None):
    m = np.zeros((T, T), bool)
    m[max(0, y):min(T, y + h), max(0, x):min(T, x + w)] = True
    if only_inside: m &= inside
    put(cv, ox, oy, m, name, hgt)


def edges(inside):
    """안쪽 가장자리 (칸 바깥은 같은 값이 이어진다고 본다)."""
    p = np.pad(inside, 1, mode="edge")
    up = inside & ~p[:-2, 1:-1]
    down = inside & ~p[2:, 1:-1]
    left = inside & ~p[1:-1, :-2]
    right = inside & ~p[1:-1, 2:]
    return up, down, left, right


def wang(kind, painter, amp=3):
    cv = Canvas(T * 16, T * ROWS)
    for row in range(ROWS):
        for mbits in range(1, 16):
            rng = rng_for("wang6", kind, mbits, row)
            inside = inside_mask(mbits, rng, amp)
            d_in = distance(np.pad(inside, 4, mode="edge"))[4:-4, 4:-4]
            painter(cv, mbits * T, row * T, inside, d_in, rng, row, mbits)
    return cv


# ---------------------------------------------------------------- 풀 바탕
def grass():
    cv = Canvas(T * 4, T)
    cv.fill(np.ones((T, T * 4), bool), "T2", 0.0)
    marks = [[], [(3, 10, 1, 2, "T1")], [(10, 5, 2, 1, "T3")], [(6, 12, 2, 1, "T1"), (12, 3, 1, 2, "T1")]]
    for i, mk in enumerate(marks):
        for (x, y, w, h, c) in mk:
            cv.rgb[y:y + h, i * T + x:i * T + x + w] = col(c)
    return cv


# ---------------------------------------------------------------- 층별 칠하기
def p_meadow(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "T1", 0.0)
    if row == 1 and mb == 15: rect(cv, ox, oy, inside, 9, 6, 2, 1, "T0")


def p_dirt(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "E3", 0.0)
    up, down, left, right = edges(inside)
    put(cv, ox, oy, up | left, "E2", 0.0)          # 풀과 닿는 위·왼쪽 가장자리는 그늘
    # 풀이 직사각형 덩어리로 먹어 들어옴 (가장자리에서만)
    e = up | down | left | right
    ys, xs = np.nonzero(e)
    for j in rng.permutation(len(ys))[: max(0, len(ys) // 7)]:
        w, h = [(2, 1), (3, 1), (1, 2), (2, 2)][rng.integers(0, 4)]
        rect(cv, ox, oy, inside, int(xs[j]) - (w if left[ys[j], xs[j]] else 0), int(ys[j]) - (h - 1 if down[ys[j], xs[j]] else 0), w, h, "T2")
    if mb == 15 and rng.random() < 0.5:            # 드문 자갈 (2×1 + 그늘)
        x, y = int(rng.integers(3, 12)), int(rng.integers(3, 12))
        rect(cv, ox, oy, inside, x, y, 2, 1, "E4"); rect(cv, ox, oy, inside, x, y + 1, 2, 1, "E2")


def p_stone(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "S2", 0.0)
    if rng.random() < 0.75:                        # 판석 줄눈: 칸마다 다른 위치, 없는 칸도
        jy = int(rng.integers(4, 12))
        rect(cv, ox, oy, inside, 0, jy, T, 1, "S1", hgt=-0.2)
        rect(cv, ox, oy, inside, 0, jy + 1, T, 1, "S3")
        if rng.random() < 0.6:
            jx = int(rng.integers(3, 13)); rect(cv, ox, oy, inside, jx, 0, 1, jy, "S1", hgt=-0.2)
        if rng.random() < 0.6:
            jx = int(rng.integers(3, 13)); rect(cv, ox, oy, inside, jx, jy + 1, 1, T - jy - 1, "S1", hgt=-0.2)
    if rng.random() < 0.45:                        # 금: 직각으로 꺾이는 선
        x, y = int(rng.integers(2, 10)), int(rng.integers(2, 8))
        a, b = int(rng.integers(2, 5)), int(rng.integers(2, 5))
        rect(cv, ox, oy, inside, x, y, a, 1, "S1", hgt=-0.2)
        rect(cv, ox, oy, inside, x + a - 1, y, 1, b, "S1", hgt=-0.2)
    if rng.random() < 0.2:                         # 깨져 나간 조각
        x, y = int(rng.integers(2, 11)), int(rng.integers(2, 11))
        rect(cv, ox, oy, inside, x, y, 3, 2, "E2", hgt=-0.3)
    if rng.random() < 0.3:                         # 틈새 이끼
        x, y = int(rng.integers(2, 13)), int(rng.integers(2, 13))
        rect(cv, ox, oy, inside, x, y, 2, 1, "T3")
    up, down, left, right = edges(inside)
    put(cv, ox, oy, down | right, "S1", -0.2)


def p_water(cv, ox, oy, inside, d, rng, row, mb):
    """빛나는 물: 몸통은 밝은 청색(빛이 흘러나옴), 둑은 짙은 남색, 그 안쪽 한 줄은 어두운 띠. 무늬는 셰이더가 더한다."""
    put(cv, ox, oy, inside, "B3", -0.5)
    put(cv, ox, oy, inside & (d == 2), "B2", -0.4)
    up, down, left, right = edges(inside)
    put(cv, ox, oy, up | down | left | right, "D2", -0.3)     # 짙은 둑
    put(cv, ox, oy, down & inside, "B1", -0.3)                # 아래 둑은 물빛이 비친 청색
    for _ in range(int(rng.integers(1, 3))):                  # 수평 물결 막대 (고정)
        x, y = int(rng.integers(2, 11)), int(rng.integers(3, 13))
        rect(cv, ox, oy, inside & (d >= 3), x, y, int(rng.integers(2, 5)), 1, "B4", hgt=-0.5)


def p_face(cv, ox, oy, inside, d, rng, row, mb):
    """절벽 옆면: 짙은 남색 + 수평 돌 줄무늬(돌 블록) + 수직으로 늘어진 덩굴·이끼"""
    put(cv, ox, oy, inside, "D2", 0.6)
    up, down, left, right = edges(inside)
    for y in (4, 9, 13):                            # 수평 돌 줄 (구간마다 끊김)
        x = 0
        for L in runs(rng, T, 3, 7):
            if rng.random() < 0.8: rect(cv, ox, oy, inside, x, y + int(rng.integers(0, 2)), L - 1, 1, "D1", hgt=0.5)
            x += L
    put(cv, ox, oy, up, "D3", 0.7)                  # 맨 윗줄 (높은 땅과 만나는 곳)
    for _ in range(int(rng.integers(1, 3))):        # 늘어진 덩굴: 수직 막대, 끝만 한 칸 옆으로
        x, L = int(rng.integers(1, 15)), int(rng.integers(3, 10))
        rect(cv, ox, oy, inside, x, 0, 1, L, "T2", hgt=0.7)
        rect(cv, ox, oy, inside, x + (1 if rng.random() < 0.5 else -1), L - 1, 1, 1, "T3", hgt=0.7)
    put(cv, ox, oy, down, "D0", 0.4)                # 땅과 만나는 아래 끝 그늘


def p_rim(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "T3", 1.0)
    up, down, left, right = edges(inside)
    put(cv, ox, oy, down | left | right, "T5", 1.2)
    if mb == 15 and rng.random() < 0.3:
        rect(cv, ox, oy, inside, int(rng.integers(3, 12)), int(rng.integers(3, 12)), 2, 1, "T4")


def p_void(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "D0", -1.0)
    put(cv, ox, oy, inside & (d == 1), "S1", -0.2)
    put(cv, ox, oy, inside & (d == 2), "D2", -0.6)
    put(cv, ox, oy, inside & (d == 3), "D1", -0.8)


PAINTERS = {"meadow": (p_meadow, 3), "dirt": (p_dirt, 3), "stone": (p_stone, 2), "water": (p_water, 3),
            "face": (p_face, 2), "rim": (p_rim, 2), "void": (p_void, 3)}


def build():
    save(grass(), "tiles/grass")
    for k, (fn, amp) in PAINTERS.items():
        save(wang(k, fn, amp), f"tiles/wang_{k}")
    return 1 + len(PAINTERS)


if __name__ == "__main__":
    print("ground:", build())

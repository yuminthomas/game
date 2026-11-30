"""바닥·지형 타일 (16×16, docs/ART_STYLE.md 1-4, 원칙 0: 경계는 수평·수직, 직각으로 꺾임). 7단계: 층마다 평평한 한 색.

grass.png (64×16)       : 풀 바탕 4변형. 넓게 거의 한 색, 변형은 아주 드문 작은 직사각형 무늬만 다르다
wang_<층>.png (256×64)  : 코너 오토타일. 가로 = 마스크 0~15 (왼위1 오위2 오아래4 왼아래8), 세로 = 변형 4
  meadow : 숲 바닥 (한 단계 어두운 청록, 넓은 영역에만)
  dirt   : 흙길 (먼지 낀 모브), 풀이 직사각형 덩어리로 먹어 들어감
  stone  : 갈라진 돌바닥 (폐허 광장·돌길)
  water  : 빛나는 물 (안쪽 청백 빛, 물가 짙은 둑 + 밝은 테두리, 수평 물결 막대)
  face   : 절벽 옆면 (짙은 남색 + 수평 돌 줄무늬 + 수직으로 늘어진 덩굴)
  rim    : 높은 땅 윗면 (한 단계 밝게, 남·동·서 가장자리 밝은 입술)
  void   : 낭떠러지 (깊은 남색, 가장자리 단)
경계 만들기: 칸을 네 사분면으로 나눠 꼭짓점 값대로 채운다. 11단계 [2]: 사분면 경계선(x=8, y=8)을 밀지 않아
경계는 완전한 수평·수직 직선, 꺾이는 곳만 직각 (픽셀 톱니 없음). 큰 꺾임은 구역 설계(ZoneBuilder)가 칸 단위로 만든다.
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
    """7단계: 넓은 영역이 거의 한 색 — 네 변형 모두 같은 평평한 색 (변화는 작은 상자 오브젝트로 준다)."""
    cv = Canvas(T * 4, T)
    cv.fill(np.ones((T, T * 4), bool), "T2", 0.0)
    return cv


# ---------------------------------------------------------------- 층별 칠하기 (7단계: 층마다 한 색, 무늬 없음)
def p_meadow(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "T1", 0.0)


def p_dirt(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "E3", 0.0)


def p_stone(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "S2", 0.0)


def p_water(cv, ox, oy, inside, d, rng, row, mb):
    """빛나는 물: 평평한 한 색 + 둑 1px (물결·반짝임 막대는 셰이더가 그린다)."""
    put(cv, ox, oy, inside, "B3", -0.5)
    up, down, left, right = edges(inside)
    put(cv, ox, oy, up | down | left | right, "D2", -0.3)


def p_face(cv, ox, oy, inside, d, rng, row, mb):
    """절벽 옆면 = 큰 상자의 앞면: 어두운 남색 한 색."""
    put(cv, ox, oy, inside, "D2", 0.6)


def p_rim(cv, ox, oy, inside, d, rng, row, mb):
    """높은 땅 윗면 = 바닥색 그대로 (상자 윗면)."""
    put(cv, ox, oy, inside, "T2", 1.0)


def p_void(cv, ox, oy, inside, d, rng, row, mb):
    """낭떠러지: 가장자리 2px 만 남색 턱, 안쪽은 비워 둔다 → 아래의 원경 층(먼 유적 실루엣·안개)이 보인다 (7단계 [8])."""
    put(cv, ox, oy, inside & (d <= 2), "D0", -1.0)


# 11단계 [2]: 모든 층 경계 흔들기 0 (완전한 직선)
PAINTERS = {"meadow": (p_meadow, 0), "dirt": (p_dirt, 0), "stone": (p_stone, 0), "water": (p_water, 0),
            "face": (p_face, 0), "rim": (p_rim, 0), "void": (p_void, 0)}


def build():
    save(grass(), "tiles/grass")
    for k, (fn, amp) in PAINTERS.items():
        save(wang(k, fn, amp), f"tiles/wang_{k}")
    return 1 + len(PAINTERS)


if __name__ == "__main__":
    print("ground:", build())

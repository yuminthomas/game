"""바닥·지형 타일 (16×16, docs/ART_STYLE.md 1-4, 원칙 0: 경계는 수평·수직, 직각으로 꺾임). 7단계: 층마다 평평한 한 색.

grass.png (64×16)       : 풀 바탕 4변형. 넓게 거의 한 색, 변형은 아주 드문 작은 직사각형 무늬만 다르다
wang_<층>.png (256×64)  : 코너 오토타일. 가로 = 마스크 0~15 (왼위1 오위2 오아래4 왼아래8), 세로 = 변형 4
  meadow : 숲 바닥 (한 단계 어두운 청록, 넓은 영역에만)
  dirt   : 흙길 (먼지 낀 모브), 풀이 직사각형 덩어리로 먹어 들어감
  stone  : 갈라진 돌바닥 (폐허 광장·돌길)
  water  : 빛나는 물 (평평한 청백, 물결은 셰이더). 행 0~3 = 맞닿은 땅(풀·숲 바닥·흙·돌)의 젖은 2px 띠 (12단계)
  face   : 절벽 옆면 (짙은 남색 + 수평 돌 줄무늬 + 수직으로 늘어진 덩굴)
  rim    : 높은 땅 윗면 (한 단계 밝게, 남·동·서 가장자리 밝은 입술)
  void   : 낭떠러지 (깊은 남색, 가장자리 단)
경계 만들기: 칸을 네 사분면으로 나눠 꼭짓점 값대로 채운다. 경계는 수평·수직 직선, 꺾이는 곳만 직각. 큰 꺾임은 구역 설계(ZoneBuilder)가
칸 단위로 만들고, 14단계 [2]부터 긴 직선 중간중간 1~2px 짧은 턱(3~8px)을 드문드문 (notch, 물·흙·돌·숲 바닥만).
"""
import numpy as np

from lib import Canvas, col, distance, rng_for, runs, save

T = 16
ROWS = 4


def notch(rng, amp):
    """14단계 [2]: 경계 한 토막(16px)에 드문드문 짧은 턱 하나 — 절반 정도의 토막에만, 길이 3~8px·깊이 1~2px(들어가거나 나옴),
    위치는 제각각. 칸 가장자리 2px 안쪽에서만이라 이웃 타일과 이음매가 맞는다. 일정한 톱니·촘촘한 지그재그 없음."""
    out = np.zeros(T, int)
    if amp <= 0 or rng.random() < NOTCH_SKIP:
        return out
    L = int(rng.integers(3, 9))
    a = int(rng.integers(2, T - 2 - L + 1))
    depth = int(rng.choice([-2, -1, -1, 1, 1, 2]))
    out[a:a + L] = depth
    return out


NOTCH_SKIP = 0.5            # (decided) 경계 토막 중 턱이 없는 비율


def offsets(rng, amp):
    """길이 16 의 계단 오프셋 (구간마다 정수, 칸 가장자리 근처는 0). 11단계부터 쓰지 않음 (완전한 직선 → 14단계 notch)."""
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
    dx = notch(rng, amp)        # 세로 경계(x=8)를 행 y 마다 미는 양
    dy = notch(rng, amp)        # 가로 경계(y=8)를 열 x 마다 미는 양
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


def wang(kind, painter, amp=3, rows=ROWS):
    cv = Canvas(T * 16, T * rows)
    for row in range(rows):
        for mbits in range(1, 16):
            rng = rng_for("wang6", kind, mbits, row)
            inside = inside_mask(mbits, rng, amp)
            d_in = distance(np.pad(inside, 4, mode="edge"))[4:-4, 4:-4]
            painter(cv, mbits * T, row * T, inside, d_in, rng, row, mbits)
    return cv


# ---------------------------------------------------------------- 풀 바탕
def grass():
    """넓은 영역이 거의 한 색. 12단계 [3]: 변형 0 은 무늬 없음, 1~3 에만 아주 작은 무늬 — 구역 생성기가 몇 군데 작은 무리로만 쓴다.
    1: 잡초 포기 둘 (2~3px 직각 'ㄴ' 모양, 한 단계 어둡게·밝게)  2: 들꽃 점 (흰·연분홍 1~2px)  3: 잡초 하나 + 연노랑 점."""
    cv = Canvas(T * 4, T)
    cv.fill(np.ones((T, T * 4), bool), "T2", 0.0)

    def px(x, y, w, h, c):
        cv.rgb[y:y + h, x:x + w] = col(c)

    def weed(x, y):                       # 직각 잡초 포기: 세로 2px + 옆 1px (어둡게), 끝 1px 밝게
        px(x, y, 1, 2, "T1"); px(x + 1, y + 1, 1, 1, "T1"); px(x, y, 1, 1, "T3")
    o = T                                 # 13단계 [1]: 들꽃 점은 1px, 잡초 포기는 2~3px
    weed(o + 3, 4); weed(o + 11, 11)
    o = T * 2
    px(o + 4, 5, 1, 1, "S6"); px(o + 11, 3, 1, 1, "P4"); px(o + 8, 12, 1, 1, "S6")
    o = T * 3
    weed(o + 5, 9); px(o + 12, 4, 1, 1, "F4"); px(o + 2, 13, 1, 1, "P4")
    return cv


# ---------------------------------------------------------------- 층별 칠하기 (7단계: 층마다 한 색, 무늬 없음)
def p_meadow(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "T1", 0.0)


def p_dirt(cv, ox, oy, inside, d, rng, row, mb):
    """흙길 한 색. 12단계 [3]: 변형(행) 1~3 에만 작은 돌(2~3px 상자: 윗면 밝게·앞면 어둡게)과 살짝 진한 흙 점 — 가장자리 2px 안쪽에만."""
    put(cv, ox, oy, inside, "E3", 0.0)
    if row == 0: return
    ok = inside & (d >= 2)                     # 13단계: 가장자리 2px 안쪽부터 (가장자리 타일은 생성기가 무늬 행을 더 자주 고른다)
    marks = {1: [("stone", 4, 5), ("dot", 11, 10)], 2: [("dot", 5, 11), ("dot", 9, 4), ("stone", 11, 8)], 3: [("stone", 6, 7), ("dot", 12, 3)]}[row]
    for kind, x, y in marks:
        if kind == "dot":
            if ok[y, x]: put(cv, ox, oy, _one(x, y, 1, 1), "E2", 0.0)
        else:
            w = 3 if kind == "stone3" else 2
            if ok[y:y + 2, x:x + w].all():
                put(cv, ox, oy, _one(x, y, w, 1), "E4", 0.2)       # 윗면
                put(cv, ox, oy, _one(x, y + 1, w, 1), "E2", 0.1)   # 앞면


def _one(x, y, w, h):
    m = np.zeros((T, T), bool)
    m[y:y + h, x:x + w] = True
    return m


# 13단계 [1] 돌바닥: 크기가 제각각인 돌판 (행 = 변형 4개, 구역 생성기가 칸마다 섞는다). 돌판마다 위·왼쪽 변에 이음매를 그려
# 이웃 타일의 오른쪽·아래 변과 이어진다. 이음매는 바닥(S2)보다 한 단계 어두운 1px 직선(S1), 군데군데 금 간 선·깨진 모서리·틈의 청록 이끼 점.
# 일부 변형은 위 이음매를 반만 그려 위 타일의 돌판과 이어져 길쭉한 돌판이 생긴다 (16px 격자가 덜 드러나게).
STONE_SLABS = [                                     # 14단계 [1]: 돌판 셋 (이음매 선을 약 2/3 로)
    [(0, 0, 10, 16), (10, 0, 6, 7), (10, 7, 6, 9)],
    [(0, 0, 16, 8), (0, 8, 12, 8), (12, 8, 4, 8)],
    [(0, 0, 8, 10), (8, 0, 8, 16), (0, 10, 8, 6)],
    [(0, 0, 12, 7), (12, 0, 4, 16), (0, 7, 12, 9)],
]
STONE_TOP_SKIP = {0: (0, 10), 2: (8, 16), 3: (0, 6)}   # 변형별로 위 이음매를 그리지 않는 x 구간
STONE_MARKS = {                                     # (종류, x, y): 금 간 선·깨진 모서리·이끼 점 — 14단계: 더 드물게 (변형 둘에 하나씩)
    0: [],
    1: [("crack", 4, 12)],
    2: [],
    3: [("moss", 12, 7)],
}


def p_stone(cv, ox, oy, inside, d, rng, row, mb):
    put(cv, ox, oy, inside, "S2", 0.0)
    joint = np.zeros((T, T), bool)
    for (x, y, w, h) in STONE_SLABS[row]:
        joint[y, x:x + w] = True
        joint[y:y + h, x] = True
    if row in STONE_TOP_SKIP:
        a, b = STONE_TOP_SKIP[row]
        joint[0, a:b] = False
    marks_moss = np.zeros((T, T), bool)
    for kind, x, y in STONE_MARKS[row]:
        if kind == "crack":                         # 금: 2px 가로 + 2px 세로 (직각으로 꺾임)
            joint[y, x:x + 2] = True; joint[y:y + 2, x + 1] = True
        elif kind == "chip":                        # 깨진 모서리: 돌판 모서리 2×1 이 한 단계 어두움
            joint[y, x:x + 2] = True
        elif kind == "moss":
            marks_moss[y, x] = True
    put(cv, ox, oy, inside & joint & ~marks_moss, "S1", -0.1)
    put(cv, ox, oy, inside & marks_moss, "T3", 0.0)


# 12단계 [7]: 물가는 검은 둑 선 대신 '물과 맞닿은 땅'이 젖어 한 단계 진해진 2px 띠. 행 = 맞닿은 땅 종류 (구역 생성기가 고름)
SHORE = {0: "W0", 1: "W1", 2: "W2", 3: "W3"}      # 풀·숲 바닥·흙·돌의 젖은 색 (palette W: 각 땅 색보다 살짝 진하게)
SHORE_W = 2


def p_water(cv, ox, oy, inside, d, rng, row, mb):
    """빛나는 물: 평평한 한 색 (물결·반짝임 막대는 셰이더가 그린다). 물 밖 2px 땅에 젖은 땅 띠 (정사각 팽창이라 모서리도 직각)."""
    put(cv, ox, oy, inside, "B3", -0.5)
    p = np.pad(inside, SHORE_W, mode="edge")
    grown = np.zeros_like(inside)
    for dy in range(-SHORE_W, SHORE_W + 1):
        for dx in range(-SHORE_W, SHORE_W + 1):
            grown |= p[SHORE_W + dy:SHORE_W + dy + T, SHORE_W + dx:SHORE_W + dx + T]
    put(cv, ox, oy, grown & ~inside, SHORE[row], 0.0)
    # 노멀은 평평하게: 높이 차(물 -0.5 / 땅 0)로 만든 비탈 노멀이 광원에서 검은 선처럼 어두워지던 문제
    m = grown | inside
    cv.nrm[oy:oy + T, ox:ox + T][m] = (0.0, 0.0, 1.0)


# 14단계 [6] 단차 (HLD 식): 윗면 가장자리 밝은 1px 테두리, 옆벽은 윗면보다 확실히 어두운 한 색 + 가로 돌 줄 둘(군데군데 세로 이음매),
# 옆벽 아래 바닥에 짧은 어두운 그늘 3px (행 = 아래 땅 종류: 풀·숲 바닥·흙·돌의 젖은 색과 같은 한 단계 진한 색).
# 옆벽 높이는 face_h 2칸 = 32px 로 모든 곳이 같고, 돌 줄은 옆벽 맨 위에서 11·20px (꽉 찬 세로 열에만 그려 높이가 같다).
FACE, FACE_LINE, RIM_TOP, RIM_EDGE = "T1", "T0", "T2", "T4"
FACE_SHADE_ROW = 4            # 그늘은 따로 5번째 행(흰 가림막) → 구역의 FaceShade 층이 반투명 어두운 색으로 곱해 어떤 땅 위에서도 맞는 색
FACE_LINES = (3, 12)          # 꽉 찬 옆벽 칸(위아래 모두 옆벽) 안의 줄 위치 = 옆벽 맨 위에서 11·20px
FACE_SHADE_H = 3


def _flat(cv, ox, oy, m):
    """평평한 노멀 (타일 경계마다 노멀이 꺾여 윗면 가장자리에 16px 간격 눈금이 보이던 문제)."""
    cv.nrm[oy:oy + T, ox:ox + T][m] = (0.0, 0.0, 1.0)


def p_face(cv, ox, oy, inside, d, rng, row, mb):
    """절벽 옆면 = 큰 상자의 앞면: 윗면(T2)보다 한 단계 어두운 청록 + 가로 돌 줄 둘. 행 4 = 아래 바닥 그늘 가림막."""
    if row == FACE_SHADE_ROW:
        shade = np.zeros((T, T), bool)
        for k in range(1, FACE_SHADE_H + 1):
            shade[k:, :] |= inside[:-k, :]
        put(cv, ox, oy, shade & ~inside, "S6", 0.0)
        _flat(cv, ox, oy, shade & ~inside)
        return
    put(cv, ox, oy, inside, FACE, 0.6)
    full = inside[0, :] & inside[T - 1, :]                 # 위아래가 모두 옆벽인 열 (옆벽 가운데 줄 칸)
    line = np.zeros((T, T), bool)
    for y in FACE_LINES:
        line[y, :] = full
    # 줄 사이 세로 이음매: 칸마다 0~2개, 위치 제각각 (벽돌처럼 엇갈림)
    for _ in range(int(rng.integers(0, 3))):
        x = int(rng.integers(1, T - 1))
        if full[x]:
            if rng.random() < 0.5: line[FACE_LINES[0] + 1:FACE_LINES[1], x] = True
            else: line[FACE_LINES[1] + 1:T, x] = True
    put(cv, ox, oy, inside & line, FACE_LINE, 0.5)
    _flat(cv, ox, oy, inside)


def p_rim(cv, ox, oy, inside, d, rng, row, mb):
    """높은 땅 윗면 = 바닥색 그대로 (상자 윗면) + 가장자리 밝은 1px 테두리."""
    put(cv, ox, oy, inside, RIM_TOP, 1.0)
    up, down, left, right = edges(inside)
    put(cv, ox, oy, up | down | left | right, RIM_EDGE, 1.0)
    _flat(cv, ox, oy, inside)


def p_void(cv, ox, oy, inside, d, rng, row, mb):
    """낭떠러지: 가장자리 2px 만 남색 턱, 안쪽은 비워 둔다 → 아래의 원경 층(먼 유적 실루엣·안개)이 보인다 (7단계 [8])."""
    put(cv, ox, oy, inside & (d <= 2), "D0", -1.0)


# 11단계 [2]: 모든 층 경계 흔들기 0 (완전한 직선)
# 14단계 [2]: 물·흙·돌·숲 바닥 경계에만 드문드문 짧은 턱 (1 = 켬). 절벽(옆면·윗면·낭떠러지)은 곧게
PAINTERS = {"meadow": (p_meadow, 1), "dirt": (p_dirt, 1), "stone": (p_stone, 1), "water": (p_water, 1),
            "face": (p_face, 0), "rim": (p_rim, 0), "void": (p_void, 0)}


def build():
    save(grass(), "tiles/grass")
    for k, (fn, amp) in PAINTERS.items():
        save(wang(k, fn, amp, ROWS + 1 if k == "face" else ROWS), f"tiles/wang_{k}")
    return 1 + len(PAINTERS)


if __name__ == "__main__":
    print("ground:", build())

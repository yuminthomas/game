"""폐허·소품 (docs/ART_STYLE.md 6장, 원칙 0: 직사각형 블록, 부서진 면은 계단).

모두 3/4 시점: 윗면(밝게) + 앞면(수평 돌 줄·엇갈린 줄눈) + 오른쪽 그늘 + 바닥 그늘. 이끼·덩굴·틈새 분홍 꽃.
props/ 아래에 만든다. 이름과 쓰임은 build() 목록.
"""
import numpy as np

from lib import Canvas, col, ortho_blob, rng_for, runs, save

S_TOP, S_TOP_HI, S_FRONT, S_JOINT, S_SHADE, S_DARK = "S3", "S4", "S2", "S1", "S1", "S0"


def R(cv, x, y, w, h, c, hgt=1.0):
    x, y, w, h = int(x), int(y), int(w), int(h)
    x0, y0, x1, y1 = max(0, x), max(0, y), min(cv.w, x + w), min(cv.h, y + h)
    if x1 <= x0 or y1 <= y0: return
    cv.rgb[y0:y1, x0:x1] = col(c)
    cv.alpha[y0:y1, x0:x1] = True
    cv.height[y0:y1, x0:x1] = hgt


def block(cv, rng, x, y, w, top, front, broken=0, moss=0.3, vines=0.3, flowers=0.2, light=False):
    """돌 블록 하나 (x, y = 윗면 왼쪽 위). broken: 위 모서리를 계단으로 깎는 정도."""
    R(cv, x, y, w, top, S_TOP_HI if light else S_TOP, 2.0)
    R(cv, x, y, w, 1, S_TOP_HI if not light else "S5", 2.2)
    fy = y + top
    R(cv, x, fy, w, front, S_FRONT, 1.0)
    # 수평 돌 줄 + 엇갈린 줄눈
    row = 0
    yy = fy + int(rng.integers(3, 6))
    while yy < fy + front - 1:
        R(cv, x, yy, w, 1, S_JOINT, 0.8)
        xx = x + (int(rng.integers(2, 6)) if row % 2 else int(rng.integers(5, 9)))
        prev = fy if row == 0 else yy - 4
        while xx < x + w - 2:
            R(cv, xx, max(fy, yy - 4), 1, 4, S_JOINT, 0.8)
            xx += int(rng.integers(6, 11))
        row += 1
        yy += int(rng.integers(4, 6))
    R(cv, x + w - 1, y, 1, top + front, S_SHADE, 0.9)          # 오른쪽 그늘
    R(cv, x, fy + front - 1, w, 1, S_DARK, 0.5)                # 바닥 그늘
    R(cv, x, fy, w, 1, S_DARK, 0.9)                            # 윗면·앞면 경계
    # 부서진 위 모서리: 계단으로 깎음 (윗면이 비고 앞면 위가 드러남)
    if broken > 0:
        cx = x + (0 if rng.random() < 0.5 else w)
        sx = x
        for L in runs(rng, w, 3, 8):
            d = int(rng.integers(0, int(broken * top) + 2)) if rng.random() < broken else 0
            if d > 0:
                cv.alpha[y:y + d, sx:sx + L] = False
                R(cv, sx, y + d, L, 1, S_TOP_HI, 2.0)
            sx += L
    # 금: ㄱ자
    if front > 6 and rng.random() < 0.6:
        cx, cy = x + int(rng.integers(2, max(3, w - 6))), fy + int(rng.integers(2, max(3, front - 4)))
        a, b = int(rng.integers(2, 5)), int(rng.integers(2, 4))
        R(cv, cx, cy, a, 1, S_DARK, 0.7); R(cv, cx + a - 1, cy, 1, b, S_DARK, 0.7)
    # 이끼: 윗면 가장자리 직사각형, 덩굴: 앞면으로 수직으로 늘어짐
    if rng.random() < moss:
        mx = x + int(rng.integers(0, max(1, w - 4))); mw = int(rng.integers(3, 8))
        R(cv, mx, y, min(mw, x + w - mx), 2, "T3", 2.1); R(cv, mx, y, min(mw, x + w - mx), 1, "T4", 2.1)
    if rng.random() < vines:
        vx = x + int(rng.integers(1, max(2, w - 2)))
        L = int(rng.integers(3, max(4, front)))
        R(cv, vx, fy, 1, L, "T2", 1.2); R(cv, vx + (1 if rng.random() < 0.5 else -1), fy + L - 1, 1, 1, "T3", 1.2)
    if rng.random() < flowers:
        fx, fy2 = x + int(rng.integers(1, max(2, w - 3))), fy + front - 3
        R(cv, fx, fy2, 2, 1, "P3", 1.1); R(cv, fx, fy2 + 1, 1, 1, "T2", 1.1)


def ground_moss(cv, rng, x0, x1, y):
    """밑동 둘레 풀 막대."""
    for x in range(int(x0), int(x1)):
        if rng.random() < 0.3:
            L = int(rng.integers(1, 4))
            R(cv, x, y - L, 1, L, "T3" if rng.random() < 0.5 else "T2", 0.4)


# ---------------------------------------------------------------- 폐허
def ruin_wall(v):
    rng = rng_for("wall7", v)
    W = [40, 56, 32, 48][v]
    cv = Canvas(W + 2, 40)
    x = 1
    for L in runs(rng, W, 6, 14):
        h = int(rng.integers(10, 28))
        block(cv, rng, x, 37 - h - 5, L, 5, h, broken=0.6, moss=0.4, vines=0.3)
        x += L
    ground_moss(cv, rng, 0, W, 39)
    return cv


def ruin_house(v):
    """지붕이 무너진 돌집: 뒷벽(높게) + 양 옆벽(윗면이 아래로 이어짐) + 앞벽(낮고 문 틈) + 안쪽 바닥(풀)."""
    rng = rng_for("house7", v)
    W, D = [(64, 30), (80, 34), (56, 28), (72, 40)][v]
    back_h = int(rng.integers(18, 28))
    H = D + back_h + 14
    cv = Canvas(W + 2, H)
    wall_t = 5
    # 안쪽 바닥 (돌·풀)
    R(cv, 1 + wall_t, back_h + 5, W - 2 * wall_t, D - 4, "T2", 0.1)
    for i in range(int(W * D / 120)):
        R(cv, int(rng.integers(wall_t + 2, W - wall_t - 3)), int(rng.integers(back_h + 6, back_h + D - 2)), int(rng.integers(2, 5)), 1, "T1", 0.1)
    # 뒷벽: 부서진 높이를 구간마다
    x = 1
    for L in runs(rng, W, 6, 12):
        h = back_h - int(rng.integers(0, back_h // 2)) if rng.random() < 0.5 else back_h
        block(cv, rng, x, back_h + 5 - h, L, 4, h, broken=0.5, moss=0.4, vines=0.35)
        x += L
    # 옆벽: 윗면 띠가 아래로 이어진다 (위에서 본 벽 두께)
    for sx in (1, W - wall_t + 1):
        R(cv, sx, back_h + 4, wall_t, D - 2, S_TOP, 2.0)
        R(cv, sx, back_h + 4, 1, D - 2, S_TOP_HI, 2.1)
        R(cv, sx + wall_t - 1, back_h + 4, 1, D - 2, S_SHADE, 1.9)
        # 무너진 구간 (계단으로 끊김)
        if rng.random() < 0.6:
            gy = back_h + 6 + int(rng.integers(2, max(3, D - 12)))
            gl = int(rng.integers(4, 9))
            cv.alpha[gy:gy + gl, sx:sx + wall_t] = False
            R(cv, sx, gy + gl, wall_t, 1, S_TOP_HI, 2.0)
    # 앞벽: 낮고, 가운데 문 틈
    fy = back_h + D
    door_w = int(rng.integers(10, 15))
    door_x = int(W / 2 - door_w / 2 + rng.integers(-W // 6, W // 6))
    for (a, b) in ((1, door_x), (door_x + door_w, W + 1)):
        x = a
        for L in runs(rng, max(4, b - a), 5, 10):
            if x + L > b: L = b - x
            if L <= 0: break
            h = int(rng.integers(5, 11))
            block(cv, rng, x, fy + 9 - h, L, 4, h, broken=0.5, moss=0.3, vines=0.2, flowers=0.25)
            x += L
    # 안에서 자라난 작은 나무 (변형 1·3): 각진 덩어리
    if v in (1, 3):
        tx = int(W * (0.3 + rng.random() * 0.4))
        R(cv, tx, back_h - 2, 3, D - 6, "V0", 1.5)
        m = ortho_blob(cv.w, cv.h, tx - 12, back_h - 18, tx + 15, back_h + 4, rng, lo=3, hi=6, tips=0.03, notches=0.3)
        cv.fill(m, "T3", 2.5)
        yy = np.mgrid[0:cv.h, 0:cv.w][0]
        cv.rgb[m & (yy > back_h - 4)] = col("T1")
        cv.rgb[m & (yy < back_h - 14)] = col("T5")
    return cv


def arch(v):
    """아치: 두 기둥 + 계단형으로 좁아지는 윗부분 (가운데가 부서진 것도)."""
    rng = rng_for("arch7", v)
    W, H = 44 + v * 6, 52
    cv = Canvas(W, H)
    pw = 9
    for px in (1, W - pw - 1):
        block(cv, rng, px, 14, pw, 4, H - 20, broken=0.0, moss=0.4, vines=0.5)
    # 계단 아치: 안쪽으로 3단
    inner_l, inner_r = 1 + pw, W - pw - 1
    for i, (dx, hh) in enumerate([(0, 6), (3, 5), (6, 4)]):
        y = 14 - 4 + i * 3
        if v == 1 and i == 0: continue           # 가운데가 무너진 변형
        R(cv, inner_l + dx, y + 4, (inner_r - inner_l) - 2 * dx if i == 0 else 4, hh, S_FRONT, 1.0) if i else None
        if i:
            R(cv, inner_l, y + 4, dx + 2, hh, S_FRONT, 1.0)
            R(cv, inner_r - dx - 2, y + 4, dx + 2, hh, S_FRONT, 1.0)
    if v != 1:
        block(cv, rng, 1, 4, W - 2, 4, 8, broken=0.3, moss=0.5, vines=0.4)
    else:
        block(cv, rng, 1, 6, 14, 4, 7, broken=0.5); block(cv, rng, W - 15, 4, 14, 4, 8, broken=0.5)
    ground_moss(cv, rng, 0, W, H - 1)
    return cv


def pillar(v):
    rng = rng_for("pillar7", v)
    w = 10 + (v % 2) * 2
    H = [44, 32, 52, 26][v]
    cv = Canvas(w + 6, H + 3)
    # 받침
    block(cv, rng, 0, H - 8, w + 6, 3, 6, moss=0.3, vines=0.0)
    # 기둥 몸통: 마디로 쌓음, 위가 부서짐
    y = H - 8
    for L in runs(rng, H - 14, 6, 11):
        y -= L
        block(cv, rng, 3, y, w, 2, L - 2, broken=0.0, moss=0.15, vines=0.25)
    # 부서진 꼭대기: 계단 두 단
    cv.alpha[y:y + 3, 3 + w // 2:3 + w] = False
    R(cv, 3 + w // 2, y + 3, w - w // 2, 1, S_TOP_HI, 2.0)
    return cv


def pillar_fallen(v):
    rng = rng_for("fallen7", v)
    W = 46 + v * 8
    cv = Canvas(W, 18)
    x = 1
    for L in runs(rng, W - 2, 8, 14):
        block(cv, rng, x, 3 + int(rng.integers(0, 2)), L - 1, 5, 8, moss=0.5, vines=0.2)
        x += L
    ground_moss(cv, rng, 0, W, 17)
    return cv


def rubble(v):
    rng = rng_for("rubble7", v)
    W = 26 + v * 6
    cv = Canvas(W, 18)
    for i in range(4 + v):
        w = int(rng.integers(4, 10)); h = int(rng.integers(3, 6))
        x = int(rng.integers(0, W - w)); y = int(rng.integers(4, 16 - h))
        block(cv, rng, x, y, w, 2, h, moss=0.3, vines=0.0, flowers=0.1)
    return cv


def statue_aurelian():
    """젊은 아우렐리안 동상 (반쯤 부서짐): 받침 + 각진 인물 (한쪽 팔·머리 위가 깨짐)."""
    rng = rng_for("aurelian7")
    cv = Canvas(36, 64)
    block(cv, rng, 2, 46, 32, 5, 12, moss=0.6, vines=0.5, flowers=0.6, light=True)
    # 인물: 망토 자락 + 몸 + 들어 올린 팔(부러짐) + 머리
    R(cv, 9, 20, 18, 27, "S3", 2.5)            # 망토·몸
    R(cv, 9, 20, 2, 27, "S4", 2.6)
    R(cv, 24, 20, 3, 27, "S2", 2.4)
    R(cv, 7, 36, 4, 11, "S3", 2.5); R(cv, 26, 38, 3, 9, "S2", 2.4)   # 망토 끝 (계단)
    R(cv, 13, 12, 9, 9, "S4", 2.7)             # 머리 (위가 깨짐)
    cv.alpha[12:14, 18:22] = False
    R(cv, 13, 15, 9, 1, "S2", 2.6)             # 투구 눈 틈
    R(cv, 26, 14, 3, 8, "S3", 2.6)             # 들어 올린 팔 (끝이 부러짐)
    R(cv, 26, 14, 3, 1, "S4", 2.7)
    R(cv, 15, 30, 6, 2, "S2", 2.4)             # 허리띠
    for y in (24, 33, 41):
        R(cv, 12, y, 10, 1, "S2", 2.4)        # 옷 주름 (수평)
    R(cv, 10, 40, 3, 2, "T3", 2.5); R(cv, 22, 27, 2, 3, "T2", 2.5)   # 이끼
    return cv


def statue_head(v):
    """거대한 메리디안 기사 석상의 머리 조각 (반쯤 묻힘): 각진 투구, 눈 틈 하나에 결정 빛."""
    rng = rng_for("head7", v)
    W, H = 52, 46
    cv = Canvas(W, H)
    block(cv, rng, 4, 6, 44, 6, 30, broken=0.4, moss=0.6, vines=0.6, flowers=0.4)
    R(cv, 4, 22, 44, 3, "S1", 1.2)                         # 눈 틈 줄
    R(cv, 12, 22, 8, 3, "D1", 1.0)
    R(cv, 31, 22, 8, 3, "D1", 1.0)
    R(cv, 33 if v == 0 else 14, 23, 4, 1, "B4", 1.0)      # 한쪽 눈에 남은 빛
    R(cv, 24, 12, 4, 10, "S4", 2.0)                       # 투구 가운데 마루
    # 땅에 묻힌 아래쪽: 풀이 덮음
    for x in range(0, W):
        L = int(rng.integers(2, 6))
        R(cv, x, H - L, 1, L, "T2" if rng.random() < 0.6 else "T3", 0.3)
    return cv


def relic_block(v):
    """반쯤 묻힌 고대 구조물: 판석 + 새겨진 직선 무늬 (청백 빛이 새어 나옴)."""
    rng = rng_for("relic7", v)
    W = 40 + v * 8
    cv = Canvas(W, 28)
    block(cv, rng, 1, 4, W - 2, 6, 14, broken=0.4, moss=0.6, vines=0.3)
    # 새긴 무늬: ㄷ·ㄹ 같은 직선 홈
    x = 6
    while x < W - 10:
        R(cv, x, 13, 6, 1, "S1", 0.8); R(cv, x, 13, 1, 4, "S1", 0.8); R(cv, x + 5, 13, 1, 4, "S1", 0.8)
        if rng.random() < 0.4: R(cv, x + 2, 15, 2, 1, "B4", 0.8)
        x += int(rng.integers(9, 13))
    ground_moss(cv, rng, 0, W, 27)
    return cv


def fountain_dry():
    rng = rng_for("fountain7")
    cv = Canvas(48, 36)
    block(cv, rng, 2, 10, 44, 18, 8, moss=0.6, vines=0.3, flowers=0.5)
    R(cv, 7, 14, 34, 10, "E2", 0.5)                       # 마른 바닥
    R(cv, 7, 14, 34, 1, "E1", 0.5)
    for i in range(3):                                    # 바닥의 금
        x = int(rng.integers(9, 36)); R(cv, x, 17, 3, 1, "E1", 0.5); R(cv, x + 2, 17, 1, 3, "E1", 0.5)
    block(cv, rng, 20, 4, 8, 3, 13, broken=0.5, moss=0.4)  # 가운데 부러진 분수대
    return cv


def well():
    """마른 우물 (빈 우물가): 네모난 돌 둘레 + 안쪽 어둠 + 기울지 않은 부러진 기둥."""
    rng = rng_for("well7")
    cv = Canvas(32, 38)
    block(cv, rng, 2, 14, 28, 12, 9, moss=0.5, vines=0.4, flowers=0.3)
    R(cv, 7, 17, 18, 6, "D0", 0.2)
    R(cv, 7, 17, 18, 1, "D1", 0.2)
    block(cv, rng, 3, 2, 4, 2, 13, moss=0.0, vines=0.0)
    block(cv, rng, 25, 6, 4, 2, 9, broken=0.6, moss=0.0)
    R(cv, 3, 2, 18, 2, "E1", 2.2)                         # 부러진 가로대 (나무)
    return cv


def stone_table():
    """깨진 그릇이 놓인 돌 식탁."""
    rng = rng_for("table7")
    cv = Canvas(40, 26)
    block(cv, rng, 2, 6, 36, 8, 4, moss=0.3, vines=0.0)
    block(cv, rng, 5, 17, 5, 1, 8, moss=0.0, vines=0.2); block(cv, rng, 30, 17, 5, 1, 8, moss=0.0, vines=0.2)
    for (x, broken) in ((9, False), (19, True), (27, False)):
        R(cv, x, 7, 6, 3, "E3", 2.3); R(cv, x, 7, 6, 1, "E4", 2.4); R(cv, x + 1, 8, 4, 1, "E1", 2.3)
        if broken: cv.alpha[7:9, x + 4:x + 6] = False; R(cv, x + 6, 11, 2, 1, "E3", 2.0)
    return cv


def swing_frame():
    """녹슨 그네 틀 (의자는 따로 swing_seat, 혼자 흔들림)."""
    cv = Canvas(34, 40)
    for x in (2, 29):
        R(cv, x, 4, 3, 35, "E1", 1.5); R(cv, x, 4, 1, 35, "F0", 1.5)
    R(cv, 1, 3, 32, 3, "E1", 1.6); R(cv, 1, 3, 32, 1, "E2", 1.7)
    R(cv, 8, 3, 4, 1, "F0", 1.6)                           # 녹
    return cv


def swing_seat():
    cv = Canvas(12, 24)
    R(cv, 1, 0, 1, 20, "S1", 1.0); R(cv, 10, 0, 1, 20, "S1", 1.0)
    R(cv, 0, 20, 12, 2, "E2", 1.2); R(cv, 0, 20, 12, 1, "E3", 1.3)
    return cv


def laundry_posts():
    """끊어진 빨랫줄: 기둥 둘 + 한쪽만 남은 줄 (빨래는 cloth 부속)."""
    cv = Canvas(64, 34)
    for x in (2, 59):
        R(cv, x, 2, 3, 31, "E1", 1.5); R(cv, x, 2, 1, 31, "E2", 1.5)
    R(cv, 5, 4, 24, 1, "S2", 1.4)                          # 남은 줄
    R(cv, 28, 5, 1, 6, "S2", 1.4)                          # 끊어져 늘어진 끝
    return cv


def cloth(v):
    cv = Canvas(12, 16)
    c = [("P1", "P2"), ("S4", "S5"), ("B1", "B2")][v]
    R(cv, 0, 0, 11, 12, c[1], 1.0); R(cv, 0, 0, 1, 12, c[0], 1.0)
    R(cv, 8, 12, 3, 2, c[1], 1.0); R(cv, 3, 12, 2, 1, c[1], 1.0)     # 해진 끝 (직각)
    R(cv, 0, 0, 11, 1, c[0], 1.0)
    return cv


def fence_broken(v):
    rng = rng_for("fence7", v)
    W = 32
    cv = Canvas(W, 20)
    x = 1
    for L in runs(rng, W - 2, 5, 9):
        h = int(rng.integers(6, 14))
        if rng.random() < 0.8:
            R(cv, x, 19 - h, 3, h, "E2", 1.5); R(cv, x, 19 - h, 1, h, "E3", 1.5); R(cv, x + 2, 19 - h, 1, h, "E1", 1.4)
        x += L
    if v != 2:
        R(cv, 1, 10, int(W * (0.5 + 0.4 * rng.random())), 2, "E2", 1.4); R(cv, 1, 10, 10, 1, "E3", 1.4)
    return cv


def stairs(v):
    """절벽 턱을 건너는 돌계단 (위에서 아래로 디딤판 + 챌판)."""
    rng = rng_for("stairs7", v)
    W = [32, 48][v]
    cv = Canvas(W, 30)
    for i in range(4):
        y = 2 + i * 7
        R(cv, 1, y, W - 2, 4, "S3", 2.0 - i * 0.3); R(cv, 1, y, W - 2, 1, "S4", 2.1 - i * 0.3)
        R(cv, 1, y + 4, W - 2, 3, "S1", 1.6 - i * 0.3)
        if rng.random() < 0.5: R(cv, int(rng.integers(2, W - 8)), y + 1, int(rng.integers(3, 7)), 1, "T3", 2.0)
    R(cv, 0, 0, 1, 30, "S1", 1.0); R(cv, W - 1, 0, 1, 30, "S0", 1.0)
    return cv


def crystal(v):
    """빛나는 결정 무리: 각진 기둥 (게임에서 1.0 넘게 곱해 블룸)."""
    rng = rng_for("crystal7", v)
    cv = Canvas(20, 26)
    tones = [("B2", "B4", "B5"), ("B2", "B4", "B5"), ("P1", "P3", "P4"), ("B3", "T6", "T7")][v]
    for i in range(int(rng.integers(2, 5))):
        w = int(rng.integers(3, 5)); h = int(rng.integers(8, 20))
        x = int(rng.integers(1, 16 - w)); y = 25 - h
        R(cv, x, y + 2, w, h - 2, tones[1], 2.0)
        R(cv, x + 1, y, w - 2 if w > 3 else 1, 2, tones[2], 2.2)     # 각진 끝
        R(cv, x, y + 2, 1, h - 2, tones[2], 2.1)
        R(cv, x + w - 1, y + 2, 1, h - 2, tones[0], 1.9)
    R(cv, 0, 24, 20, 2, "S1", 0.5)
    return cv


def device(v):
    """고대 장치: 돌 받침 + 청백으로 빛나는 사각 핵 + 직선 홈."""
    rng = rng_for("device7", v)
    cv = Canvas(28, 34)
    block(cv, rng, 2, 10, 24, 5, 18, moss=0.4, vines=0.4)
    R(cv, 9, 17, 10, 8, "D1", 1.0)
    R(cv, 11, 19, 6, 4, "B4", 1.2); R(cv, 12, 20, 3, 1, "B5", 1.2)
    R(cv, 4, 27, 20, 1, "B3", 0.9) if v == 0 else R(cv, 13, 25, 2, 3, "B3", 0.9)
    return cv


def torch_wall(v):
    """벽 조각에 걸린 낡은 횃불 (불꽃은 계단 모양, 게임에서 흔들리는 광원)."""
    rng = rng_for("torch7", v)
    cv = Canvas(20, 40)
    block(cv, rng, 1, 14, 18, 4, 22, broken=0.5, moss=0.4, vines=0.3)
    R(cv, 9, 16, 2, 8, "E1", 2.2); R(cv, 8, 15, 4, 2, "S1", 2.2)
    for (x, y, w, h, c) in ((7, 9, 6, 6, "F1"), (8, 6, 4, 6, "F2"), (9, 4, 2, 5, "F3"), (9, 9, 2, 3, "F4")):
        R(cv, x, y, w, h, c, 2.5)
    return cv


def brazier():
    rng = rng_for("brazier7")
    cv = Canvas(24, 30)
    block(cv, rng, 3, 14, 18, 4, 6, moss=0.2, vines=0.0)
    R(cv, 5, 24, 3, 6, "S1", 1.0); R(cv, 16, 24, 3, 6, "S1", 1.0)
    R(cv, 5, 14, 14, 3, "D1", 2.0)
    for (x, y, w, h, c) in ((5, 8, 14, 7, "F1"), (7, 4, 10, 8, "F2"), (9, 1, 5, 8, "F3"), (10, 8, 3, 4, "F4"), (14, 3, 2, 4, "F2")):
        R(cv, x, y, w, h, c, 2.5)
    return cv


def lantern(lit):
    """쉼터 등불: 돌 기둥 + 네모난 등 (켜지면 불빛)."""
    rng = rng_for("lantern7")
    cv = Canvas(16, 40)
    block(cv, rng, 3, 30, 10, 2, 8, moss=0.4, vines=0.0)
    R(cv, 6, 14, 4, 17, "S2", 1.5); R(cv, 6, 14, 1, 17, "S3", 1.6)
    R(cv, 3, 4, 10, 11, "D1", 2.0)
    R(cv, 2, 3, 12, 2, "S3", 2.2); R(cv, 2, 14, 12, 1, "S1", 2.0)
    if lit:
        R(cv, 5, 6, 6, 8, "F2", 2.4); R(cv, 6, 7, 4, 6, "F3", 2.5); R(cv, 7, 9, 2, 3, "F4", 2.6)
    else:
        R(cv, 5, 6, 6, 8, "D0", 2.0); R(cv, 6, 12, 2, 1, "S1", 2.0)
    R(cv, 3, 4, 1, 11, "S2", 2.1); R(cv, 12, 4, 1, 11, "S1", 2.1)
    return cv


def workbench():
    """메리디안 제작대: 돌 받침 위 판 + 망치·결정 조각 (직사각형)."""
    rng = rng_for("bench7")
    cv = Canvas(40, 28)
    block(cv, rng, 2, 8, 36, 6, 12, moss=0.3, vines=0.2)
    R(cv, 6, 6, 9, 3, "S4", 2.3); R(cv, 9, 4, 3, 2, "E2", 2.4)           # 망치
    R(cv, 22, 4, 2, 5, "B4", 2.4); R(cv, 24, 6, 2, 3, "B2", 2.3)        # 결정 조각
    R(cv, 29, 7, 6, 2, "E3", 2.3)
    return cv


def storage():
    rng = rng_for("storage7")
    cv = Canvas(26, 24)
    block(cv, rng, 2, 4, 22, 6, 13, moss=0.3, vines=0.2)
    R(cv, 2, 10, 22, 1, "S0", 1.0); R(cv, 11, 11, 4, 3, "B3", 1.1)
    return cv


def chest(opened):
    cv = Canvas(18, 16)
    R(cv, 1, 6, 16, 9, "E2", 1.0); R(cv, 1, 6, 16, 1, "E3", 1.1); R(cv, 16, 6, 1, 9, "E1", 1.0)
    R(cv, 1, 14, 16, 1, "D1", 0.8)
    if opened:
        R(cv, 1, 1, 16, 4, "E1", 1.5); R(cv, 3, 5, 12, 2, "D0", 0.9); R(cv, 7, 5, 4, 1, "F3", 1.0)
    else:
        R(cv, 1, 3, 16, 4, "E3", 1.4); R(cv, 1, 3, 16, 1, "E4", 1.5)
    R(cv, 7, 7, 4, 3, "F3", 1.2)
    return cv


def sword_in_ground():
    cv = Canvas(12, 30)
    R(cv, 5, 6, 2, 20, "S4", 2.0); R(cv, 5, 6, 1, 20, "S5", 2.1); R(cv, 6, 6, 1, 20, "S2", 1.9)
    R(cv, 2, 5, 8, 2, "F0", 2.0); R(cv, 5, 0, 2, 5, "E1", 2.0); R(cv, 4, 0, 4, 1, "F1", 2.0)
    R(cv, 1, 26, 10, 3, "E2", 0.4); R(cv, 2, 25, 2, 1, "T3", 0.4); R(cv, 8, 25, 1, 1, "T3", 0.4)
    return cv


def chronolith_broken():
    """멀리 보이는 부서진 크로놀리스: 큰 각진 결정 오벨리스크 (청백 + 분홍 금)."""
    rng = rng_for("chrono7")
    cv = Canvas(40, 78)
    block(cv, rng, 2, 60, 36, 6, 10, moss=0.5, vines=0.4)
    R(cv, 12, 14, 16, 48, "B3", 2.5)
    R(cv, 12, 14, 3, 48, "B5", 2.6); R(cv, 25, 14, 3, 48, "B2", 2.4)
    R(cv, 15, 8, 10, 7, "B4", 2.6); R(cv, 17, 4, 6, 5, "B5", 2.7)        # 각진 끝
    cv.alpha[4:12, 21:28] = False                                         # 위가 부서짐 (계단)
    R(cv, 21, 12, 7, 2, "B4", 2.6)
    for (x, y, h) in ((18, 22, 12), (20, 34, 8), (17, 44, 10)):           # 분홍 금 (직각)
        R(cv, x, y, 1, h, "P3", 2.6); R(cv, x, y + h, 3, 1, "P3", 2.6)
    R(cv, 30, 54, 6, 5, "B4", 2.0); R(cv, 6, 56, 5, 4, "B3", 2.0)        # 떨어진 조각
    return cv


def windmill_ruin():
    """바람 초원의 멀리 보이는 풍차: 돌 탑 + 부러진 날개 (돌지 않음, 수평·수직 막대)."""
    rng = rng_for("windmill7")
    cv = Canvas(48, 80)
    block(cv, rng, 12, 20, 24, 6, 54, broken=0.2, moss=0.5, vines=0.6)
    R(cv, 21, 50, 6, 10, "D1", 1.0)
    R(cv, 22, 16, 4, 4, "E1", 2.5)
    R(cv, 4, 17, 40, 2, "E2", 2.6); R(cv, 23, 0, 2, 36, "E2", 2.6)       # 날개 (+ 모양, 한쪽 부러짐)
    cv.alpha[0:8, 23:25] = False
    for (x, y) in ((4, 13), (30, 19)):
        R(cv, x, y, 12, 4, "S4", 2.5); R(cv, x, y, 12, 1, "S5", 2.6)
    return cv


def build():
    out = {}
    for v in range(4): out[f"props/ruin_wall_{v}"] = ruin_wall(v)
    for v in range(4): out[f"props/ruin_house_{v}"] = ruin_house(v)
    for v in range(2): out[f"props/arch_{v}"] = arch(v)
    for v in range(4): out[f"props/pillar_{v}"] = pillar(v)
    for v in range(2): out[f"props/pillar_fallen_{v}"] = pillar_fallen(v)
    for v in range(3): out[f"props/rubble_{v}"] = rubble(v)
    out["props/statue_aurelian"] = statue_aurelian()
    for v in range(2): out[f"props/statue_head_{v}"] = statue_head(v)
    for v in range(2): out[f"props/relic_{v}"] = relic_block(v)
    out["props/fountain_dry"] = fountain_dry()
    out["props/well"] = well()
    out["props/stone_table"] = stone_table()
    out["props/swing_frame"] = swing_frame()
    out["props/swing_seat"] = swing_seat()
    out["props/laundry_posts"] = laundry_posts()
    for v in range(3): out[f"props/cloth_{v}"] = cloth(v)
    for v in range(3): out[f"props/fence_broken_{v}"] = fence_broken(v)
    for v in range(2): out[f"props/stairs_{v}"] = stairs(v)
    for v in range(4): out[f"props/crystal_{v}"] = crystal(v)
    for v in range(2): out[f"props/device_{v}"] = device(v)
    for v in range(2): out[f"props/torch_wall_{v}"] = torch_wall(v)
    out["props/brazier"] = brazier()
    out["props/lantern_off"] = lantern(False)
    out["props/lantern_on"] = lantern(True)
    out["props/workbench"] = workbench()
    out["props/storage"] = storage()
    out["props/chest_closed"] = chest(False)
    out["props/chest_open"] = chest(True)
    out["props/sword_in_ground"] = sword_in_ground()
    out["props/chronolith_broken"] = chronolith_broken()
    out["props/windmill_ruin"] = windmill_ruin()
    for k, cv in out.items():
        save(cv, k)
    return len(out)


if __name__ == "__main__":
    print("ruins:", build())

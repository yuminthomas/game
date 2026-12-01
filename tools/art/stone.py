"""12단계 [4] 메리디안 유적 돌 (모든 유적·기둥·잔해 공용).

색: 흰색에 가까운 밝은 회색 돌 — 푸른 화면 속에서 유적이 밝게 돋보이게.
  그림 색: 윗면 R0 · 앞면 R2 · 벽돌 줄 S3 (앞면보다 한 단계 어둡게) · 그늘진 옆면 S2 (차가운 회청색).
  면끼리 명도 차이를 넉넉히 둬(윗면 > 앞면 > 벽돌 > 옆면) 밝은 낮·따뜻한 색보정에서도 상자 모양이 또렷하다.
  게임에서 낮 환경광(1.1)·햇빛이 곱해져 화면에서는 윗면이 거의 흰 회색, 앞면이 밝은 회색으로 보인다.
  (S6·S5 로 그리면 낮에 1.3 을 넘어 하얗게 날아가고 블룸이 걸려, 윗면은 조명 뒤 흰빛에 가깝게 보이는 R0 으로.)
벽돌: 큰 앞면 일부에만 가로줄 2~3개 + 줄 사이 엇갈린 세로 이음매 몇 개 (면 전체를 채우지 않음, 윗면에는 없음).
이끼·덩굴: 아주 조금, 몇 군데만 청록 사각형 (T3 윗면·T2 앞면).
파란 빛 틈·빛나는 조각은 유적에 넣지 않는다 (고대 빛은 아르데아 유적 광장의 크리스탈에만).
상자 규칙·직각·한 면 한 색(벽돌 줄 제외)·질감 최소는 그대로.
"""
from lib import N_FRONT, N_TOP, box, face, runs

TOP, FRONT, SIDE, BRICK = "R0", "R2", "S2", "S3"
MOSS_TOP, MOSS_FRONT = "T3", "T2"


def sbox(cv, rng, x, y, w, top_h, front_h, side_w=2, bricks=True, hgt=1.0):
    """밝은 돌 상자 (x, y = 윗면 왼쪽 위). bricks 면 큰 앞면 일부에 벽돌 줄."""
    box(cv, x, y, w, top_h, front_h, TOP, FRONT, SIDE if side_w > 0 else None, side_w, hgt)
    if bricks:
        brick_lines(cv, rng, x, y + top_h, w, front_h)


def brick_lines(cv, rng, x, y, w, h):
    """앞면 (x, y, w, h) 의 일부에 벽돌: 가로줄 2~3개(부분 길이) + 줄 사이 엇갈린 세로 이음매 1~2개씩."""
    if w < 12 or h < 12:
        return
    n = 3 if h >= 34 else 2
    gap = max(5, min(8, h // (n + 2)))
    y0 = y + int(rng.integers(gap, max(gap + 1, h - gap * n)))       # 줄 무리를 앞면 안 어딘가에
    seg_w = int(w * rng.uniform(0.45, 0.75))
    sx = x + int(rng.integers(1, max(2, w - seg_w)))
    brick = int(rng.integers(7, 11))
    prev = None
    for i in range(n):
        ly = y0 + i * gap
        if ly >= y + h - 2:
            break
        # 줄마다 길이·시작을 조금씩 달리 (계단처럼 끊김)
        a = sx + int(rng.integers(-2, 3)); b = min(x + w - 1, a + seg_w + int(rng.integers(-4, 4)))
        a = max(x + 1, a)
        if b - a < 6:
            continue
        face(cv, a, ly, b - a, 1, BRICK, N_FRONT, 1.0)
        # 이 줄과 다음 줄 사이(또는 첫 줄 위) 세로 이음매: 줄마다 반 벽돌씩 엇갈림
        off = (brick // 2) * (i % 2)
        jx = a + off + int(rng.integers(2, 5))
        cnt = 0
        while jx < b - 2 and cnt < 2:
            top = ly + 1
            bot = min(ly + gap, y + h - 1)
            if bot - top >= 2:
                face(cv, jx, top, 1, bot - top, BRICK, N_FRONT, 1.0)
            jx += brick + int(rng.integers(-1, 2))
            cnt += 1
        prev = (a, b, ly)
    return prev


def moss(cv, rng, x, y, w, front_y=None, chance=0.35):
    """이끼 조금: 윗면 가장자리에 청록 사각형 하나 (+ 가끔 앞면 아래로 늘어진 덩굴 한 줄)."""
    if rng.random() > chance or w < 8:
        return
    mw = int(rng.integers(3, max(4, min(10, w // 2))))
    mx = x + int(rng.integers(0, max(1, w - mw)))
    face(cv, mx, y, mw, 2, MOSS_TOP, N_TOP, 2.0)
    if front_y is not None and rng.random() < 0.5:
        vl = int(rng.integers(3, 8))
        face(cv, mx + int(rng.integers(0, mw)), front_y, 1, vl, MOSS_FRONT, N_FRONT, 1.0)


def broken_top(cv, rng, x, y, w, depth, lo=4, hi=10, top_h=3):
    """위 가장자리를 불규칙한 큰 직각 계단으로 깎고, 남은 자리에 윗면(거의 흰 회색)을 다시 칠한다."""
    sx = x
    for L in runs(rng, w, lo, hi):
        d = int(rng.integers(0, depth + 1))
        if d > 0:
            cv.alpha[max(0, y):y + d, sx:sx + L] = False
            face(cv, sx, y + d, L, top_h, TOP, N_TOP, 2.0)
        sx += L

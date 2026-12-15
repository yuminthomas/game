"""웅장한 메리디안 유적과 크로놀리스 — 7단계 [8] (docs/ART_STYLE.md 9장).

캐릭터 몸 16px 기준 크기:
  작은 잔해 (1~3배)    : props/rubble_<0~2>, statue_head_<0/1>, block_<0~2>                 16~48px
  중간 유적 (4~8배)    : props/pillar_<0~3> (64~128px), ruin_wall_<0~3> (72~112px), arch_<0/1> (96~120px), statue_aurelian (112px)
  거대 유적 (10~20배)  : props/giant_statue_fallen (누운 석상), giant_gate (문), giant_tower (탑 밑동), giant_buried (반쯤 묻힌 구조물)
  메리디안 잔해 (8배)   : props/meridian_remnant (184×140, 10단계 깨어난 풀밭 북쪽)
  크로놀리스 (15~25배) : props/chronolith_broken (300px), chrono_shard_<0~3> (흩어진 결정 파편)
규칙(1장): 상자(밝은 윗면 + 어두운 앞면 + 옆면), 면마다 한 색, 질감 없음. 크다고 디테일을 늘리지 않는다 — 큰 평평한 면이 웅장함.
높이감: 앞면을 아주 높게, 윗면은 좁게. 큰 상자 위에 작은 상자를 계단처럼 쌓고, 부서진 위는 큰 직각 계단.
12단계 [4]: 유적은 흰색에 가까운 밝은 돌(stone.py: 윗면 S6·앞면 S5·옆면 S3, 앞면 일부에 벽돌 줄 S4), 파란 빛 틈 없음, 이끼 조금. 창·문은 뚫린 구멍.
"""
from lib import Canvas, N_FRONT, N_SIDE, N_TOP, box, face, rng_for, runs, save
import stone
from stone import FRONT, SIDE, TOP, brick_lines, broken_top, moss, sbox

# 12단계 [4]: 유적은 모두 밝은 돌(stone.py). 아래 둘은 크로놀리스·결정처럼 돌이 아닌 것에서만 쓴다.
MOSS_TOP = "T3"


def hole(cv, x, y, w, h, sill=True):
    """뚫린 구멍(창·문): 알파를 비우고 아래턱에 윗면 한 줄 — 그림자에서도 뚫린다."""
    cv.alpha[y:y + h, x:x + w] = False
    if sill:
        face(cv, x, y + h, w, 1, TOP, N_TOP, 2.0)


def pillar(v):
    """서 있는 기둥: 4~8배 (64~128px). 받침 상자 + 마디진 몸통 상자 + 큰 계단으로 부서진 위."""
    rng = rng_for("gpillar12", v)
    H = [72, 96, 120, 128][v]
    W = 28
    cv = Canvas(W + 4, H)
    bw = 18 if v != 3 else 20
    bx = (W - bw) // 2 + 1
    sbox(cv, rng, bx, 4, bw, 4, H - 18, 2, bricks=False)                    # 몸통
    for yy in range(14, H - 20, 22):                                        # 마디 (가로줄 하나씩, 벽돌 대신)
        if rng.random() < 0.7: face(cv, bx, yy, bw, 1, stone.BRICK, N_FRONT, 1.0)
    sbox(cv, rng, 1, H - 14, W, 4, 10, 2, bricks=False)                     # 받침
    if v != 3:
        broken_top(cv, rng, bx, 4, bw + 2, [6, 14, 22, 0][v], 3, 7)
    else:
        sbox(cv, rng, bx - 3, 1, bw + 6, 3, 6, 2, bricks=False)             # 온전한 머리 상자
    moss(cv, rng, 1, H - 14, W, H - 10, chance=0.5 if v == 2 else 0.2)
    return cv


def ruin_wall(v):
    """무너진 벽: 72~112px 높이, 위가 큰 계단으로 부서짐. 큰 벽에는 뚫린 창 하나, 앞면 일부에 벽돌."""
    rng = rng_for("gwall12", v)
    W = [72, 96, 64, 120][v]
    H = [80, 100, 72, 112][v]
    cv = Canvas(W + 4, H)
    sbox(cv, rng, 1, 6, W, 6, H - 12, 2)
    broken_top(cv, rng, 1, 6, W + 2, H // 2, 6, 16, top_h=6)
    if v in (1, 3):                                                         # 뚫린 창
        wx = W // 3 + int(rng.integers(0, W // 4))
        hole(cv, wx, H - 46, 10, 16)
    moss(cv, rng, 1, H - 8, W, None, chance=0.3)
    return cv


def arch(v):
    """아치(문): 두 기둥 + 가로 상자. 96~120px. 가운데는 지나갈 수 있다 (충돌 없음, 그림자도 뚫림)."""
    rng = rng_for("garch12", v)
    W = [72, 88][v]
    H = [104, 120][v]
    cv = Canvas(W + 2, H)
    pw = 16
    for px in (0, W - pw):
        sbox(cv, rng, px, 18, pw, 4, H - 22, 2, bricks=False)
        for yy in range(30, H - 10, 18):
            face(cv, px, yy, pw, 1, stone.BRICK, N_FRONT, 1.0)
    sbox(cv, rng, 0, 4, W, 6, 14, 2)                                        # 가로 상자 (아치 윗돌)
    if v == 1:
        broken_top(cv, rng, 0, 4, W, 8, 8, 16, top_h=6)
    moss(cv, rng, 0, 4, W, 10, chance=0.4)
    return cv


def statue_aurelian():
    """젊은 아우렐리안 동상: 112px (약 7배). 받침 상자 + 몸 상자 + 머리 상자 + 칼 막대. 얼굴·옷 무늬 없음."""
    rng = rng_for("aurelian12")
    cv = Canvas(58, 112)
    sbox(cv, rng, 2, 86, 52, 6, 20, 2)                                      # 받침
    sbox(cv, rng, 16, 40, 24, 5, 48, 2, bricks=False)                       # 몸
    sbox(cv, rng, 20, 22, 16, 5, 14, 2, bricks=False)                       # 머리
    face(cv, 42, 14, 4, 58, FRONT, N_FRONT, 2.2)                            # 세워 든 칼 (막대)
    face(cv, 42, 14, 1, 58, TOP, N_FRONT, 2.3)
    face(cv, 39, 40, 10, 3, SIDE, N_FRONT, 2.0)                             # 칼 가드
    face(cv, 22, 30, 12, 1, stone.BRICK, N_FRONT, 2.0)                      # 투구 눈 틈 (어두운 줄)
    return cv


def statue_head(v):
    """쓰러진 거대 석상의 머리 조각: 40~48px (2~3배). 눈 틈은 어두운 줄 (빛 없음)."""
    rng = rng_for("ghead12", v)
    W = [48, 40][v]
    cv = Canvas(W + 4, 36)
    sbox(cv, rng, 1, 4, W, 10, 20, 2, bricks=False)
    face(cv, 6, 18, W - 12, 2, SIDE, N_FRONT, 1.0)                          # 눈 틈 줄
    box(cv, 1, 27, W // 3, 2, 3, MOSS_TOP, "T1")                            # 묻힌 자리 풀
    return cv


def block(v):
    """작은 돌 블록 잔해 (1~2배)."""
    rng = rng_for("gblock12", v)
    W, H = [(22, 18), (30, 22), (16, 14)][v]
    cv = Canvas(W + 2, H)
    sbox(cv, rng, 0, 1, W, H // 3, H - H // 3 - 2, 1, bricks=False)
    broken_top(cv, rng, 0, 1, W, 3, 3, 6, top_h=H // 3)
    return cv


def rubble(v):
    """돌 무더기: 크기가 다른 블록 상자 2~3개."""
    rng = rng_for("grubble12", v)
    W = [34, 42, 50][v]
    cv = Canvas(W, 26)
    sbox(cv, rng, 2, 10, W // 2, 4, 10, 1, bricks=False)
    sbox(cv, rng, W // 2 - 2, 6, W // 3 + 2, 5, 13, 1, bricks=False)
    if v: sbox(cv, rng, W - 12, 15, 10, 3, 8, 1, bricks=False)
    moss(cv, rng, 2, 10, W // 2, None, chance=0.4)
    return cv


# ---------------------------------------------------------------- 거대 유적 (10~20배)
def giant_statue_fallen():
    """쓰러진 거대 석상: 누운 몸 상자 + 머리 상자 + 뻗은 팔 상자 + 부러진 칼. 260×110 (가로로 16배)."""
    rng = rng_for("gfallen12")
    cv = Canvas(266, 112)
    sbox(cv, rng, 4, 54, 92, 14, 40, 3)                                     # 다리 쪽 (뒤)
    sbox(cv, rng, 80, 40, 120, 18, 50, 3, bricks=False)                     # 몸통
    face(cv, 80, 72, 120, 1, stone.BRICK, N_FRONT, 1.0)                     # 몸통 허리띠 줄
    sbox(cv, rng, 192, 30, 58, 16, 56, 3, bricks=False)                     # 머리
    face(cv, 200, 62, 42, 3, SIDE, N_FRONT, 1.0)                            # 눈 틈 줄
    sbox(cv, rng, 120, 86, 70, 6, 14, 2, bricks=False)                      # 땅에 뻗은 팔
    sbox(cv, rng, 20, 96, 110, 3, 6, 1, bricks=False)                       # 부러진 거대한 칼
    face(cv, 84, 40, 26, 3, MOSS_TOP, N_TOP, 2.4)                           # 이끼 조금
    face(cv, 96, 43, 1, 9, "T2", N_FRONT, 1.0)
    return cv


def giant_gate():
    """거대한 문: 두 기둥 탑(계단 쌓기) + 무너진 가로 상자. 176×240 (15배). 가운데 지나갈 수 있음."""
    rng = rng_for("ggate12", 0)
    W, H = 176, 240
    cv = Canvas(W + 2, H)
    for px, pw in ((0, 44), (W - 44, 44)):
        sbox(cv, rng, px + 4, 40, pw - 8, 8, 112, 2)                       # 탑 몸
        sbox(cv, rng, px + 10, 16, pw - 20, 6, 26, 2, bricks=False)        # 위 작은 상자
        sbox(cv, rng, px, 150, pw, 8, 86, 2)                               # 받침
    sbox(cv, rng, 30, 28, W - 60, 10, 26, 2)                               # 가로 상자 (일부만 남음)
    broken_top(cv, rng, 30, 28, W - 60, 26, 10, 24, top_h=10)
    cv.alpha[28:56, 86:W - 30] = False                                     # 가운데가 무너져 끊김
    moss(cv, rng, 0, 150, 44, 158, chance=1.0)
    return cv


def giant_tower():
    """탑의 밑동: 큰 상자 위에 작은 상자를 계단처럼 3단, 위는 부서짐. 192×280 (17배). 입구는 뚫린 문."""
    rng = rng_for("gtower12", 0)
    W, H = 196, 280
    cv = Canvas(W, H)
    sbox(cv, rng, 46, 20, 100, 10, 76, 3)
    broken_top(cv, rng, 46, 20, 104, 40, 10, 26, top_h=10)
    sbox(cv, rng, 22, 92, 148, 12, 86, 3)
    sbox(cv, rng, 0, 176, 192, 14, 90, 3)
    hole(cv, 84, 214, 24, 52, sill=False)                                  # 입구 (뚫림)
    face(cv, 84, 210, 24, 4, SIDE, N_FRONT, 1.0)                           # 입구 윗돌 그늘
    moss(cv, rng, 0, 176, 192, 190, chance=1.0)
    return cv


def giant_buried():
    """반쯤 묻힌 고대 구조물: 넓고 낮은 큰 상자 + 위 상자, 앞부분은 풀에 묻힘. 240×120. 뚫린 창 하나."""
    rng = rng_for("gburied12", 0)
    W, H = 244, 124
    cv = Canvas(W, H)
    sbox(cv, rng, 0, 30, 240, 16, 70, 4)
    broken_top(cv, rng, 0, 30, 240, 20, 16, 40, top_h=16)
    sbox(cv, rng, 60, 8, 90, 10, 30, 3, bricks=False)                      # 위 상자
    hole(cv, 30, 60, 30, 18)
    for i, (x, w) in enumerate(((10, 60), (80, 40), (160, 70))):          # 묻힌 앞 가장자리: 풀 덩어리 상자
        box(cv, x, 100 - i % 2 * 4, w, 4, 12 + i % 2 * 4, MOSS_TOP, "T1", "T0", 1)
    return cv


# ---------------------------------------------------------------- 크로놀리스
def chronolith_broken():
    """부서진 크로놀리스: 수직으로 꽂힌 거대한 결정 기둥(세로로 긴 상자), 위가 직각 계단으로 부서짐. 96×300 (19배).
    청백 윗면 + 짙은 청록·남색 앞면, 깨진 단면·안쪽에서 분홍·청백 빛."""
    rng = rng_for("chronolith7", 0)
    W, H = 100, 300
    cv = Canvas(W, H)
    box(cv, 4, 262, 92, 8, 30, "S3", "S1", "S0", 2)                          # 박힌 자리 받침 (결정화된 바닥 돌)
    box(cv, 22, 20, 56, 10, 252, "B4", "D3", "D2", 4)                       # 결정 기둥 (앞면 아주 높게)
    broken_top(cv, rng, 22, 20, 60, 90, 8, 18)                              # 위가 큰 계단으로 부서짐
    # 깨진 단면에서 새는 빛 (세로 틈 + 직각으로 꺾인 금)
    face(cv, 46, 60, 3, 150, "B5", N_FRONT, 2.9)
    face(cv, 46, 120, 14, 3, "P3", N_FRONT, 2.9); face(cv, 58, 120, 3, 40, "P3", N_FRONT, 2.9)
    face(cv, 32, 190, 14, 3, "B5", N_FRONT, 2.9); face(cv, 32, 190, 3, 30, "B5", N_FRONT, 2.9)
    face(cv, 66, 40, 4, 30, "P4", N_FRONT, 3.0)
    # 기둥 옆에 붙은 작은 결정 상자
    box(cv, 6, 222, 14, 4, 40, "B5", "B2", None, 0, 3)
    box(cv, 80, 236, 12, 4, 28, "P4", "P1", None, 0, 3)
    return cv


def meridian_remnant():
    """10단계 [2] 깨어난 풀밭 북쪽 메리디안 유적 잔해: 부서진 기둥 셋 + 무너진 아치. 184×140 (캐릭터 키의 약 8배).
    12단계 [4]: 밝은 돌·벽돌 일부·빛 틈 없음."""
    rng = rng_for("meridian12", 0)
    W, H = 184, 140
    cv = Canvas(W, H)
    sbox(cv, rng, 2, 122, 178, 5, 11, 3, bricks=False)                    # 바닥 판 (반쯤 묻힌 기단)
    sbox(cv, rng, 17, 8, 28, 5, 98, 2)                                     # 왼쪽 큰 기둥 (아치의 한쪽 다리)
    broken_top(cv, rng, 17, 8, 30, 24, 6, 10, top_h=5)
    sbox(cv, rng, 12, 104, 38, 5, 16, 2, bricks=False)                     # 받침
    sbox(cv, rng, 47, 22, 58, 5, 14, 0)                                    # 아치 가로 상자 (끝은 큰 계단으로 끊김)
    cv.alpha[22:41, 99:105] = False
    cv.alpha[31:41, 89:99] = False
    sbox(cv, rng, 113, 54, 24, 4, 54, 2, bricks=False)                     # 오른쪽 짝 기둥: 중간에서 부러짐
    broken_top(cv, rng, 113, 54, 26, 12, 6, 10, top_h=4)
    sbox(cv, rng, 108, 106, 34, 5, 14, 2, bricks=False)
    sbox(cv, rng, 152, 96, 22, 4, 28, 2, bricks=False)                     # 오른쪽 끝 낮은 그루터기
    broken_top(cv, rng, 152, 96, 24, 8, 6, 9, top_h=4)
    sbox(cv, rng, 58, 112, 42, 6, 12, 2, bricks=False)                     # 떨어진 아치 조각
    sbox(cv, rng, 36, 124, 14, 4, 8, 1, bricks=False)                      # 작은 블록
    moss(cv, rng, 12, 104, 38, 109, chance=1.0)
    moss(cv, rng, 58, 112, 42, None, chance=1.0)
    return cv


def portal_gate():
    """11단계 [6] 구역을 잇는 포탈의 돌 문틀: 직각 상자 기둥 둘 + 윗돌(오른쪽 끝이 큰 계단으로 부서짐) + 바닥 단.
    52×70 (캐릭터의 약 4배). 문 안(빛의 막·알갱이·바닥 문양)은 게임(Portal)이 그린다. 12단계: 밝은 돌, 문틀의 빛 틈은 없앰.
    문 안쪽 빈 곳: x 14~37, y 17~61 (Portal.OPENING 과 맞춘다)."""
    rng = rng_for("portalgate12", 0)
    W, H = 52, 70
    cv = Canvas(W, H)
    sbox(cv, rng, 1, 60, 50, 3, 7, 0, bricks=False)                        # 바닥 단 (밑 y 69)
    sbox(cv, rng, 3, 14, 11, 3, 47, 1, bricks=False)                       # 왼쪽 기둥
    sbox(cv, rng, 37, 18, 11, 3, 43, 1, bricks=False)                      # 오른쪽 기둥 (조금 낮게)
    for yy in (30, 44): face(cv, 3, yy, 11, 1, stone.BRICK, N_FRONT, 1.0); face(cv, 37, yy + 4, 11, 1, stone.BRICK, N_FRONT, 1.0)
    sbox(cv, rng, 0, 5, 49, 4, 9, 0, bricks=False)                         # 윗돌
    cv.alpha[5:10, 43:49] = False                                          # 윗돌 오른쪽 끝이 큰 계단으로 부서짐
    cv.alpha[5:14, 46:49] = False
    face(cv, 43, 10, 3, 2, TOP, N_TOP, 2.0)
    broken_top(cv, rng, 0, 5, 42, 3, 8, 14, top_h=4)
    moss(cv, rng, 1, 60, 50, None, chance=1.0)
    return cv


def chrono_shard(v):
    """크로놀리스 둘레 결정 파편 상자 (일부는 게임에서 떠 있음)."""
    W, H = [(12, 26), (18, 34), (8, 16), (14, 20)][v]
    cv = Canvas(W + 2, H)
    top, front = [("B5", "B2"), ("B4", "D3"), ("P4", "P1"), ("B5", "B3")][v]
    box(cv, 0, 0, W, max(3, W // 3), H - max(3, W // 3), top, front, "D2", 1, 2.6)
    return cv


def build():
    out = {}
    for v in range(4): out[f"props/pillar_{v}"] = pillar(v)
    for v in range(4): out[f"props/ruin_wall_{v}"] = ruin_wall(v)
    for v in range(2): out[f"props/arch_{v}"] = arch(v)
    out["props/statue_aurelian"] = statue_aurelian()
    for v in range(2): out[f"props/statue_head_{v}"] = statue_head(v)
    for v in range(3): out[f"props/block_{v}"] = block(v)
    for v in range(3): out[f"props/rubble_{v}"] = rubble(v)
    out["props/giant_statue_fallen"] = giant_statue_fallen()
    # giant_gate 는 사용자가 직접 그린 그림(docs/reference/structures/good_gate.png 와 같음) — 만들지 않고 그대로 둔다
    out["props/giant_tower"] = giant_tower()
    out["props/giant_buried"] = giant_buried()
    out["props/chronolith_broken"] = chronolith_broken()
    out["props/meridian_remnant"] = meridian_remnant()
    out["props/portal_gate"] = portal_gate()
    for v in range(4): out[f"props/chrono_shard_{v}"] = chrono_shard(v)
    for k, cv in out.items():
        save(cv, k)
    return len(out)


if __name__ == "__main__":
    print("giants:", build())

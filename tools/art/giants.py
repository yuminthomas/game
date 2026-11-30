"""웅장한 메리디안 유적과 크로놀리스 — 7단계 [8] (docs/ART_STYLE.md 9장).

캐릭터 몸 16px 기준 크기:
  작은 잔해 (1~3배)    : props/rubble_<0~2>, statue_head_<0/1>, block_<0~2>                 16~48px
  중간 유적 (4~8배)    : props/pillar_<0~3> (64~128px), ruin_wall_<0~3> (72~112px), arch_<0/1> (96~120px), statue_aurelian (112px)
  거대 유적 (10~20배)  : props/giant_statue_fallen (누운 석상), giant_gate (문), giant_tower (탑 밑동), giant_buried (반쯤 묻힌 구조물)
  메리디안 잔해 (8배)   : props/meridian_remnant (184×140, 10단계 깨어난 풀밭 북쪽)
  크로놀리스 (15~25배) : props/chronolith_broken (300px), chrono_shard_<0~3> (흩어진 결정 파편)
규칙(1장): 상자(밝은 윗면 + 어두운 앞면 + 옆면), 면마다 한 색, 질감 없음. 크다고 디테일을 늘리지 않는다 — 큰 평평한 면이 웅장함.
높이감: 앞면을 아주 높게, 윗면은 좁게. 큰 상자 위에 작은 상자를 계단처럼 쌓고, 부서진 위는 큰 직각 계단.
빛: 틈과 표면 일부에 청백 고대 빛(1px 폭 세로 틈·작은 창) — 게임에서 발광(높이 2.6 → 노멀맵에서 밝게, props.json light).
"""
from lib import Canvas, N_FRONT, N_SIDE, N_TOP, box, face, rng_for, runs, save

STONE = ("S3", "S1", "S0")          # 윗면, 앞면, 옆면
STONE_LIGHT = ("S4", "S2", "S1")
MOSS_TOP = "T3"


def broken_top(cv, rng, x, y, w, depth, lo=4, hi=10):
    """위 가장자리를 불규칙한 큰 직각 계단으로 깎고, 남은 자리에 윗면을 다시 칠한다."""
    sx = x
    for L in runs(rng, w, lo, hi):
        d = int(rng.integers(0, depth + 1))
        if d > 0:
            cv.alpha[max(0, y):y + d, sx:sx + L] = False
            face(cv, sx, y + d, L, 3, STONE[0], N_TOP, 2.0)
        sx += L


def light_slit(cv, x, y, h, w=1):
    """고대 빛이 새어 나오는 세로 틈 (청백, 발광)."""
    face(cv, x, y, w, h, "B4", N_FRONT, 2.6)
    face(cv, x, y + h // 3, w, max(1, h // 3), "B5", N_FRONT, 2.8)


def pillar(v):
    """서 있는 기둥: 4~8배 (64~128px). 받침 상자 + 몸통 상자(앞면 아주 높게) + 부서진 위."""
    rng = rng_for("gpillar", v)
    H = [72, 96, 120, 128][v]
    W = 28
    cv = Canvas(W + 4, H)
    box(cv, 1, H - 14, W, 4, 10, *STONE_LIGHT, 2)                          # 받침
    bw = 18 if v != 3 else 20
    bx = (W - bw) // 2 + 1
    box(cv, bx, 4, bw, 4, H - 18, *STONE, 2)                                 # 몸통
    broken_top(cv, rng, bx, 4, bw + 2, [6, 14, 22, 0][v], 3, 7)
    if v == 3:                                                              # 온전한 머리 상자
        box(cv, bx - 3, 1, bw + 6, 3, 6, *STONE_LIGHT, 2)
    if v % 2 == 1: light_slit(cv, bx + bw // 2, H // 2 - 6, 18)
    if v == 2: face(cv, bx, H - 30, bw, 3, MOSS_TOP, N_TOP, 1.6)          # 이끼 한 줄 (윗면 하나)
    return cv


def ruin_wall(v):
    """무너진 벽: 72~112px 높이, 위가 큰 계단으로 부서짐. 창 하나에서 빛이 새어 나옴(일부)."""
    rng = rng_for("gwall", v)
    W = [72, 96, 64, 120][v]
    H = [80, 100, 72, 112][v]
    cv = Canvas(W + 4, H)
    box(cv, 1, 6, W, 6, H - 12, *STONE, 2)
    broken_top(cv, rng, 1, 6, W + 2, H // 2, 6, 16)
    if v in (1, 3):                                                         # 창 하나 (어두운 구멍 + 빛)
        wx = W // 3 + int(rng.integers(0, W // 4))
        face(cv, wx, H - 46, 10, 16, "D1", N_FRONT, 0.8)
        face(cv, wx + 2, H - 44, 6, 12, "B3", N_FRONT, 2.4)
    return cv


def arch(v):
    """아치(문): 두 기둥 + 가로 상자. 96~120px. 가운데는 지나갈 수 있다 (충돌 없음)."""
    W = [72, 88][v]
    H = [104, 120][v]
    cv = Canvas(W, H)
    pw = 16
    for px in (0, W - pw):
        box(cv, px, 18, pw, 4, H - 22, *STONE, 0)
    box(cv, 0, 4, W, 6, 14, *STONE_LIGHT, 0)                                # 가로 상자
    if v == 1:
        rng = rng_for("garch", v)
        broken_top(cv, rng, 0, 4, W, 8, 8, 16)
        light_slit(cv, W // 2, 8, 8, 2)
    return cv


def statue_aurelian():
    """젊은 아우렐리안 동상: 112px (약 7배). 받침 상자 + 몸 상자 + 머리 상자 + 칼 막대. 얼굴·옷 무늬 없음."""
    cv = Canvas(56, 112)
    box(cv, 2, 86, 52, 6, 20, *STONE_LIGHT, 0)                              # 받침
    box(cv, 16, 40, 24, 5, 48, *STONE, 2)                                   # 몸
    box(cv, 20, 22, 16, 5, 14, *STONE_LIGHT, 2)                             # 머리
    face(cv, 42, 14, 4, 58, "S4", N_FRONT, 2.2)                             # 세워 든 칼 (막대)
    face(cv, 39, 40, 10, 3, "S2", N_FRONT, 2.0)                             # 칼 가드
    face(cv, 22, 30, 12, 1, "B4", N_FRONT, 2.6)                             # 눈 틈 빛 (작은 디테일 하나)
    return cv


def statue_head(v):
    """쓰러진 거대 석상의 머리 조각: 40~48px (2~3배)."""
    W = [48, 40][v]
    cv = Canvas(W + 4, 36)
    box(cv, 1, 4, W, 10, 20, *STONE, 2)
    face(cv, 6, 18, W - 12, 3, "D1", N_FRONT, 1.0)                          # 눈 틈 줄
    face(cv, (W // 2 + 4) if v == 0 else 10, 19, 5, 1, "B4", N_FRONT, 2.6)
    box(cv, 1, 26, W // 3, 2, 4, MOSS_TOP, "T1")                            # 묻힌 자리 풀 덩어리
    return cv


def block(v):
    """작은 돌 블록 잔해 (1~2배)."""
    rng = rng_for("gblock", v)
    W, H = [(22, 18), (30, 22), (16, 14)][v]
    cv = Canvas(W + 2, H)
    box(cv, 0, 1, W, H // 3, H - H // 3 - 2, *STONE, 1)
    broken_top(cv, rng, 0, 1, W, 3, 3, 6)
    return cv


def rubble(v):
    """돌 무더기: 크기가 다른 블록 상자 2~3개."""
    W = [34, 42, 50][v]
    cv = Canvas(W, 26)
    box(cv, 2, 10, W // 2, 4, 10, *STONE, 1)
    box(cv, W // 2 - 2, 6, W // 3 + 2, 5, 13, *STONE_LIGHT, 1)
    if v: box(cv, W - 12, 15, 10, 3, 8, *STONE, 1)
    return cv


# ---------------------------------------------------------------- 거대 유적 (10~20배)
def giant_statue_fallen():
    """쓰러진 거대 석상: 누운 몸 상자 + 머리 상자 + 뻗은 팔 상자 + 부러진 칼. 260×110 (가로로 16배)."""
    cv = Canvas(264, 112)
    box(cv, 4, 54, 92, 14, 40, *STONE, 3)                                   # 다리 쪽 (뒤)
    box(cv, 80, 40, 120, 18, 50, *STONE_LIGHT, 3)                           # 몸통
    box(cv, 192, 30, 58, 16, 56, *STONE, 3)                                 # 머리
    face(cv, 200, 62, 42, 4, "D1", N_FRONT, 1.0)                            # 눈 틈 줄
    face(cv, 208, 63, 14, 2, "B4", N_FRONT, 2.6)                            # 한쪽 눈에 남은 빛
    box(cv, 120, 86, 70, 6, 14, *STONE, 2)                                  # 땅에 뻗은 팔
    box(cv, 20, 96, 110, 3, 6, "S4", "S2", "S1", 1)                         # 부러진 거대한 칼
    light_slit(cv, 140, 62, 22, 2)                                          # 몸통 금에서 새는 빛
    face(cv, 80, 40, 40, 3, MOSS_TOP, N_TOP, 2.4)                           # 윗면 하나는 이끼
    return cv


def giant_gate():
    """거대한 문: 두 기둥 탑(계단 쌓기) + 무너진 가로 상자. 176×240 (15배). 가운데 지나갈 수 있음."""
    rng = rng_for("ggate", 0)
    W, H = 176, 240
    cv = Canvas(W, H)
    for px, pw in ((0, 44), (W - 44, 44)):
        box(cv, px, 150, pw, 8, 86, *STONE_LIGHT, 0)                        # 받침
        box(cv, px + 4, 40, pw - 8, 8, 112, *STONE, 0)                      # 탑 몸
        box(cv, px + 10, 16, pw - 20, 6, 26, *STONE_LIGHT, 0)               # 위 작은 상자
        light_slit(cv, px + pw // 2, 70, 40, 2)
    box(cv, 30, 28, W - 60, 10, 26, *STONE, 0)                              # 가로 상자 (일부만 남음)
    broken_top(cv, rng, 30, 28, W - 60, 26, 10, 24)
    cv.alpha[28:56, 86:W - 30] = cv.alpha[28:56, 86:W - 30] & False         # 가운데가 무너져 끊김
    return cv


def giant_tower():
    """탑의 밑동: 큰 상자 위에 작은 상자를 계단처럼 3단, 위는 부서짐. 192×280 (17배)."""
    rng = rng_for("gtower", 0)
    W, H = 196, 280
    cv = Canvas(W, H)
    box(cv, 0, 176, 192, 14, 90, *STONE_LIGHT, 4)
    box(cv, 22, 92, 148, 12, 86, *STONE, 4)
    box(cv, 46, 20, 100, 10, 76, *STONE_LIGHT, 4)
    broken_top(cv, rng, 46, 20, 104, 40, 10, 26)
    face(cv, 84, 214, 24, 52, "D1", N_FRONT, 0.6)                           # 입구 (어두운 사각형)
    face(cv, 92, 222, 8, 30, "B3", N_FRONT, 2.4)                            # 안에서 새는 빛
    light_slit(cv, 60, 120, 40, 2); light_slit(cv, 130, 46, 30, 2)
    return cv


def giant_buried():
    """반쯤 묻힌 고대 구조물: 넓고 낮은 큰 상자 + 비스듬한 대신 계단으로 묻힌 앞부분. 240×120."""
    rng = rng_for("gburied", 0)
    W, H = 244, 124
    cv = Canvas(W, H)
    box(cv, 0, 30, 240, 16, 70, *STONE, 4)
    broken_top(cv, rng, 0, 30, 240, 20, 16, 40)
    box(cv, 60, 8, 90, 10, 30, *STONE_LIGHT, 3)                             # 위 상자
    for i, (x, w) in enumerate(((10, 60), (80, 40), (160, 70))):           # 묻힌 앞 가장자리: 풀 덩어리 상자
        box(cv, x, 100 - i % 2 * 4, w, 4, 12 + i % 2 * 4, MOSS_TOP, "T1", "T0", 1)
    light_slit(cv, 120, 52, 30, 3)
    face(cv, 30, 60, 30, 18, "D1", N_FRONT, 0.6); face(cv, 38, 64, 12, 10, "B3", N_FRONT, 2.4)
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
    왼쪽 큰 기둥에 아치 가로 상자가 반쯤 붙어 있고 끝은 큰 직각 계단으로 끊김, 오른쪽 짝 기둥은 중간에서 부러짐,
    떨어진 가로 상자 조각이 앞 땅에 누움. 틈마다 은은한 청백 빛."""
    rng = rng_for("meridian10", 0)
    W, H = 184, 140
    cv = Canvas(W, H)
    box(cv, 2, 122, 178, 5, 11, *STONE_LIGHT, 3)                          # 바닥 판 (반쯤 묻힌 기단)
    # 왼쪽 큰 기둥 (아치의 한쪽 다리)
    box(cv, 12, 104, 38, 5, 16, *STONE_LIGHT, 2)                          # 받침
    box(cv, 17, 8, 28, 5, 98, *STONE, 2)                                   # 몸통
    broken_top(cv, rng, 17, 8, 30, 24, 6, 10)
    # 아치 가로 상자: 왼쪽 기둥 위에서 오른쪽으로 뻗다가 끊김 (끝은 큰 직각 계단)
    box(cv, 47, 22, 58, 5, 14, *STONE_LIGHT, 0)
    cv.alpha[22:41, 99:105] = False
    cv.alpha[31:41, 89:99] = False                                         # 아랫부분이 더 짧게 떨어져 나감
    # 오른쪽 짝 기둥: 중간에서 부러짐
    box(cv, 108, 106, 34, 5, 14, *STONE_LIGHT, 2)
    box(cv, 113, 54, 24, 4, 54, *STONE, 2)
    broken_top(cv, rng, 113, 54, 26, 12, 6, 10)
    # 오른쪽 끝 낮은 기둥 그루터기
    box(cv, 152, 96, 22, 4, 28, *STONE, 2)
    broken_top(cv, rng, 152, 96, 24, 8, 6, 9)
    # 떨어진 아치 조각: 앞 땅에 누운 가로 상자
    box(cv, 58, 112, 42, 6, 12, *STONE_LIGHT, 2)
    box(cv, 36, 124, 14, 4, 8, *STONE, 1)                                  # 작은 블록
    # 틈에서 새는 청백 빛 (은은하게)
    light_slit(cv, 30, 44, 34, 2)                                          # 왼쪽 기둥 세로 틈
    face(cv, 30, 44, 8, 2, "B4", N_FRONT, 2.6)                             # 직각으로 꺾인 금
    light_slit(cv, 124, 72, 22, 1)                                         # 오른쪽 기둥 틈
    face(cv, 86, 30, 3, 6, "B4", N_FRONT, 2.6)                             # 아치 끊긴 단면
    face(cv, 78, 120, 10, 2, "B4", N_FRONT, 2.5)                           # 떨어진 조각 아래 틈
    return cv


def portal_gate():
    """11단계 [6] 구역을 잇는 포탈의 돌 문틀: 직각 상자 기둥 둘 + 윗돌(오른쪽 끝이 큰 계단으로 부서짐) + 바닥 단.
    52×70 (캐릭터의 약 4배). 문 안(빛의 막·알갱이·바닥 문양)은 게임(Portal)이 그린다. 기둥 안쪽 모서리에 청백 빛 틈.
    문 안쪽 빈 곳: x 14~37, y 17~61 (Portal.OPENING 과 맞춘다)."""
    rng = rng_for("portalgate11", 0)
    W, H = 52, 70
    cv = Canvas(W, H)
    box(cv, 1, 60, 50, 3, 7, *STONE_LIGHT, 0)                              # 바닥 단 (밑 y 69)
    box(cv, 3, 14, 11, 3, 47, *STONE, 1)                                    # 왼쪽 기둥
    box(cv, 37, 18, 11, 3, 43, *STONE, 1)                                   # 오른쪽 기둥 (조금 낮게)
    box(cv, 0, 5, 49, 4, 9, *STONE_LIGHT, 0)                                # 윗돌
    cv.alpha[5:10, 43:49] = False                                           # 윗돌 오른쪽 끝이 큰 계단으로 부서짐
    cv.alpha[5:14, 46:49] = False
    face(cv, 43, 10, 3, 2, STONE_LIGHT[0], N_TOP, 2.0)
    broken_top(cv, rng, 0, 5, 42, 3, 8, 14)                                 # 윗돌 위 가장자리 몇 군데 깎임
    face(cv, 13, 24, 1, 30, "B4", N_FRONT, 2.6)                             # 기둥 안쪽 모서리 빛 틈
    face(cv, 37, 28, 1, 24, "B4", N_FRONT, 2.6)
    face(cv, 20, 9, 10, 1, "B4", N_FRONT, 2.6)                              # 윗돌 아래 빛 줄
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
    out["props/giant_gate"] = giant_gate()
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

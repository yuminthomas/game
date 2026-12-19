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


def chrono_shard(v):
    """크로놀리스 둘레 결정 파편 상자 (일부는 게임에서 떠 있음)."""
    W, H = [(12, 26), (18, 34), (8, 16), (14, 20)][v]
    cv = Canvas(W + 2, H)
    top, front = [("B5", "B2"), ("B4", "D3"), ("P4", "P1"), ("B5", "B3")][v]
    box(cv, 0, 0, W, max(3, W // 3), H - max(3, W // 3), top, front, "D2", 1, 2.6)
    return cv


def build():
    out = {}
    # 15단계 [4]: 기둥·무너진 벽·석상·메리디안 잔해는 부품 키트 설계도(data/structures/props)로, 묻힌 구조물·쓰러진 석상은 st_buried_frame·st_statue_fallen 으로 바뀌었다. 포탈 문틀은 포탈이 없어져 지움
    for v in range(2): out[f"props/arch_{v}"] = arch(v)
    for v in range(3): out[f"props/block_{v}"] = block(v)
    for v in range(3): out[f"props/rubble_{v}"] = rubble(v)
    # giant_gate 는 사용자가 직접 그린 그림(docs/reference/structures/good_gate.png 와 같음) — 만들지 않고 그대로 둔다
    out["props/giant_tower"] = giant_tower()
    out["props/chronolith_broken"] = chronolith_broken()
    for v in range(4): out[f"props/chrono_shard_{v}"] = chrono_shard(v)
    for k, cv in out.items():
        save(cv, k)
    return len(out)


if __name__ == "__main__":
    print("giants:", build())

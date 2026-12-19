"""12단계 [5] 아르데아 유적(거점 마을)의 덜 파괴된 거대한 건물들 — 밝은 돌(stone.py), 상자 규칙.

캐릭터 키(약 16px) 의 6~12배. 형태가 대부분 남아 있고, 무너진 곳은 지붕 끝·벽 윗부분 일부·기둥 한두 개만, 큰 직각 계단으로.
뚫린 곳(아치 입구·문·창·기둥 사이)은 알파 0 이라 실루엣 그림자에서도 뚫린다.
  props/v_temple      신전·회랑: 높은 기단 + 앞 계단 + 기둥 일곱 줄 + 안쪽 벽 + 지붕(오른쪽 끝 무너짐)     176×150
  props/v_hall        큰 석조 홀: 넓은 지붕 윗면(일부 무너져 안이 보임) + 앞면 아치 문·창                    160×150
  props/v_gatehouse   문루: 두 탑 + 아치형 입구 위 다리(입구는 뚫려 길이 지나감), 탑 위 큰 톱니 성가퀴           148×168
  props/v_terrace     높은 단상: 넓은 단 + 앞 가운데 계단 + 단 위 작은 사당·기둥 그루터기                     176×124
  props/v_tower       탑의 아랫부분: 받침 + 큰 몸통 + 위 작은 몸통(위가 부서짐) + 아치 문                     112×180
  props/v_house       돌집: 지붕 윗면(한 모서리 무너짐) + 문·창                                               96×100
  props/v_wall        잇는 벽: 낮은 벽 + 기둥형 벽기둥 넷 (건물과 건물 사이)                                    96×52
"""
import math

from PIL import Image, ImageDraw

from lib import Canvas, N_FRONT, N_TOP, face, rng_for, save
from palette import COLORS
import stone
from stone import FRONT, SIDE, TOP, broken_top, moss, sbox

INNER = "S2"        # 무너진 지붕 안쪽 바닥·그늘 (한 단계 어둡게)


def hole(cv, x, y, w, h, sill=True):
    cv.alpha[y:y + h, x:x + w] = False
    if sill:
        face(cv, x, y + h, w, 1, TOP, N_TOP, 2.0)


def arch_hole(cv, x, y, w, h, step=3):
    """아치형 입구: 위쪽 모서리를 큰 직각 계단 두 단으로 좁혀 둥근 대신 계단 아치 (원칙 0)."""
    cv.alpha[y + step * 2:y + h, x:x + w] = False
    cv.alpha[y + step:y + step * 2, x + step:x + w - step] = False
    cv.alpha[y:y + step, x + step * 2:x + w - step * 2] = False


def temple():
    rng = rng_for("v_temple")
    W, H = 176, 150
    cv = Canvas(W + 2, H)
    # 안쪽 벽(셀라) — 기둥 뒤, 회랑 그늘이라 앞면은 옆면색(한 단계 어둡게): 기둥이 또렷이 앞으로 나와 보인다
    sbox(cv, rng, 16, 34, 144, 6, 80, 2, bricks=False)
    face(cv, 16, 40, 144, 72, SIDE, N_FRONT, 0.8)
    hole(cv, 76, 70, 24, 40, sill=False)                 # 셀라 가운데 문 (뚫림)
    # 기단 (높은 단) + 가운데 앞 계단
    sbox(cv, rng, 0, 112, W, 8, 24, 2)
    for i in range(4):                                   # 계단: 아래로 갈수록 앞으로 (디딤판 윗면 + 챌판 앞면)
        y = 120 + i * 7
        sbox(cv, rng, 60 - i * 2, y, 56 + i * 4, 3, 4, 1, bricks=False)
    # 기둥 일곱 (하나는 부러지고 하나는 없음)
    for i in range(7):
        x = 6 + i * 24
        if i == 5: continue                              # 없어진 기둥
        top = 36 if i != 4 else 70                       # 부러진 기둥
        sbox(cv, rng, x, top, 12, 3, 116 - top - 3, 1, bricks=False)
        if i == 4: broken_top(cv, rng, x, top, 13, 8, 4, 6)
        face(cv, x - 1, 108, 14, 3, TOP, N_TOP, 2.0)    # 기둥 받침
    # 지붕(엔태블러처 + 지붕 윗면): 오른쪽 끝이 큰 계단으로 무너짐
    sbox(cv, rng, 2, 6, 172, 18, 12, 2)
    cv.alpha[0:36, 140:W + 2] = False                    # 끝 두 칸 무너짐 → 기둥 6번 자리 위가 비었음
    cv.alpha[0:14, 118:140] = False
    face(cv, 118, 14, 22, 3, TOP, N_TOP, 2.0)
    sbox(cv, rng, 140, 34, 20, 4, 6, 1, bricks=False)    # 무너진 끝에 남은 셀라 벽 윗면
    moss(cv, rng, 2, 6, 60, 24, chance=1.0)
    moss(cv, rng, 0, 112, W, 120, chance=1.0)
    return cv


def hall():
    rng = rng_for("v_hall")
    W, H = 160, 150
    cv = Canvas(W + 3, H)
    sbox(cv, rng, 0, 30, W, 40, 74, 3)                   # 큰 홀: 지붕 윗면 30~70, 앞면 70~144
    # 지붕 일부 무너짐: 오른쪽 위 안쪽이 보인다 (안쪽 뒷벽 앞면 + 바닥 그늘), 가장자리는 큰 계단
    x0, x1 = 96, 150
    face(cv, x0, 34, x1 - x0, 12, FRONT, N_FRONT, 1.2)    # 안쪽 뒷벽
    face(cv, x0, 46, x1 - x0, 20, INNER, N_TOP, 0.6)      # 안쪽 바닥(그늘)
    face(cv, x0 + 6, 30, x1 - x0 - 6, 4, TOP, N_TOP, 2.0)  # 무너진 자리 둘레 윗면 끝
    cv.alpha[24:30, x0 + 6:x1] = False
    for (a, b, d) in ((x0, x0 + 6, 4), (x1 - 8, x1, 6)):  # 무너진 가장자리 계단
        face(cv, a, 46 - d, b - a, d, TOP, N_TOP, 2.0)
    # 15단계 [4]: 안쪽 바닥에 떨어진 지붕 돌 — 그냥 어두운 사각형이 아니라 '지붕이 무너져 안이 보임'으로 읽히게
    for (bx, by, bw, bh) in ((x0 + 8, 52, 16, 10), (x0 + 26, 56, 12, 8), (x1 - 22, 50, 14, 12)):
        sbox(cv, rng, bx, by, bw, 3, bh - 3, 2, bricks=False)
    # 앞면: 가운데 아치 문, 양쪽 창 둘
    arch_hole(cv, 68, 100, 24, 44, 4)
    for wx in (22, 122):
        hole(cv, wx, 92, 12, 18)
    face(cv, 0, 70, W, 2, SIDE, N_FRONT, 1.0)            # 지붕 처마 그늘
    sbox(cv, rng, 0, 140, W, 3, 7, 3, bricks=False)      # 바닥 단
    moss(cv, rng, 0, 30, 70, 70, chance=1.0)
    return cv


def gatehouse():
    rng = rng_for("v_gate")
    W, H = 148, 168
    cv = Canvas(W + 2, H)
    for tx in (0, W - 42):                               # 두 탑
        sbox(cv, rng, tx, 30, 42, 10, 128, 2)
        for i in range(3):                               # 성가퀴: 큰 톱니 (8px 마다)
            mx = tx + 2 + i * 14
            sbox(cv, rng, mx, 18, 9, 4, 10, 1, bricks=False)
        hole(cv, tx + 16, 64, 10, 16)                    # 탑 창
    sbox(cv, rng, 42, 40, W - 84, 10, 24, 0)             # 입구 위 다리
    cv.alpha[74:H, 42:W - 42] = False                    # 아치형 입구 (길이 지나감)
    arch_hole(cv, 42, 64, W - 84, 12, 4)
    face(cv, 46, 64, W - 92, 2, SIDE, N_FRONT, 1.0)
    broken_top(cv, rng, W - 42, 18, 44, 8, 8, 14, top_h=4)   # 오른쪽 탑 성가퀴 일부 무너짐
    moss(cv, rng, 0, 30, 42, 40, chance=1.0)
    return cv


def terrace():
    rng = rng_for("v_terrace")
    W, H = 176, 124
    cv = Canvas(W + 3, H)
    sbox(cv, rng, 0, 22, W, 40, 52, 3)                   # 높은 단: 윗면 22~62, 앞면 62~114
    for i in range(8):                                   # 가운데 계단
        y = 62 + i * 7
        sbox(cv, rng, 66 - i, y, 44 + i * 2, 3, 4, 1, bricks=False)
    sbox(cv, rng, 112, 4, 44, 6, 34, 2)                  # 단 위 작은 사당
    arch_hole(cv, 126, 20, 16, 22, 3)
    for sx in (14, 40):                                  # 기둥 그루터기 (하나는 온전)
        sbox(cv, rng, sx, 12 if sx == 14 else 30, 10, 3, 40 - (12 if sx == 14 else 30), 1, bricks=False)
    broken_top(cv, rng, 112, 4, 46, 10, 8, 14, top_h=6)
    moss(cv, rng, 0, 22, 60, 62, chance=1.0)
    return cv


def tower():
    rng = rng_for("v_tower")
    W, H = 112, 180
    cv = Canvas(W + 3, H)
    sbox(cv, rng, 22, 10, 68, 10, 46, 3)                 # 위 작은 몸통
    broken_top(cv, rng, 22, 10, 70, 22, 8, 16, top_h=10)
    sbox(cv, rng, 8, 56, 96, 12, 96, 3)                  # 큰 몸통
    sbox(cv, rng, 0, 150, W, 8, 22, 3, bricks=False)     # 받침
    arch_hole(cv, 44, 118, 24, 32, 4)                    # 문
    hole(cv, 50, 80, 12, 16)                             # 창
    hole(cv, 48, 26, 10, 14)
    moss(cv, rng, 0, 150, W, 158, chance=1.0)
    return cv


def house():
    rng = rng_for("v_house")
    W, H = 96, 100
    cv = Canvas(W + 3, H)
    sbox(cv, rng, 0, 22, W, 32, 46, 3)                   # 지붕 윗면 22~54, 앞면 54~100
    cv.alpha[22:34, 66:W + 3] = False                    # 지붕 한 모서리 무너짐 (큰 계단 두 단)
    cv.alpha[22:28, 54:66] = False
    face(cv, 66, 34, W - 66, 10, FRONT, N_FRONT, 1.2)    # 안쪽 벽
    face(cv, 66, 44, W - 66, 8, INNER, N_TOP, 0.6)
    face(cv, 54, 28, 12, 3, TOP, N_TOP, 2.0); face(cv, 66, 34, W - 66, 1, TOP, N_TOP, 2.0)
    for (bx, by, bw, bh) in ((70, 44, 10, 8), (82, 46, 9, 6)):   # 15단계 [4]: 떨어진 지붕 돌 (안쪽 바닥 위)
        sbox(cv, rng, bx, by, bw, 2, bh - 2, 1, bricks=False)
    arch_hole(cv, 38, 70, 18, 30, 3)
    hole(cv, 12, 66, 10, 12)
    face(cv, 0, 54, W, 2, SIDE, N_FRONT, 1.0)
    moss(cv, rng, 0, 22, 40, 54, chance=1.0)
    return cv


def link_wall():
    rng = rng_for("v_wall")
    W, H = 96, 52
    cv = Canvas(W + 2, H)
    sbox(cv, rng, 0, 18, W, 5, 29, 2)                    # 낮은 벽
    for i, px in enumerate((0, 30, 60, 86)):             # 벽기둥 (조금 높게)
        sbox(cv, rng, px, 8, 10, 4, 40, 1, bricks=False)
    broken_top(cv, rng, 40, 18, 20, 8, 6, 10, top_h=5)   # 가운데 위 일부 무너짐
    moss(cv, rng, 0, 18, W, 23, chance=1.0)
    return cv


# ---------------------------------------------------------------- 광장 중앙 크리스탈 (12단계 [6])
CRYSTAL_FRAMES = 16
CRYSTAL_W, CRYSTAL_H = 40, 60          # 프레임 크기 (캐릭터 키의 약 3.5배)


def crystal_sheet():
    """위아래로 뾰족한 팔면체(피라미드 둘을 맞붙인 모양)가 수직축으로 도는 16 프레임 (90° 대칭이라 한 바퀴처럼 이어짐).
    이 크리스탈만 직각 규칙의 예외: 비스듬한 면을 깔끔한 픽셀 대각선으로 (선 굵기 없이 면 채우기만, 계단 흐림 없음).
    면마다 한 색 — 빛을 받는 정도에 따라 밝은 면 B5 · 중간 면 B4 · 어두운 면 B3, 오른쪽 아래 가장자리 1px 만 연분홍 P4.
    게임에서 1.0 넘게 곱해 블룸이 걸리고, 아주 천천히 돌며 위아래로 떠오른다."""
    img = Image.new("RGBA", (CRYSTAL_W * CRYSTAL_FRAMES, CRYSTAL_H), (0, 0, 0, 0))
    r, hh = 16.0, 27.0
    cx, cy = CRYSTAL_W / 2, CRYSTAL_H / 2
    light = (-0.55, -0.6, 0.58)                                   # 왼쪽 위 앞에서 오는 빛
    ln = math.sqrt(sum(v * v for v in light)); light = tuple(v / ln for v in light)
    tones = [COLORS["B3"], COLORS["B4"], COLORS["B5"]]
    pink = COLORS["P4"]
    for f in range(CRYSTAL_FRAMES):
        th = (math.pi / 2) * f / CRYSTAL_FRAMES
        eq = [(r * math.cos(th + k * math.pi / 2), r * math.sin(th + k * math.pi / 2)) for k in range(4)]   # (x, 깊이 z)
        top, bot = (0.0, -hh, 0.0), (0.0, hh, 0.0)
        faces = []
        for k in range(4):
            a = (eq[k][0], 0.0, eq[k][1]); b = (eq[(k + 1) % 4][0], 0.0, eq[(k + 1) % 4][1])
            for apex in (top, bot):
                tri = [apex, a, b]
                # 면 노멀 (바깥쪽): 무게중심 방향
                ux, uy, uz = (a[0] - apex[0], a[1] - apex[1], a[2] - apex[2]); vx, vy, vz = (b[0] - apex[0], b[1] - apex[1], b[2] - apex[2])
                nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
                gx, gy, gz = [sum(p[i] for p in tri) / 3 for i in range(3)]
                if nx * gx + ny * gy + nz * gz < 0: nx, ny, nz = -nx, -ny, -nz
                nl = math.sqrt(nx * nx + ny * ny + nz * nz); nx, ny, nz = nx / nl, ny / nl, nz / nl
                if nz <= 0.02: continue                            # 보는 쪽(+z)을 향한 면만
                faces.append((gz, tri, nx * light[0] + ny * light[1] + nz * light[2], nx, ny))
        faces.sort(key=lambda t: t[0])
        layer = Image.new("RGBA", (CRYSTAL_W, CRYSTAL_H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for gz, tri, br, nx, ny in faces:
            t = 2 if br > 0.55 else (1 if br > 0.15 else 0)
            pts = [(round(cx + p[0]), round(cy + p[1])) for p in tri]
            d.polygon(pts, fill=tones[t] + (255,))
        # 오른쪽 아래 윤곽(가장 오른쪽 허리 꼭짓점 → 아래 끝)만 연분홍 1px: 어느 프레임에서나 가장자리에 살짝 분홍
        ex = max(e[0] for e in eq)
        d.line([(round(cx + ex) - 1, round(cy)), (round(cx), round(cy + hh) - 1)], fill=pink + (255,), width=1)
        img.alpha_composite(layer, (f * CRYSTAL_W, 0))
    return img


def crystal_pedestal():
    """크리스탈 아래 낮은 돌 받침 (두 단 상자)."""
    rng = rng_for("v_pedestal")
    cv = Canvas(50, 26)
    sbox(cv, rng, 0, 8, 48, 6, 10, 2, bricks=False)
    sbox(cv, rng, 8, 2, 32, 4, 6, 2, bricks=False)
    return cv


def build():
    out = {"props/v_temple": temple(), "props/v_hall": hall(), "props/v_gatehouse": gatehouse(), "props/v_terrace": terrace(),
           "props/v_tower": tower(), "props/v_house": house(), "props/v_wall": link_wall()}
    out["props/v_pedestal"] = crystal_pedestal()
    for k, cv in out.items():
        save(cv, k)
    save(crystal_sheet(), "props/plaza_crystal", with_normal=False)     # 대각선 예외: destair·노멀 없이
    return len(out) + 1


if __name__ == "__main__":
    print("village:", build())

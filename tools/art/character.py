"""플레이어 '사각형 기사' 레이어 시트 — 7단계 상자 세계 (docs/ART_STYLE.md 7장, docs/ASSETS.md 1장).

assets/sprites/player/<레이어>/<변형>/<동작>.png — 48×48 프레임, 가로 = 프레임, 세로 = 방향 5줄
(0 아래, 1 오른쪽 아래, 2 오른쪽, 3 오른쪽 위, 4 위). 원점 (24, 42) = 발밑 가운데. 몸 높이 16px
(투구 7 = 윗면 3 + 앞면 4, 몸통 6, 다리 3).
색 4~5개: 갑옷 회청 2단계(S4 밝은 면 / S2 어두운 면), 망토 마젠타 2단계(P2 / P1), 청백 눈 틈(B5, eye 레이어 → 게임에서 발광).
갑옷·장갑·장화·투구는 회색조라 게임이 장비 색을 곱한다. 질감·무늬·이음새 선 없음.
손 위치: player/hands.json — {동작: [[ [x, y] × 방향 5 ] × 프레임]} (발밑 기준, 앞손). 무기가 프레임마다 손을 따른다.
"""
import json
import os

import numpy as np

from lib import Canvas, N_FRONT, N_SIDE, N_TOP, OUT_ROOT, face, save, sheet

FW = 48
CX, FEET = 24, 42
# 7단계: 대기 4, 달리기 6, 대시 3, 피격 2, 쓰러짐 6. 공격은 준비·휘두름·잔심·복귀 6프레임 (6장 [6])
ANIMS = {"idle": 4, "run": 6, "dash": 3, "guard": 3, "hit": 2, "die": 6, "potion": 6, "interact": 4, "charge": 4,
         "attack_slash": 6, "attack_slash2": 6, "attack_smash": 6, "attack_thrust": 6, "attack_shoot": 6, "attack_cast": 6}
LAYERS = {"cape_back": ["default", "short", "long"], "body": ["default"], "feet": ["default"], "armor": ["default", "plate"],
          "hands": ["default"], "crystal": ["0", "1", "2", "3", "4"], "helmet": ["knight", "hood", "helm"], "eye": ["default"],
          "cape_front": ["default", "short", "long"]}
CAPE_LEN = {"short": 4, "default": 6, "long": 8}
CAPE, CAPE_D = "P2", "P1"
A_LIGHT, A_DARK = "S4", "S2"
H_TOP, H_FRONT = "S5", "S3"

# 공격 앞손 자리 (몸통 위 기준 x, y) — 0 준비(당김) 1 휘두름 2~3 잔심 4~5 복귀. 오른쪽을 볼 때 기준
ATTACK_HAND = {
    "slash": [(-3, 1), (-4, 0), (6, 3), (6, 3), (5, 3), (3, 3)],       # 오른쪽 → 왼쪽 베기는 게임에서 무기 각도로
    "slash2": [(5, 4), (6, 4), (6, 1), (6, 1), (5, 2), (3, 3)],
    "smash": [(-2, -3), (-1, -5), (6, 3), (6, 4), (5, 4), (3, 3)],
    "thrust": [(0, 3), (-2, 3), (8, 3), (8, 3), (6, 3), (3, 3)],
    "shoot": [(4, 2), (4, 2), (5, 2), (5, 2), (4, 2), (4, 2)],
    "cast": [(2, 1), (1, 0), (6, 1), (6, 1), (5, 2), (3, 3)],
}
ATTACK_LUNGE = {"slash": [0, -1, 1, 1, 1, 0], "slash2": [0, -1, 1, 1, 1, 0], "smash": [0, -1, 2, 2, 1, 0],
                "thrust": [0, -1, 2, 2, 1, 0], "shoot": [0, 0, -1, -1, 0, 0], "cast": [0, -1, 1, 1, 0, 0]}


def pose(anim, f, d):
    """프레임 자세: bob(몸 아래로), legs(두 다리 x 와 길이), hand(앞손 x,y), lunge(앞으로 나감 px), cape(펄럭임 단계 0~2), lie(누움)"""
    p = dict(bob=0, legs=((-3, 3), (1, 3)), hand=(4, 2), hand_b=(-5, 2), lunge=0, cape=0, lie=0, low=0)
    if anim == "idle":
        p["bob"] = [0, 0, 1, 1][f]
    elif anim == "run":
        st = [(-3, 3), (-2, 2), (0, 3), (1, 3), (0, 2), (-2, 3)][f]
        p["legs"] = ((st[0], st[1]), (-st[0] - 2, 5 - st[1]))
        p["bob"] = [0, 1, 0, 0, 1, 0][f]; p["cape"] = [1, 2, 1, 2, 1, 2][f]
        p["hand"] = (4 if f < 3 else 3, 2); p["hand_b"] = (-5 if f < 3 else -4, 2)
    elif anim == "dash":
        p["low"] = 1; p["cape"] = 2; p["legs"] = ((-4, 2), (2, 2)); p["hand"] = (4, 3)
    elif anim == "guard":
        p["hand"] = (4, 0); p["hand_b"] = (3, 1); p["bob"] = [0, 1, 1][f]
    elif anim == "hit":
        p["bob"] = 1; p["lunge"] = -1; p["hand"] = (3, 3)
    elif anim == "die":
        p["bob"] = [1, 2, 3, 0, 0, 0][f]; p["lie"] = [0, 0, 0, 1, 2, 2][f]
    elif anim == "potion":
        p["hand"] = [(4, 2), (3, 0), (2, -2), (2, -2), (3, 0), (4, 2)][f]
    elif anim == "interact":
        p["hand"] = [(4, 2), (6, 1), (7, 1), (5, 2)][f]
    elif anim == "charge":
        p["low"] = 1; p["hand"] = (-3, 1); p["cape"] = f % 2
    elif anim.startswith("attack"):
        kind = anim.split("_")[1]
        p["hand"] = ATTACK_HAND[kind][f]
        p["lunge"] = ATTACK_LUNGE[kind][f]
        p["low"] = 1 if f in (1, 2) else 0
        p["cape"] = [0, 0, 2, 1, 1, 0][f]
        if f in (2, 3): p["legs"] = ((-4, 3), (2, 3))
    return p


def frame(layer, variant, anim, f, d):
    cv = Canvas(FW, FW)
    p = pose(anim, f, d)
    front = d in (0, 1)
    back = d in (3, 4)
    side = d in (1, 2, 3)
    if p["lie"]:
        return lying(cv, layer, variant, p["lie"])
    lx = p["lunge"] if side else 0                    # 공격 방향(오른쪽)으로 몸이 나감
    ly = p["lunge"] if d == 0 else (-p["lunge"] if d == 4 else 0)
    cx = CX + lx
    feet = FEET + max(0, ly)
    b = p["bob"] + p["low"]
    tw = 8 if d in (0, 4) else (7 if d in (1, 3) else 6)
    leg_top = feet - 3
    torso_top = leg_top - 6 + b
    head_top = torso_top - 7
    x0 = cx - tw // 2
    hw = 6
    hx = cx - hw // 2 + (1 if d == 2 else 0)
    if layer == "body":                                    # 다리 막대 (남색 속옷)
        for (lgx, ll) in p["legs"]:
            face(cv, cx + lgx, feet - ll, 2, ll, "D2", N_FRONT, 0.6)
    elif layer == "feet":
        for (lgx, ll) in p["legs"]:
            face(cv, cx + lgx, feet - 1, 2 + (1 if side else 0), 1, "S2", N_FRONT, 0.6)
    elif layer == "armor":                                 # 몸통: 밝은 면 / 어두운 면
        dark_w = 3 if d in (0, 4) else 2
        face(cv, x0, torso_top, tw - dark_w, 6, A_LIGHT, N_FRONT, 1.2)
        face(cv, x0 + tw - dark_w, torso_top, dark_w, 6, A_DARK, N_SIDE, 1.1)
        if variant == "plate":                             # 어깨 상자 (윗면 하나)
            face(cv, x0 - 1, torso_top, tw + 2, 1, "S5", N_TOP, 1.5)
    elif layer == "hands":                                 # 팔: 짧은 사각 막대
        hxf, hyf = p["hand"]
        face(cv, cx + hxf - 1, torso_top + hyf, 2, 3, "S3", N_FRONT, 1.4)
        if not back or d == 4:
            hxb, hyb = p["hand_b"]
            if d in (0, 4): hxb = -tw // 2 - 2
            face(cv, cx + hxb, torso_top + hyb, 2, 3, "S2", N_FRONT, 1.2)
    elif layer == "crystal":                               # 결정 무늬: 작은 청백 사각형 몇 개
        st = int(variant)
        if st and not back:
            px = cx - 1 if d == 0 else cx
            spots = [(0, 2), (2, 1), (-2, 3), (1, 4)][:st]
            for (sx, sy) in spots: face(cv, px + sx, torso_top + sy, 1, 1, "B5", N_FRONT, 1.6)
    elif layer == "helmet":                                # 투구 상자: 윗면 3줄 + 앞면 4줄
        face(cv, hx + 1, head_top, hw - 2, 1, H_TOP, N_TOP, 2.2)
        face(cv, hx, head_top + 1, hw, 2, H_TOP, N_TOP, 2.2)
        face(cv, hx, head_top + 3, hw, 4, H_FRONT, N_FRONT, 1.8)
        if variant == "hood":
            face(cv, hx - 1, head_top, hw + 2, 3, "S2", N_TOP, 2.3)
            face(cv, hx - 1, head_top + 3, 1, 4, "S1", N_FRONT, 1.8)
            face(cv, hx + hw, head_top + 3, 1, 4, "S1", N_FRONT, 1.8)
        elif variant == "helm":
            face(cv, cx - 1, head_top - 2, 2, 2, "S5", N_TOP, 2.5)     # 투구 꼭대기 작은 상자
    elif layer == "eye":                                   # 가로 1px 청백 눈 틈 (발광)
        if not back:
            if d == 0: face(cv, hx + 1, head_top + 4, 4, 1, "B5", N_FRONT, 2.0)
            elif d == 1: face(cv, hx + 2, head_top + 4, 3, 1, "B5", N_FRONT, 2.0)
            else: face(cv, hx + hw - 3, head_top + 4, 3, 1, "B5", N_FRONT, 2.0)
    elif layer in ("cape_back", "cape_front"):
        L = CAPE_LEN[variant]
        fl = p["cape"]                                     # 펄럭임: 끝이 1~2px 계단으로 뒤로
        if layer == "cape_front" and back:                 # 뒷모습: 등 전체를 덮는 판
            cw = tw + 2
            top = torso_top - 1
            face(cv, cx - cw // 2, top, cw, L + 3, CAPE, N_FRONT, 1.3)
            face(cv, cx + cw // 2 - 2, top, 2, L + 3, CAPE_D, N_SIDE, 1.2)
            if fl:                                         # 끝 계단 펄럭임 (양옆으로 한 칸씩)
                face(cv, cx - cw // 2 - fl, top + L + 1, fl, 2, CAPE, N_FRONT, 1.3)
                face(cv, cx + cw // 2, top + L + 2 - fl, 1, fl, CAPE_D, N_SIDE, 1.2)
        elif layer == "cape_back" and not back:
            top = torso_top
            if d == 0:                                     # 정면: 몸 양옆으로 보이는 자락
                face(cv, cx - tw // 2 - 1, top, tw + 2, L, CAPE, N_FRONT, 0.9)
                face(cv, cx - tw // 2 - 2, top + L - 2, 2, 2 + (1 if fl else 0), CAPE, N_FRONT, 0.9)
                face(cv, cx + tw // 2, top + L - 2, 2, 2 + (1 if fl else 0), CAPE_D, N_FRONT, 0.9)
            else:                                          # 옆·대각: 등 뒤(왼쪽)로 늘어진 판, 움직이면 뒤로 계단
                bx = cx - tw // 2 - 2
                face(cv, bx, top, 3, L, CAPE, N_FRONT, 0.9)
                face(cv, bx, top, 1, L, CAPE_D, N_FRONT, 0.9)
                if fl >= 1: face(cv, bx - 2, top + 2, 2, L - 3, CAPE, N_FRONT, 0.9)
                if fl >= 2: face(cv, bx - 4, top + 4, 2, L - 5 if L > 6 else 2, CAPE_D, N_FRONT, 0.9)
    return cv


def lying(cv, layer, variant, lv):
    """쓰러짐: 옆으로 누운 상자들 (lv 1 = 반쯤, 2 = 다 누움)."""
    y = FEET - 3
    k = 0 if lv == 2 else -2
    if layer == "body": face(cv, CX - 7, y + 1, 5, 2, "D2", N_FRONT, 0.6)
    elif layer == "armor": face(cv, CX - 3, y - 2 + k, 7, 4, A_LIGHT, N_TOP, 1.0); face(cv, CX - 3, y + 1 + k, 7, 1, A_DARK, N_FRONT, 0.9)
    elif layer == "helmet": face(cv, CX + 4, y - 3 + k, 5, 2, H_TOP, N_TOP, 1.4); face(cv, CX + 4, y - 1 + k, 5, 3, H_FRONT, N_FRONT, 1.2)
    elif layer == "feet": face(cv, CX - 8, y + 1, 2, 2, "S2", N_FRONT, 0.6)
    elif layer == "hands": face(cv, CX, y + 2, 3, 1, "S3", N_FRONT, 0.8)
    elif layer == "cape_back": face(cv, CX - 6, y + 2, 12, 2, CAPE, N_FRONT, 0.5); face(cv, CX - 8, y + 3, 2, 1, CAPE_D, N_FRONT, 0.5)
    return cv


def hand_table():
    """앞손 자리 (발밑 기준, 오른쪽 방향 그림 기준 — 왼쪽은 게임에서 x 뒤집음)."""
    out = {}
    for anim, nf in ANIMS.items():
        rows = []
        for f in range(nf):
            row = []
            for d in range(5):
                p = pose(anim, f, d)
                side = d in (1, 2, 3)
                lx = p["lunge"] if side else 0
                ly = p["lunge"] if d == 0 else (-p["lunge"] if d == 4 else 0)
                torso_top = (FEET + max(0, ly)) - 3 - 6 + p["bob"] + p["low"]
                hx, hy = p["hand"]
                row.append([CX + lx + hx - CX, torso_top + hy + 1 - FEET])
            rows.append(row)
        out[anim] = rows
    return out


def build():
    n = 0
    for layer, variants in LAYERS.items():
        for v in variants:
            for anim, nf in ANIMS.items():
                rows = [[frame(layer, v, anim, f, d) for f in range(nf)] for d in range(5)]
                im, nim = sheet(rows, FW, FW)
                save(im, f"player/{layer}/{v}/{anim}", nim)
                n += 1
    json.dump(hand_table(), open(os.path.join(OUT_ROOT, "player", "hands.json"), "w"), separators=(",", ":"))
    return n


if __name__ == "__main__":
    print("player sheets:", build())

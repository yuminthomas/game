"""플레이어 기사 레이어 시트 — 13단계 [2] 다시 디자인 (docs/ART_STYLE.md 7장, docs/ASSETS.md 1장).

참고(docs/reference/character/knight_ref.png)에서 '간단한 형식'만 가져옴: 큰 머리(투구)·작은 몸의 2등신, 굵고 어두운 외곽선
(검정 대신 짙은 남색 D1), 면마다 2~3단계 평평한 색, 투구 틈 하나로 된 얼굴. 실루엣·투구·색·장식은 우리 게임만의 것:
  투구 — 위가 평평한 넓은 사각 투구(윗면 S5·앞면 S4·그늘 S3), 가로로 긴 눈 틈 하나(청백 B5, eye 레이어 → 발광),
         정수리에 작은 청백 결정(기본) / 짧은 사각 볏(helm) / 두건(hood). 세로 줄무늬 바이저·깃털 없음
  갑옷 — 차가운 은회색 2단계(S4 / S3) + 짙은 남색 외곽선, 망토 — 등 뒤로 짧게 마젠타(P2 / P1), 방패 없음
키 약 18px (투구 9 + 몸통 5 + 다리 3 + 결정 2). 직각 위주, 외곽선·투구 모서리는 깔끔하게(8방향 1px 외곽선이라 모서리도 각짐).

assets/sprites/player/<레이어>/<변형>/<동작>.png — 48×48 프레임, 가로 = 프레임, 세로 = 방향 5줄
(0 아래, 1 오른쪽 아래, 2 오른쪽, 3 오른쪽 위, 4 위 — 반대쪽은 게임에서 뒤집음). 원점 (24, 42) = 발밑 가운데.
대기 4, 달리기 6, 대시 3, 피격 2, 쓰러짐 6, 물약 4 (+ 막기·상호작용·차지·공격 6종).
갑옷·장갑·장화·투구는 회색조라 게임이 장비 색을 곱한다. 질감·무늬 없음.
손 위치: player/hands.json — {동작: [[ [x, y] × 방향 5 ] × 프레임]} (발밑 기준, 앞손). 무기가 프레임마다 손을 따른다.
"""
import json
import os

import numpy as np

from lib import Canvas, N_FRONT, N_SIDE, N_TOP, OUT_ROOT, face, save, sheet

FW = 48
CX, FEET = 24, 42
# 7단계: 대기 4, 달리기 6, 대시 3, 피격 2, 쓰러짐 6. 공격은 준비·휘두름·잔심·복귀 6프레임 (6장 [6])
ANIMS = {"idle": 4, "run": 6, "dash": 3, "guard": 3, "hit": 2, "die": 6, "potion": 4, "interact": 4, "charge": 4,
         "attack_slash": 6, "attack_slash2": 6, "attack_smash": 6, "attack_thrust": 6, "attack_shoot": 6, "attack_cast": 6}
LAYERS = {"cape_back": ["default", "short", "long"], "body": ["default"], "feet": ["default"], "armor": ["default", "plate"],
          "hands": ["default"], "crystal": ["0", "1", "2", "3", "4"], "helmet": ["knight", "hood", "helm"], "eye": ["default"],
          "cape_front": ["default", "short", "long"]}
CAPE_LEN = {"short": 4, "default": 5, "long": 7}
CAPE, CAPE_D = "P2", "P1"
A_LIGHT, A_DARK = "S4", "S3"
H_TOP, H_FRONT, H_SHADE = "S5", "S4", "S3"
OUTLINE = "D1"                    # 짙은 남색 외곽선 (검정 대신)
LEG_H, TORSO_H, HELM_H = 3, 6, 9
NO_OUTLINE = ("eye", "crystal")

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
    p = dict(bob=0, legs=((-3, 3), (1, 3)), hand=(4, 3), hand_b=(-5, 3), lunge=0, cape=0, lie=0, low=0)
    if anim == "idle":
        p["bob"] = [0, 0, 1, 1][f]
    elif anim == "run":
        st = [(-3, 3), (-2, 2), (0, 3), (1, 3), (0, 2), (-2, 3)][f]
        p["legs"] = ((st[0], st[1]), (-st[0] - 2, 5 - st[1]))
        p["bob"] = [0, 1, 0, 0, 1, 0][f]; p["cape"] = [1, 2, 1, 2, 1, 2][f]
        p["hand"] = (4 if f < 3 else 3, 3); p["hand_b"] = (-5 if f < 3 else -4, 3)
    elif anim == "dash":
        p["low"] = 1; p["cape"] = 2; p["legs"] = ((-4, 2), (2, 2)); p["hand"] = (4, 3)
    elif anim == "guard":
        p["hand"] = (4, 0); p["hand_b"] = (3, 1); p["bob"] = [0, 1, 1][f]
    elif anim == "hit":
        p["bob"] = 1; p["lunge"] = -1; p["hand"] = (3, 3)
    elif anim == "die":
        p["bob"] = [1, 2, 3, 0, 0, 0][f]; p["lie"] = [0, 0, 0, 1, 2, 2][f]
    elif anim == "potion":
        p["hand"] = [(4, 2), (3, 0), (2, -2), (3, 0)][f]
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


def outline(cv):
    """8방향 1px 외곽선 (짙은 남색): 모서리까지 감싸 각진 실루엣이 또렷하다."""
    a = cv.alpha
    p = np.pad(a, 1)
    g = np.zeros_like(a)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            g |= p[1 + dy:1 + dy + a.shape[0], 1 + dx:1 + dx + a.shape[1]]
    ring = g & ~a
    ys, xs = np.nonzero(ring)
    for y, x in zip(ys, xs):
        face(cv, int(x), int(y), 1, 1, OUTLINE, N_FRONT, 0.4)
    return cv


def frame(layer, variant, anim, f, d):
    cv = Canvas(FW, FW)
    draw(cv, layer, variant, anim, f, d)
    if layer not in NO_OUTLINE and cv.alpha.any():
        outline(cv)
    return cv


def geom(anim, f, d):
    """몸 위치: 발밑·몸통 위·투구 위·너비 (hand_table 과 같은 식)."""
    p = pose(anim, f, d)
    side = d in (1, 2, 3)
    lx = p["lunge"] if side else 0                    # 공격 방향(오른쪽)으로 몸이 나감
    ly = p["lunge"] if d == 0 else (-p["lunge"] if d == 4 else 0)
    cx = CX + lx
    feet = FEET + max(0, ly)
    b = p["bob"] + p["low"]
    torso_top = feet - LEG_H - TORSO_H + b
    head_top = torso_top - HELM_H                     # 투구 바로 아래 몸통 (투구 외곽선 한 줄이 목처럼 갈라 준다)
    tw = 8 if d in (0, 4) else (7 if d in (1, 3) else 6)
    hw = 10 if d != 2 else 9
    return p, cx, feet, torso_top, head_top, tw, hw


def draw(cv, layer, variant, anim, f, d):
    p, cx, feet, torso_top, head_top, tw, hw = geom(anim, f, d)
    back = d in (3, 4)
    side = d in (1, 2, 3)
    if p["lie"]:
        lying(cv, layer, variant, p["lie"])
        return
    x0 = cx - tw // 2
    hx = cx - hw // 2 + (1 if d == 2 else 0)
    if layer == "body":                                    # 다리 (어두운 은회색 — 외곽선 남색과 구분되게)
        for (lgx, ll) in p["legs"]:
            face(cv, cx + lgx, feet - ll, 2, ll, "S2", N_FRONT, 0.6)
    elif layer == "feet":                                  # 장화: 다리 끝 한 줄 (짙게)
        for (lgx, ll) in p["legs"]:
            face(cv, cx + lgx, feet - 1, 2 + (1 if side else 0), 1, "D3", N_FRONT, 0.6)
    elif layer == "armor":                                 # 몸통: 밝은 면 / 어두운 면 (빛은 왼쪽 위)
        dark_w = 2
        face(cv, x0, torso_top, tw - dark_w, TORSO_H, A_LIGHT, N_FRONT, 1.2)
        face(cv, x0 + tw - dark_w, torso_top, dark_w, TORSO_H, A_DARK, N_SIDE, 1.1)
        if variant == "plate":                             # 어깨 상자 (윗면 하나, 양옆으로 1px)
            face(cv, x0 - 1, torso_top + 1, tw + 2, 1, "S5", N_TOP, 1.5)
    elif layer == "hands":                                 # 주먹: 작은 사각 (앞손·뒷손)
        hxf, hyf = p["hand"]
        face(cv, cx + hxf - 1, torso_top + hyf, 2, 2, "S4", N_FRONT, 1.4)
        if not back or d == 4:
            hxb, hyb = p["hand_b"]
            if d in (0, 4): hxb = -tw // 2 - 2
            face(cv, cx + hxb, torso_top + hyb, 2, 2, "S3", N_FRONT, 1.2)
    elif layer == "crystal":                               # 가슴 결정 무늬: 작은 청백 사각형 몇 개
        st = int(variant)
        if st and not back:
            px = cx - 1 if d == 0 else cx
            spots = [(0, 1), (2, 2), (-2, 2), (1, 3)][:st]
            for (sx, sy) in spots: face(cv, px + sx, torso_top + sy, 1, 1, "B5", N_FRONT, 1.6)
    elif layer == "helmet":                                # 위가 평평한 넓은 사각 투구
        if variant == "hood":                              # 두건: 둥글지 않게 계단 두 단으로 감싼 천
            face(cv, hx + 1, head_top, hw - 2, 2, "S2", N_TOP, 2.3)
            face(cv, hx, head_top + 1, hw, 2, "S2", N_TOP, 2.3)
            face(cv, hx, head_top + 3, hw, HELM_H - 3, "S1", N_FRONT, 1.8)
            if not back: face(cv, hx + 2, head_top + 4, hw - 4, 3, "D2", N_FRONT, 1.6)   # 두건 안 그늘
            return
        face(cv, hx, head_top, hw, 2, H_TOP, N_TOP, 2.2)                        # 윗면 (평평)
        face(cv, hx, head_top + 2, hw, HELM_H - 2, H_FRONT, N_FRONT, 1.8)       # 앞면
        shade_w = 2 if d != 2 else 3
        if not back:
            face(cv, hx + hw - shade_w, head_top + 2, shade_w, HELM_H - 2, H_SHADE, N_SIDE, 1.7)
        else:
            face(cv, hx, head_top + 2, 2, HELM_H - 2, H_SHADE, N_SIDE, 1.7)
        face(cv, hx, head_top + HELM_H - 1, hw, 1, H_SHADE, N_FRONT, 1.6)        # 아래 테 (턱)
        if variant == "helm":                              # 짧은 사각 볏 (정수리 가운데)
            face(cv, cx - 1, head_top - 3, 3, 3, "S5", N_TOP, 2.5)
        else:                                              # 기본: 정수리에 작은 청백 결정 (윗면 밝게)
            face(cv, cx - 1, head_top - 2, 2, 2, "B4", N_FRONT, 2.4)
            face(cv, cx - 1, head_top - 2, 1, 1, "B5", N_TOP, 2.5)
    elif layer == "eye":                                   # 가로로 긴 눈 틈 하나 (청백, 발광)
        if not back:
            ey = head_top + 5
            if d == 0: face(cv, hx + 2, ey, hw - 4, 1, "B5", N_FRONT, 2.0)
            elif d == 1: face(cv, hx + 4, ey, hw - 5, 1, "B5", N_FRONT, 2.0)
            else: face(cv, hx + hw - 4, ey, 4, 1, "B5", N_FRONT, 2.0)
    elif layer in ("cape_back", "cape_front"):
        L = CAPE_LEN[variant]
        fl = p["cape"]                                     # 펄럭임: 끝이 1~2px 계단으로 뒤로
        if layer == "cape_front" and back:                 # 뒷모습: 등을 덮는 짧은 판
            cw = tw
            top = torso_top + 1
            face(cv, cx - cw // 2, top, cw, L, CAPE, N_FRONT, 1.3)
            face(cv, cx + cw // 2 - 2, top, 2, L, CAPE_D, N_SIDE, 1.2)
            if fl:                                         # 끝 계단 펄럭임 (양옆으로 한 칸씩)
                face(cv, cx - cw // 2 - fl, top + L - 1, fl, 2, CAPE, N_FRONT, 1.3)
                face(cv, cx + cw // 2, top + L - fl, 1, fl, CAPE_D, N_SIDE, 1.2)
        elif layer == "cape_back" and not back:
            top = torso_top
            if d == 0:                                     # 정면: 몸 양옆으로 살짝 보이는 자락
                face(cv, cx - tw // 2 - 1, top + 1, tw + 2, L, CAPE, N_FRONT, 0.9)
                if fl:
                    face(cv, cx - tw // 2 - 2, top + L - 1, 1, 2, CAPE, N_FRONT, 0.9)
                    face(cv, cx + tw // 2 + 1, top + L - 1, 1, 2, CAPE_D, N_FRONT, 0.9)
            else:                                          # 옆·대각: 등 뒤(왼쪽)로 짧게, 움직이면 끝이 뒤로 계단
                bx = cx - tw // 2 - 2
                face(cv, bx, top + 1, 3, L, CAPE, N_FRONT, 0.9)
                face(cv, bx, top + 1, 1, L, CAPE_D, N_FRONT, 0.9)
                if fl >= 1: face(cv, bx - 2, top + 2, 2, L - 2, CAPE, N_FRONT, 0.9)
                if fl >= 2: face(cv, bx - 3, top + 3, 1, max(2, L - 3), CAPE_D, N_FRONT, 0.9)


def lying(cv, layer, variant, lv):
    """쓰러짐: 옆으로 누운 상자들 (lv 1 = 반쯤, 2 = 다 누움). 큰 투구가 옆으로 눕는다."""
    y = FEET - 3
    k = 0 if lv == 2 else -2
    if layer == "body": face(cv, CX - 8, y + 1, 4, 2, "D2", N_FRONT, 0.6)
    elif layer == "armor": face(cv, CX - 4, y - 2 + k, 6, 4, A_LIGHT, N_TOP, 1.0); face(cv, CX - 4, y + 1 + k, 6, 1, A_DARK, N_FRONT, 0.9)
    elif layer == "helmet":
        face(cv, CX + 2, y - 5 + k, 8, 3, H_TOP, N_TOP, 1.4); face(cv, CX + 2, y - 2 + k, 8, 4, H_FRONT, N_FRONT, 1.2)
        face(cv, CX + 8, y - 5 + k, 2, 7, H_SHADE, N_SIDE, 1.2)
    elif layer == "feet": face(cv, CX - 9, y + 1, 2, 2, "S3", N_FRONT, 0.6)
    elif layer == "hands": face(cv, CX - 1, y + 2, 2, 1, "S4", N_FRONT, 0.8)
    elif layer == "cape_back": face(cv, CX - 6, y + 2, 10, 2, CAPE, N_FRONT, 0.5); face(cv, CX - 8, y + 3, 2, 1, CAPE_D, N_FRONT, 0.5)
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
                torso_top = (FEET + max(0, ly)) - LEG_H - TORSO_H + p["bob"] + p["low"]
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

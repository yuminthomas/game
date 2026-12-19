"""무기·아이콘·스킬 아이콘·몬스터 (docs/ASSETS.md 2~4장, 원칙 0: 직선·직각).

weapons/<무기id>.png  40×16, 오른쪽을 향함, 손잡이 쥐는 점 (4, 8) = 손잡이 한가운데 (13단계). 날은 밝은 은색 + 등급색 테두리, 손잡이 어둡게, 짙은 남색 외곽선
icons/<아이템id>.png  16×16 (방어구·소모품·재료·스킬서·동작·창 단축키)
skills/<스킬id>.png   16×16 (무기군 색 바탕 + 동작 유형 무늬)
enemies/<이름>.png     32×32 프레임, 가로 4 × 세로 5 (대기4 / 이동4 / 예고2 / 공격3 / 피격1), 오른쪽을 봄, 발밑 (16, 30)
"""
import json
import os

import numpy as np

from lib import Canvas, col, outline, rng_for, save

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
GRADE_BLADE = {"common": ("S3", "S5"), "rare": ("B3", "B5"), "epic": ("V2", "P3"), "legendary": ("F2", "F4"), "mythic": ("P2", "P4"), "chrono": ("B4", "S6")}
CLASS_COL = {"sword": "B2", "greatsword": "S2", "dagger": "V1", "spear": "T3", "bow": "E3", "staff": "P1", "chrono": "B3"}


def R(cv, x, y, w, h, c, hgt=1.0):
    x, y, w, h = int(x), int(y), int(w), int(h)
    x0, y0, x1, y1 = max(0, x), max(0, y), min(cv.w, x + w), min(cv.h, y + h)
    if x1 > x0 and y1 > y0:
        cv.rgb[y0:y1, x0:x1] = col(c); cv.alpha[y0:y1, x0:x1] = True; cv.height[y0:y1, x0:x1] = hgt


def load(name):
    return json.load(open(os.path.join(ROOT, "data", name + ".json"), encoding="utf-8"))


# ---------------------------------------------------------------- 무기
def weapon(w, outlined=True):
    """13단계 [3]: 2등신 기사(키 약 20px)에 맞춘 크기. 손잡이 쥐는 점 (4, 8) 이 손잡이 한가운데라 주먹이 손잡이를 감싼다.
    x: 0 끝 장식(폼멜) · 1~5 손잡이 · 6 가드(어두운 금속, 날에 수직) · 7~ 날 / 자루. 쉬는 자세는 게임에서 위로 세워 든다.
    크기(전체 길이): 검 16~18px(키의 80~90%) · 대검 20~22 · 단검 11~12 · 창 26(자루 아래쪽을 쥠) · 지팡이 22 · 활 14(세로).
    날은 밝은 은색(S6) 가운데 + 위·아래 테두리 등급색(밝은·어두운), 끝은 가운데 1px. 질감 없음."""
    cls, grade = w["class"], w["grade"]
    rng = rng_for("wpn13", w["id"])
    cv = Canvas(40, 16)
    dark, light = GRADE_BLADE.get(grade, GRADE_BLADE["common"])
    hilt = ["E1", "D2", "V0"][rng.integers(0, 3)]
    guard = ["S2", "D3", "E1"][rng.integers(0, 3)]
    if cls in ("sword", "greatsword", "dagger"):
        L = {"sword": 10 + rng.integers(0, 2), "greatsword": 13 + rng.integers(0, 2), "dagger": 5 + rng.integers(0, 2)}[cls]
        bw = {"sword": 3, "greatsword": 5, "dagger": 3}[cls]
        R(cv, 0, 7, 1, 3, guard, 1.0)                                                  # 폼멜
        R(cv, 1, 7, 5, 2, hilt, 1.0)                                                   # 손잡이 (쥐는 점 x 4)
        R(cv, 6, 8 - bw // 2 - 1, 1, bw + 2, guard, 1.2)                               # 가드 (날에 수직, 1px)
        y0 = 8 - bw // 2
        R(cv, 7, y0, L, bw, "S6", 1.6)                                                 # 날: 밝은 은색
        R(cv, 7, y0, L, 1, light, 1.6)                                                 # 위 테두리 (등급색 밝게)
        R(cv, 7, y0 + bw - 1, L, 1, dark, 1.5)                                         # 아래 테두리 (등급색 어둡게)
        R(cv, 7 + L, y0 + bw // 2, 1, 1, "S6", 1.6)                                    # 끝
        if cls == "greatsword": R(cv, 7, y0 + 2, 3, 1, dark, 1.5)                     # 대검 날 밑동 홈
    elif cls == "spear":
        R(cv, 0, 7, 22, 2, hilt, 1.0); R(cv, 0, 7, 22, 1, "E3", 1.1)                   # 자루 (쥐는 점 x 4)
        R(cv, 21, 6, 1, 4, guard, 1.2)                                                 # 날 밑 띠
        R(cv, 22, 6, 4, 4, "S6", 1.6); R(cv, 22, 6, 4, 1, light, 1.6); R(cv, 22, 9, 4, 1, dark, 1.5)
        R(cv, 26, 7, 2, 2, "S6", 1.6); R(cv, 26, 8, 2, 1, dark, 1.5)                   # 창끝 (계단)
    elif cls == "bow":
        # 활대: 세로로 선 계단형 (손 쥐는 점 x 4 가 활 가운데), 시위는 수직선
        for (x, y, h) in ((4, 6, 4), (3, 3, 3), (2, 1, 2), (3, 10, 3), (4, 13, 2)):
            R(cv, x, y, 2, h, dark, 1.4)
        R(cv, 2, 1, 1, 2, light, 1.5); R(cv, 3, 3, 1, 3, light, 1.5)
        R(cv, 6, 1, 1, 14, "S5", 1.0)                                                  # 시위
        R(cv, 5, 1, 1, 1, dark, 1.4); R(cv, 5, 14, 1, 1, dark, 1.4)
        R(cv, 3, 7, 3, 2, hilt, 1.2)                                                   # 손잡이
    elif cls == "staff":
        R(cv, 0, 7, 17, 2, hilt, 1.0); R(cv, 0, 7, 17, 1, "E3", 1.1)                   # 자루
        R(cv, 17, 5, 1, 6, guard, 1.2); R(cv, 18, 5, 4, 6, dark, 1.6); R(cv, 19, 6, 2, 4, light, 1.8)   # 머리 결정
        R(cv, 22, 7, 1, 2, dark, 1.6)
    if outlined: outline(cv)
    return cv


# 14단계 [7] 쉬는 자세용 비스듬한 무기: 앞손에 쥐고 칼끝이 위쪽 바깥으로 45도. 직각 규칙의 예외로 계단 없는 1:1 대각선.
# 곧은 무기 그림(외곽선 전)의 한 행 = 대각선 한 줄, 손잡이 쪽(가드까지)은 1칸 = 대각 1걸음, 날은 √2 로 줄여 보이는 길이를 곧은 그림과 같게.
# 그 뒤 8방향 외곽선. weapons_rest/<id>.png (32×32, 쥐는 점 REST_PIVOT, 오른쪽 위를 향함 — 게임에서 왼쪽은 좌우 뒤집음)
REST_W = 32
REST_PIVOT = (8, 23)
REST_GUARD = 2            # 곧은 그림에서 쥐는 점(x 4) → 가드(x 6) 거리


def rest_weapon(w):
    src = weapon(w, outlined=False)
    cv = Canvas(REST_W, REST_W)
    px, py = REST_PIVOT
    for Y in range(REST_W):
        for X in range(REST_W):
            a, b = X - px, Y - py
            along, c = a - b, a + b                 # 대각 걸음(×2) · 대각선 번호(= 곧은 그림의 행 차이)
            k = along / 2.0
            u = int(np.floor(k + 0.5)) if k <= REST_GUARD else REST_GUARD + int(np.floor((k - REST_GUARD) * 1.4142 + 0.5))
            sx, sy = 4 + u, 8 + c
            if 0 <= sx < src.w and 0 <= sy < src.h and src.alpha[sy, sx]:
                cv.rgb[Y, X] = src.rgb[sy, sx]; cv.alpha[Y, X] = True; cv.height[Y, X] = src.height[sy, sx]
    outline(cv)
    return cv


# ---------------------------------------------------------------- 아이콘
def frame16(bg="D1", rim="D3"):
    cv = Canvas(16, 16)
    R(cv, 0, 0, 16, 16, bg, 0.5); R(cv, 0, 0, 16, 1, rim, 0.5); R(cv, 0, 15, 16, 1, "D0", 0.5)
    return cv


def icon_item(iid, kind):
    rng = rng_for("icon7", iid)
    cv = Canvas(16, 16)
    pal = {"potion": ("P1", "P3", "P4"), "herb_bundle": ("T2", "T4", "T6"), "stamina_candy": ("F2", "F3", "F4"),
           "return_sand": ("B2", "B4", "B5"), "oblivion_sand": ("V1", "V2", "P3"), "antidote": ("T3", "T5", "T7")}
    if kind == "consumable":
        a, b, c = pal.get(iid, ("B2", "B4", "B5"))
        R(cv, 6, 1, 4, 3, "E2"); R(cv, 4, 4, 8, 10, a); R(cv, 4, 4, 8, 1, b); R(cv, 5, 6, 2, 6, c); R(cv, 4, 13, 8, 1, "D1")
        if iid == "herb_bundle":
            cv = Canvas(16, 16)
            for x in (4, 7, 10): R(cv, x, 3, 2, 10, a); R(cv, x, 3, 2, 2, c)
            R(cv, 3, 9, 10, 2, "E2")
    elif kind == "material":
        base = {"time_sand": ("E3", "E4", "F3"), "slime_goo": ("T2", "T4", "T6"), "wolf_hide": ("S1", "S2", "S3"),
                "firefly_dust": ("T3", "T6", "T7"), "moss_chunk": ("T1", "T3", "T4"), "glow_spore": ("P1", "P3", "P4"),
                "stag_antler": ("E2", "E3", "E4"), "chrono_shard": ("B3", "B4", "B5")}
        if iid.startswith("dust_"):
            g = iid.split("_")[1]
            a, b = GRADE_BLADE.get(g, ("S3", "S5")); base[iid] = (a, b, b)
        a, b, c = base.get(iid, ("S2", "S3", "S4"))
        if iid in ("chrono_shard",) or iid.startswith("dust_"):
            R(cv, 6, 2, 4, 12, a); R(cv, 7, 1, 2, 2, c); R(cv, 6, 2, 1, 12, b); R(cv, 3, 7, 3, 6, a); R(cv, 3, 7, 1, 6, b)
        elif iid == "stag_antler":
            R(cv, 3, 3, 2, 11, a); R(cv, 3, 3, 9, 2, b); R(cv, 7, 3, 2, 6, a); R(cv, 10, 1, 2, 4, c)
        else:
            R(cv, 3, 6, 10, 7, a); R(cv, 5, 4, 7, 3, b); R(cv, 5, 4, 3, 1, c); R(cv, 3, 12, 10, 1, "D1")
    elif kind == "armor":
        slot = "helm" if ("helm" in iid or "hood" in iid) else ("ring" if "ring" in iid else ("neck" if "necklace" in iid else
               ("gloves" if "glove" in iid else ("boots" if "boot" in iid else "body"))))
        a, b = ("S2", "S4") if "patrol" in iid else ("E2", "E3")
        if slot == "helm":
            R(cv, 4, 3, 8, 9, a); R(cv, 4, 3, 8, 1, b); R(cv, 6, 7, 5, 1, "D0")
            if "hood" in iid: R(cv, 3, 2, 10, 3, b); R(cv, 3, 4, 1, 9, a)
        elif slot == "body":
            R(cv, 3, 4, 10, 9, a); R(cv, 3, 4, 10, 1, b); R(cv, 1, 4, 2, 4, a); R(cv, 13, 4, 2, 4, a); R(cv, 6, 4, 4, 2, "D1")
        elif slot == "gloves":
            R(cv, 3, 5, 4, 7, a); R(cv, 9, 5, 4, 7, a); R(cv, 3, 5, 4, 1, b); R(cv, 9, 5, 4, 1, b)
        elif slot == "boots":
            R(cv, 3, 4, 3, 9, a); R(cv, 3, 11, 5, 2, a); R(cv, 9, 4, 3, 9, a); R(cv, 9, 11, 5, 2, a); R(cv, 3, 4, 3, 1, b)
        elif slot == "ring":
            R(cv, 4, 5, 8, 7, "F3"); R(cv, 6, 7, 4, 3, "D0"); cv.alpha[7:10, 6:10] = False; R(cv, 6, 3, 4, 2, "P3")
        else:
            R(cv, 4, 2, 1, 7, "S3"); R(cv, 11, 2, 1, 7, "S3"); R(cv, 4, 2, 8, 1, "S3"); R(cv, 6, 9, 4, 4, "T6"); R(cv, 7, 10, 2, 2, "T7")
    return cv


def icon_book(tier):
    c = {"old": ("E2", "E3"), "trainee": ("T2", "T4"), "master": ("V1", "V2"), "meridian": ("F1", "F3"), "chrono": ("B2", "B4")}[tier]
    cv = Canvas(16, 16)
    R(cv, 3, 2, 10, 12, c[0]); R(cv, 3, 2, 10, 1, c[1]); R(cv, 4, 3, 1, 10, c[1]); R(cv, 11, 3, 2, 11, "S4")
    R(cv, 6, 6, 4, 4, "B4" if tier == "chrono" else "S5"); R(cv, 7, 7, 2, 2, c[0])
    return cv


ACTIONS = {
    "attack": [(3, 11, 9, 2, "S4"), (11, 9, 2, 2, "S5"), (2, 10, 2, 4, "E2")],
    "dash": [(2, 6, 8, 1, "B3"), (4, 9, 8, 1, "B4"), (2, 12, 6, 1, "B3"), (11, 5, 3, 8, "S4")],
    "interact": [(5, 3, 6, 6, "S4"), (6, 9, 4, 4, "S3"), (7, 5, 2, 2, "D1")],
    "parry": [(4, 2, 8, 12, "S3"), (4, 2, 8, 1, "S5"), (7, 4, 2, 8, "B4")],
    "menu": [(3, 4, 10, 2, "S4"), (3, 7, 10, 2, "S4"), (3, 10, 10, 2, "S4")],
    "minimap": [(2, 2, 12, 12, "T2"), (2, 2, 12, 1, "T4"), (6, 6, 3, 3, "B5"), (10, 4, 2, 7, "E3")],
    "win_inventory": [(3, 5, 10, 9, "E2"), (3, 5, 10, 1, "E3"), (6, 3, 4, 3, "E1"), (7, 8, 2, 2, "F3")],
    "win_equipment": [(4, 3, 8, 10, "S3"), (4, 3, 8, 1, "S5"), (7, 5, 2, 6, "S1")],
    "win_stats": [(3, 10, 2, 4, "T4"), (7, 6, 2, 8, "T5"), (11, 3, 2, 11, "T6")],
    "win_skills": [(7, 2, 2, 12, "B4"), (3, 7, 10, 2, "B4"), (6, 6, 4, 4, "B5")],
    "win_keyconfig": [(2, 5, 12, 7, "S2"), (2, 5, 12, 1, "S4"), (4, 7, 2, 2, "S5"), (7, 7, 2, 2, "S5"), (10, 7, 2, 2, "S5")],
    "win_worldmap": [(2, 3, 12, 10, "E3"), (2, 3, 12, 1, "E4"), (5, 5, 3, 3, "T3"), (9, 8, 3, 3, "B3")],
    "win_codex": [(3, 2, 10, 12, "V1"), (3, 2, 10, 1, "V2"), (5, 5, 6, 1, "S4"), (5, 8, 6, 1, "S4")],
}


def icon_action(a):
    cv = Canvas(16, 16)
    for (x, y, w, h, c) in ACTIONS[a]: R(cv, x, y, w, h, c)
    return cv


GLYPH = {
    "blade": [(7, 2, 2, 9, "L"), (5, 11, 6, 1, "M"), (7, 12, 2, 2, "D")],
    "arrow": [(2, 7, 9, 2, "M"), (10, 5, 2, 6, "L"), (12, 6, 2, 4, "L"), (2, 6, 2, 4, "D")],
    "ring": [(3, 3, 10, 2, "L"), (3, 11, 10, 2, "L"), (3, 3, 2, 10, "L"), (11, 3, 2, 10, "L"), (7, 7, 2, 2, "M")],
    "down": [(7, 2, 2, 8, "L"), (5, 8, 6, 2, "M"), (3, 12, 10, 2, "D")],
    "time": [(4, 2, 8, 2, "L"), (4, 12, 8, 2, "L"), (6, 4, 4, 2, "M"), (6, 10, 4, 2, "M"), (7, 6, 2, 4, "L")],
    "hook": [(3, 3, 2, 10, "L"), (3, 11, 9, 2, "L"), (10, 6, 2, 5, "M")],
    "spin": [(3, 3, 7, 2, "L"), (11, 3, 2, 7, "L"), (6, 11, 7, 2, "L"), (3, 6, 2, 7, "L")],
}
BEHAVIOR_GLYPH = {"strike": "blade", "dash_strike": "blade", "spin": "spin", "counter": "blade", "multi_teleport": "spin",
                  "beam": "arrow", "aura": "ring", "buff": "ring", "leap": "down", "charge_slam": "down", "multi_slam": "down",
                  "teleport_behind": "hook", "clones": "time", "projectile": "arrow", "throw_recall": "hook", "backstep_shot": "arrow",
                  "trap": "ring", "aimed_shot": "arrow", "zone": "ring", "frozen_arrows": "arrow", "chain": "arrow", "shield": "ring",
                  "blink": "hook", "slow_field": "ring", "rewind": "time", "echo": "time", "time_stop": "time", "chrono_burst": "spin"}


def icon_skill(s, i):
    cls = s["cls"]
    bg = {"sword": "B0", "greatsword": "S0", "dagger": "V0", "spear": "T0", "bow": "E0", "staff": "P0", "chrono": "D2"}[cls]
    lt = {"sword": "B4", "greatsword": "S5", "dagger": "V2", "spear": "T6", "bow": "E4", "staff": "P3", "chrono": "B5"}[cls]
    md = {"sword": "B2", "greatsword": "S3", "dagger": "V1", "spear": "T4", "bow": "E3", "staff": "P2", "chrono": "B3"}[cls]
    cv = frame16(bg, md)
    for (x, y, w, h, t) in GLYPH[BEHAVIOR_GLYPH.get(s["behavior"]["type"], "blade")]:
        R(cv, x, y, w, h, {"L": lt, "M": md, "D": "D0"}[t], 1.0)
    for k in range(min(4, i % 5)):                    # 같은 무늬의 스킬을 구분하는 작은 점 (직사각형)
        R(cv, 1 + k * 3, 1, 2, 1, lt, 1.0)
    return cv


# ---------------------------------------------------------------- 몬스터
def monster_frame(kind, row, f):
    """7단계 상자 세계: 몬스터도 상자(밝은 윗면 + 어두운 앞면), 평평한 면, 빛나는 눈·결정만 작은 디테일.
    줄: 0 대기4 / 1 이동4 / 2 예고2 / 3 공격3 / 4 피격1. 오른쪽을 봄, 발밑 (16, 30)."""
    from lib import box as B, face, N_FRONT
    cv = Canvas(32, 32)
    feet = 30
    hit = row == 4
    if kind == "dew_slime":
        sq = [[0, 1, 0, 1], [0, 2, 0, 1], [2, 3], [3, 0, 1], [1]][row][f]
        w, h = 14 + sq * 2, 11 - sq
        x = 16 - w // 2 + ([0, 1, 2, 1][f] if row == 1 else 0) + (3 if row == 3 and f == 1 else 0)
        top_c, front_c = ("S6", "S4") if hit else ("T5", "T3")
        B(cv, x, feet - h, w, max(3, h * 2 // 5), h - max(3, h * 2 // 5), top_c, front_c, "T1", 1)
        eye = "P3" if row == 2 else "B5"
        ey = feet - h + max(3, h * 2 // 5) + 1
        face(cv, x + w - 7, ey, 2, 2, eye, N_FRONT, 1.6); face(cv, x + w - 3, ey, 2, 2, eye, N_FRONT, 1.6)
    elif kind == "thorn_rabbit":
        hop = [[0, 0, 1, 0], [0, 2, 3, 1], [0, 1], [0, 2, 1], [0]][row][f]
        x = 7 + (4 if row == 3 and f == 1 else 0)
        y = feet - 10 - hop
        top_c, front_c = ("S6", "S4") if hit else ("E4", "E2")
        B(cv, x, y + 3, 12, 3, 5, top_c, front_c, "E1", 1)                 # 몸 상자
        B(cv, x + 10, y, 6, 2, 4, top_c, front_c, "E1", 1)                 # 머리 상자
        face(cv, x + 11, y - 6, 2, 6, front_c, N_FRONT, 1.5); face(cv, x + 14, y - 7, 2, 7, "E1", N_FRONT, 1.4)   # 귀 막대
        face(cv, x + 14, y + 3, 1, 1, "P3", N_FRONT, 1.6)                  # 빛나는 눈
        for k in range(2): face(cv, x + 2 + k * 4, y + 1, 2, 2, "P2", N_FRONT, 1.6)      # 등의 가시 (상자)
        if row == 2: face(cv, x + 1, y + 2, 10, 1, "P3", N_FRONT, 1.7)
        face(cv, x + 1, feet - 2 - (0 if row == 3 else hop), 3, 2, "E1", N_FRONT, 0.9); face(cv, x + 9, feet - 2 - hop, 3, 2, "E1", N_FRONT, 0.9)
    elif kind == "dummy":
        sh = [[0, 0, 0, 0], [0, 0, 0, 0], [0, 1], [0, 1, 0], [1]][row][f]
        face(cv, 15, 10, 3, 20, "E2", N_FRONT, 1.0)                        # 기둥
        B(cv, 7 + sh, 12, 18, 1, 2, "E3", "E2", hgt=1.1)                   # 가로대
        B(cv, 11 + sh, 2, 10, 3, 6, "S6" if hit else "E4", "S4" if hit else "E3", "E2", 1, 1.3)   # 머리 상자
        face(cv, 13 + sh, 7, 2, 1, "D1", N_FRONT, 1.3); face(cv, 17 + sh, 7, 2, 1, "D1", N_FRONT, 1.3)
        face(cv, 11, 28, 11, 2, "S1", N_FRONT, 0.8)
    elif kind == "test_brute":
        lean = [[0, 0, 0, 0], [0, 1, 0, 1], [-1, -2], [-2, 2, 1], [-1]][row][f]
        x = 9 + lean
        top_c, front_c = ("S6", "S4") if hit else ("V2", "V1")
        B(cv, x, 10, 14, 4, 14, top_c, front_c, "V0", 1)                   # 몸 상자
        B(cv, x + 3, 2, 9, 3, 5, top_c, front_c, "V0", 1, 1.4)             # 머리 상자
        face(cv, x + 6, 6, 5, 1, "B5" if row != 2 else "P3", N_FRONT, 1.6) # 빛나는 눈 틈
        face(cv, x + 1, 27, 4, 3, "V0", N_FRONT, 0.9); face(cv, x + 9, 27, 4, 3, "V0", N_FRONT, 0.9)
        arm = [(14, 14), (14, 14), (12, 6), (17, 15), (13, 12)][row]
        face(cv, x + arm[0], arm[1], 7 if row == 3 and f == 1 else 4, 3, "S3", N_FRONT, 1.5)
    return cv


def monster(kind):
    from lib import sheet
    rows = [[monster_frame(kind, r, f) for f in range(n)] for r, n in enumerate([4, 4, 2, 3, 1])]
    return sheet(rows, 32, 32)


def weapon_icon(cv, cls):
    """무기 그림을 16×16 아이콘으로: 열을 건너뛰어 줄이고 (최근접) 90° 돌려 날이 위를 향하게 세운다. 대각선 없음."""
    ys, xs = np.nonzero(cv.alpha)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    rgb, al = cv.rgb[y0:y1, x0:x1], cv.alpha[y0:y1, x0:x1]
    if cls != "bow":
        L = x1 - x0
        if L > 14:
            keep = np.unique(np.round(np.linspace(0, L - 1, 14)).astype(int))
            rgb, al = rgb[:, keep], al[:, keep]
        rgb, al = np.rot90(rgb), np.rot90(al)                 # 오른쪽 → 위
    out = Canvas(16, 16)
    h, w = al.shape
    h, w = min(h, 16), min(w, 16)
    oy, ox = (16 - h) // 2, (16 - w) // 2
    out.rgb[oy:oy + h, ox:ox + w] = rgb[:h, :w]
    out.alpha[oy:oy + h, ox:ox + w] = al[:h, :w]
    return out


def build():
    n = 0
    for w in load("weapons")["weapons"]:
        cv = weapon(w)
        save(cv, f"weapons/{w['id']}")
        if w["class"] != "bow": save(rest_weapon(w), f"weapons_rest/{w['id']}")      # 14단계 [7] (활은 세로 그대로)
        save(weapon_icon(cv, w["class"]), f"icons/{w['id']}", with_normal=False); n += 1
    items = load("items")
    for key, kind in (("armor", "armor"), ("consumables", "consumable"), ("materials", "material")):
        for it in items[key]:
            save(icon_item(it["id"], kind), f"icons/{it['id']}", with_normal=False); n += 1
    for t in ("old", "trainee", "master", "meridian", "chrono"): save(icon_book(t), f"icons/book_{t}", with_normal=False); n += 1
    for a in ACTIONS: save(icon_action(a), f"icons/action_{a}", with_normal=False); n += 1
    for i, s in enumerate(load("skills")["skills"]): save(icon_skill(s, i), f"skills/{s['id']}", with_normal=False); n += 1
    for kind in ("dew_slime", "thorn_rabbit", "dummy", "test_brute"):
        im, nim = monster(kind)
        save(im, f"enemies/{kind}", nim); n += 1
    import monsters                                           # 15단계 5: 번영의 숲 몬스터 (정예·중간보스는 큰 프레임)
    for kind in monsters.KINDS:
        (im, nim), _F = monsters.monster(kind)
        save(im, f"enemies/{kind}", nim); n += 1
    return n


if __name__ == "__main__":
    print("gear:", build())

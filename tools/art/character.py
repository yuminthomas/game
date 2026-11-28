"""플레이어 '간단한 기사' 레이어 시트 + 무기 54종 + 몬스터(이슬 슬라임, 가시 토끼).

시트: 가로 = 프레임, 세로 = 방향 5줄 (0 아래, 1 아래대각, 2 옆(오른쪽), 3 위대각, 4 위). 프레임 48×48, 발밑 (24, 42).
레이어: cape_back, body, feet, armor, hands, crystal(0~4), helmet(knight/hood/helm), cape_front.
"""
import math

import numpy as np

from lib import Sprite, save, seeded, sheet
from palette import COLORS

F = 48
CX, FEET = 24, 42
ANIMS = {
    "idle": 4, "run": 6, "dash": 4, "guard": 3, "hit": 2, "die": 8, "potion": 6, "interact": 4, "charge": 4,
    "attack_slash": 3, "attack_thrust": 3, "attack_smash": 3, "attack_shoot": 3, "attack_cast": 3,
}


def pose(anim, f):
    """프레임별 자세: bob(상체 위아래), leg(다리 벌림 -1~1), arm(무기 팔: -1 뒤로 ~ 1 앞으로), lean(앞으로 기울기), sink(주저앉기), cape(망토 날림 0~2)."""
    p = dict(bob=0, leg=0.0, arm=0.0, lean=0, sink=0, cape=0, raise_=0)
    if anim == "idle":
        p["bob"] = [0, 0, 1, 1][f]; p["cape"] = [0, 0, 1, 1][f]
    elif anim == "run":
        p["leg"] = [1, 0.4, -0.6, -1, -0.4, 0.6][f]; p["bob"] = [0, 1, 0, 0, 1, 0][f]; p["cape"] = 2; p["lean"] = 1
        p["arm"] = -p["leg"] * 0.5
    elif anim == "dash":
        p["leg"] = [1, 1, 0.5, 0][f]; p["lean"] = 2; p["cape"] = 2; p["bob"] = 1
    elif anim == "guard":
        p["arm"] = 0.8; p["bob"] = [0, 1, 1][f]; p["lean"] = -1
    elif anim == "hit":
        p["lean"] = -2; p["bob"] = 1; p["cape"] = 1
    elif anim == "die":
        p["sink"] = min(f, 6); p["bob"] = min(f, 6); p["lean"] = -1 if f < 3 else 0
    elif anim == "potion":
        p["raise_"] = [0, 1, 2, 2, 1, 0][f]; p["bob"] = [0, 0, 1, 1, 0, 0][f]
    elif anim == "interact":
        p["arm"] = [0, 0.6, 1, 0.4][f]; p["lean"] = [0, 1, 1, 0][f]
    elif anim == "charge":
        p["arm"] = -1; p["lean"] = -1; p["bob"] = [1, 1, 2, 1][f]; p["leg"] = 0.5; p["cape"] = [1, 2, 1, 2][f]
    elif anim.startswith("attack"):
        p["arm"] = [-0.8, 1.0, 0.6][f]; p["lean"] = [-1, 2, 1][f]; p["leg"] = [0.3, 0.8, 0.5][f]; p["cape"] = [0, 2, 1][f]
        if anim == "attack_smash": p["raise_"] = [2, 0, 0][f]; p["bob"] = [0, 1, 1][f]
        if anim in ("attack_shoot", "attack_cast"): p["lean"] = [0, 1, 0][f]; p["leg"] = 0.2
    return p


def frame_layer(layer, variant, d, anim, f):
    sp = Sprite(F, F)
    p = pose(anim, f)
    side = d == 2
    diag_dn, diag_up = d == 1, d == 3
    up = d == 4
    fwd_x = 1 if d in (1, 2, 3) else 0          # 앞쪽이 오른쪽인 방향
    lean_x = p["lean"] * fwd_x
    lean_y = p["lean"] if d == 0 else (-p["lean"] if up else 0)
    by = p["bob"] + p["sink"] * 0
    top = FEET - 24 + by + p["sink"]           # 투구 꼭대기 근처
    cx = CX + lean_x
    leg_y0 = FEET - 6
    # ---------------- 다리 (body: 속옷 바지, feet: 정강이 갑·장화)
    if layer in ("body", "feet"):
        legs = []
        if side or diag_dn or diag_up:
            a = int(round(p["leg"] * 2))
            legs = [(CX - 2 + a, -1), (CX + 1 - a, 1)]
        else:
            a = int(round(abs(p["leg"]) * 2))
            legs = [(CX - 4, -a if p["leg"] > 0 else 0), (CX + 1, -a if p["leg"] < 0 else 0)]
        for (lx, lift) in legs:
            if p["sink"] >= 4: lift = 0
            y0 = leg_y0 + p["sink"] // 2
            h = 6 - p["sink"] // 2 + lift
            if layer == "body":
                sp.blob(sp.rect(lx, y0, 3, 3), ["N0", "S0", "S1"], height=0.4)
            else:
                boot = sp.rect(lx, y0 + 2, 3, max(2, h - 2 + (0 if lift >= 0 else 0)))
                sp.blob(boot, "silver", bias=-0.15, height=0.6, levels=4)
                sp.flat(sp.rect(lx, FEET - 1 + (lift if lift < 0 else 0), 3 if not side else 4, 1), "S0")
    # ---------------- 망토 (짧은 남색)
    if layer in ("cape_back", "cape_front"):
        want_front = up or diag_up
        if (layer == "cape_front") == want_front:
            length = {"short": 8, "long": 13}.get(variant, 10)
            sway = p["cape"]
            y0 = top + 9
            if want_front:
                pts = [(cx - 7, y0), (cx + 7, y0), (cx + 8 + (1 if diag_up else 0), y0 + length), (cx - 8, y0 + length + 1)]
            elif side:
                pts = [(cx - 2, y0), (cx + 1, y0), (cx - 3 - sway, y0 + length), (cx - 8 - sway * 2, y0 + length - 1 - sway)]
            elif diag_dn:
                pts = [(cx - 6, y0), (cx + 3, y0), (cx - 1 - sway, y0 + length), (cx - 9 - sway, y0 + length - 1)]
            else:
                pts = [(cx - 8, y0 + 1), (cx + 8, y0 + 1), (cx + 9, y0 + length - 1), (cx - 9, y0 + length - 1)]
            m = sp.poly(pts)
            sp.blob(m, "cape", bias=0.0, height=0.8, levels=4)
            # 해진 끝
            ys, xs = np.nonzero(m)
            if len(ys):
                yb = ys.max()
                for x in range(xs.min(), xs.max() + 1, 3):
                    sp.alpha[yb, x] = False
            if not want_front and d == 0:
                # 정면에서는 어깨 너머로만 보인다
                sp.erase(sp.rect(cx - 6, y0, 13, length + 2))
    # ---------------- 몸 (속옷 몸통 + 팔)
    if layer == "body":
        torso_w = 10 if not side else 8
        sp.blob(sp.rect(cx - torso_w // 2, top + 9, torso_w, 9 - p["sink"] // 3), ["N0", "S0", "S1", "S2"], height=0.5)
    # ---------------- 갑옷 (판금 몸통)
    if layer == "armor":
        w = 10 if not side else 8
        x0 = cx - w // 2
        y0 = top + 9
        body = sp.ellipse(cx, y0 + 4, w / 2, 5) | sp.rect(x0, y0 + 3, w, 6)
        sp.blob(body, "silver", bias=-0.16, height=1.0)
        # 허리띠
        sp.flat(sp.rect(x0, y0 + 8, w, 1), "E2")
        if not (up or diag_up):
            sp.pixel(cx + (0 if not side else 1), y0 + 8, "L2")
        # 어깨받이
        if not side:
            sp.blob(sp.ellipse(x0, y0 + 1.5, 2.6, 2), "silver", bias=-0.08, height=0.8)
            sp.blob(sp.ellipse(x0 + w, y0 + 1.5, 2.6, 2), "silver", bias=-0.2, height=0.8)
        else:
            sp.blob(sp.ellipse(cx - 1, y0 + 1.5, 3, 2), "silver", bias=0.0, height=0.8)
        if variant == "plate":
            sp.flat(sp.rect(cx - 1, y0 + 3, 2, 4), "S3")
    # ---------------- 팔·손 (hands: 건틀릿)
    if layer == "hands":
        y0 = top + 11 - p["raise_"] * 2
        arm = p["arm"]
        if side or diag_dn or diag_up:
            # 앞쪽 팔: arm 값에 따라 앞뒤로
            hx = cx + 1 + int(round(arm * 4)) + (1 if diag_dn else 0)
            hy = y0 + 4 - int(round(max(arm, 0) * 2))
            sp.blob(sp.rect(cx - 1, y0, 3, 4), "silver", bias=-0.05, height=0.5)
            sp.blob(sp.rect(hx - 1, hy, 3, 3), "silver", bias=0.05, height=0.6)
            if diag_dn or diag_up:
                sp.blob(sp.rect(cx - 6, y0 + 1, 2, 5), "silver", bias=-0.2, height=0.5)
        else:
            ax = int(round(arm * 1.5))
            sp.blob(sp.rect(cx - 7, y0, 2, 6), "silver", bias=-0.15, height=0.5)
            sp.blob(sp.rect(cx + 5 + max(0, ax), y0 - max(0, ax), 2, 6), "silver", bias=-0.1, height=0.5)
            if p["raise_"]:
                sp.blob(sp.rect(cx - 1, y0 + 1, 3, 3), "silver", bias=0.1, height=0.5)
    # ---------------- 결정 무늬 (크로노포스 0~4단계)
    if layer == "crystal":
        st = int(variant)
        y0 = top + 9
        if st >= 1:   # 손등에 가는 빛줄
            if side: sp.pixel(cx + 1 + int(round(p["arm"] * 4)), y0 + 6, "C1")
            else: sp.pixel(cx - 6, y0 + 7, "C1"); sp.pixel(cx + 6, y0 + 7, "C1")
        if st >= 2:   # 팔과 목
            sp.pixel(cx, y0, "C0"); sp.pixel(cx - 1, y0 + 1, "C0")
            if not side: sp.pixel(cx - 6, y0 + 3, "C0"); sp.pixel(cx + 6, y0 + 4, "C0")
        if st >= 3:   # 몸통으로 번짐
            for (dx, dy) in [(-2, 3), (-1, 4), (2, 5), (3, 6)]:
                sp.pixel(cx + dx, y0 + dy, "C0")
        if st >= 4:
            for (dx, dy) in [(-3, 2), (1, 2), (-2, 7), (2, 7), (0, 5)]:
                sp.pixel(cx + dx, y0 + dy, "C1")
    # ---------------- 투구 (눈구멍만 뚫린 둥근 투구)
    if layer == "helmet":
        hy = top + 4
        head = sp.ellipse(cx, hy, 6, 5.6)
        sp.blob(head, "silver", bias=-0.12, height=1.3)
        if variant == "hood":
            hood = sp.ellipse(cx, hy - 0.5, 7, 6.2) & ~sp.rect(cx - 4, hy - 1, 9, 4) if d <= 2 else sp.ellipse(cx, hy - 0.5, 7, 6.2)
            sp.blob(hood, ["E1", "E2", "E3", "E4"], bias=0.0, height=1.0)
        elif variant == "helm":
            sp.blob(sp.rect(cx - 1, hy - 7, 2, 4), "roof", bias=0.1, height=0.5)
        if d == 0:
            sp.flat(sp.rect(cx - 4, hy - 1, 9, 2), "O1"); sp.pixel(cx - 2, hy, "C1"); sp.pixel(cx + 2, hy, "C0")
        elif d == 1:
            sp.flat(sp.rect(cx - 1, hy - 1, 7, 2), "O1"); sp.pixel(cx + 1, hy, "C1")
        elif d == 2:
            sp.flat(sp.rect(cx + 1, hy - 1, 6, 2), "O1"); sp.pixel(cx + 3, hy, "C1")
        elif d == 3:
            sp.pixel(cx + 5, hy, "O1")
        # 투구 아래 목 가리개
        sp.blob(sp.rect(cx - 4, hy + 5, 9, 2), "silver", bias=-0.2, height=0.4)
    sp.outline() if layer not in ("crystal",) else None
    return sp


LAYERS = {
    "cape_back": ["default", "short", "long"], "body": ["default"], "feet": ["default"], "armor": ["default", "plate"],
    "hands": ["default"], "crystal": ["0", "1", "2", "3", "4"], "helmet": ["knight", "hood", "helm"],
    "cape_front": ["default", "short", "long"],
}


def build_knight():
    n = 0
    for layer, variants in LAYERS.items():
        for v in variants:
            for anim, nf in ANIMS.items():
                rows = [[frame_layer(layer, v, d, anim, f) for f in range(nf)] for d in range(5)]
                img, nimg = sheet(rows, F, F)
                save(img, f"player/{layer}/{v}/{anim}", nimg)
                n += 1
    return n


# ======================= 무기 =======================
GRADE_ACCENT = {"common": ("bark", "silver"), "rare": ("cloth_blue", "silver"), "epic": ("cloth_pink", "silver"),
                "legendary": ("fire", "gold"), "mythic": ("roof", "gold")}


def weapon(cls, grade, seed, special=""):
    rng, r = seeded("weapon", cls, grade, seed)
    sp = Sprite(40, 16)
    acc, metal = GRADE_ACCENT[grade]
    blade = "crystal" if "crystal" in special or special in ("ice", "glass") else metal if grade in ("legendary", "mythic") and special == "gold" else "silver"
    L = int(rng.integers(0, 3))
    if cls == "sword":
        sp.blob(sp.rect(1, 7, 5, 2), "bark", height=0.3)
        sp.blob(sp.rect(6, 4, 2, 8), acc if grade != "common" else "gold", bias=0.1, height=0.4)
        sp.blob(sp.poly([(8, 6), (21 + L, 6), (24 + L, 8), (21 + L, 10), (8, 10)]), blade, bias=0.05, height=0.8)
        sp.flat(sp.rect(9, 8, 12 + L, 1), "S1" if blade == "silver" else "W2")
    elif cls == "greatsword":
        sp.blob(sp.rect(0, 7, 6, 2), "bark", height=0.3)
        sp.blob(sp.rect(6, 3, 3, 10), acc if grade != "common" else "stone", bias=0.1, height=0.4)
        sp.blob(sp.poly([(9, 5), (30 + L, 5), (34 + L, 8), (30 + L, 11), (9, 11)]), blade, bias=0.0, height=1.0)
        sp.flat(sp.rect(10, 8, 20 + L, 1), "S1" if blade == "silver" else "W2")
    elif cls == "dagger":
        sp.blob(sp.rect(2, 7, 4, 2), "bark", height=0.3)
        sp.blob(sp.rect(6, 5, 1, 6), acc if grade != "common" else "stone", bias=0.1, height=0.4)
        sp.blob(sp.poly([(7, 6), (13 + L, 6), (15 + L, 8), (13 + L, 10), (7, 10)]), blade, bias=0.05, height=0.6)
    elif cls == "spear":
        sp.blob(sp.rect(0, 7, 30, 2), "wood", bias=0.0, height=0.3)
        sp.blob(sp.rect(27, 6, 2, 4), acc if grade != "common" else "gold", bias=0.1, height=0.4)
        sp.blob(sp.poly([(29, 5), (35, 6), (39, 8), (35, 10), (29, 11)]), blade, bias=0.05, height=0.7)
    elif cls == "bow":
        pts = [(6 + 4 * math.sin(math.pi * i / 12), 1 + i * 14 / 12) for i in range(13)]
        sp.blob(sp.line_mask(pts, 2), "wood" if grade == "common" else acc, bias=0.1, height=0.4)
        for y in range(1, 15):
            sp.pixel(6, y, "S4")
        sp.blob(sp.rect(9, 7, 2, 2), "gold", bias=0.1, height=0.3)
    elif cls == "staff":
        sp.blob(sp.rect(0, 7, 25, 2), "wood", bias=0.0, height=0.3)
        sp.blob(sp.ellipse(24, 8, 2, 3), "bark", bias=0.0, height=0.4)
        orb = {"common": "crystal", "rare": "water", "epic": "cloth_pink", "legendary": "fire", "mythic": "crystal"}[grade]
        sp.blob(sp.ellipse(29, 8, 3.5, 3.5), orb, bias=0.15, height=1.0)
    sp.outline()
    return sp


def build_weapons():
    import json, os
    data = json.load(open(os.path.join(os.path.dirname(__file__), "..", "..", "data", "weapons.json"), encoding="utf-8"))
    n = 0
    for i, w in enumerate(data["weapons"]):
        special = "crystal" if any(k in w["design"] for k in ("결정", "수정", "유리", "얼음")) else ("gold" if "금" in w["design"] else "")
        save(weapon(w["class"], w["grade"], i, special), f"weapons/{w['id']}")
        n += 1
    return n


# ======================= 몬스터 =======================
MON_ANIMS = ["idle", "move", "windup", "attack", "hit"]


def slime_frame(anim, f):
    sp = Sprite(32, 32)
    squash = {"idle": [0, 1, 0, -1][f % 4], "move": [2, -2, -3, 1][f % 4], "windup": [3, 4][f % 2], "attack": [-3, -2, 0][f % 3], "hit": [2][0]}[anim]
    lift = {"move": [0, 3, 5, 1][f % 4], "attack": [4, 2, 0][f % 3]}.get(anim, 0)
    w = 8 + squash * 0.6
    h = 6 - squash * 0.5
    cy = 29 - h - lift
    body = sp.ellipse(16, cy, w, h) | sp.rect(16 - w, cy, 2 * w, h)
    body &= sp.rect(0, 0, 32, 30 - lift)
    sp.blob(body, "slime", bias=-0.18, height=1.1)
    # 안에 떠 있는 꽃잎
    sp.pixel(14, int(cy + 2), "P1"); sp.pixel(15, int(cy + 2), "P0"); sp.pixel(19, int(cy), "S5")
    # 눈
    ey = int(cy - 1)
    eye = "O0" if anim != "hit" else "S5"
    sp.pixel(13, ey, eye); sp.pixel(18, ey, eye)
    if anim == "windup":
        sp.pixel(13, ey - 1, "O0"); sp.pixel(18, ey - 1, "O0")
    sp.outline("O1")
    return sp


def rabbit_frame(anim, f):
    sp = Sprite(32, 32)
    curl = anim == "windup"
    lift = {"move": [0, 3, 4, 1][f % 4], "attack": [2, 3, 1][f % 3]}.get(anim, 0)
    stretch = {"attack": [3, 5, 2][f % 3], "move": [0, 2, 3, 1][f % 4]}.get(anim, 0)
    base = 29 - lift
    if curl:
        body = sp.ellipse(16, base - 6, 7, 6)
    else:
        body = sp.ellipse(15 - stretch * 0.3, base - 5, 7 + stretch * 0.5, 4.5) | sp.ellipse(21 + stretch * 0.6, base - 9, 4, 3.5)
    sp.blob(body, "rabbit", bias=0.05, height=1.0)
    if not curl:
        # 귀와 다리
        ex = int(21 + stretch * 0.6)
        sp.blob(sp.poly([(ex - 1, base - 11), (ex + 1, base - 11), (ex - 2 - (f % 2), base - 19), (ex - 3, base - 18)]), "rabbit", bias=0.1, height=0.4)
        sp.blob(sp.rect(10, base - 2, 3, 2 + (1 if lift == 0 else 0)), "rabbit", bias=-0.1, height=0.3)
        sp.blob(sp.rect(18 + stretch // 2, base - 2, 3, 2), "rabbit", bias=-0.2, height=0.3)
        sp.pixel(ex + 1, base - 10, "L2")   # 호박색 눈
        sp.pixel(ex + 3, base - 9, "P1")
    else:
        sp.pixel(20, base - 7, "L2")
    # 등의 가시 덩굴
    rng, r = seeded("thorn", anim, f)
    for i in range(5):
        x = int(10 + i * 2.2 - (stretch * 0.3 if not curl else 0))
        y = int(base - (9 if not curl else 11) - (1 if i % 2 else 0))
        sp.pixel(x, y, "G2"); sp.pixel(x, y - 1, "G3")
        if i % 2 == 0: sp.pixel(x + 1, y - 2, "G4")
    sp.outline("O1")
    return sp


def build_monsters():
    n = 0
    frames = {"idle": 4, "move": 4, "windup": 2, "attack": 3, "hit": 1}
    for name, fn in (("dew_slime", slime_frame), ("thorn_rabbit", rabbit_frame)):
        rows = [[fn(a, f) for f in range(frames[a])] for a in MON_ANIMS]
        img, nimg = sheet(rows, 32, 32)
        save(img, f"enemies/{name}", nimg)
        n += 1
    return n


if __name__ == "__main__":
    print("knight sheets:", build_knight())
    print("weapons:", build_weapons())
    print("monsters:", build_monsters())

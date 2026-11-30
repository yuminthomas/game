"""플레이어 '간단한 기사' 레이어 시트 (docs/ASSETS.md 1장, 원칙 0: 직사각형으로만).

assets/sprites/player/<레이어>/<변형>/<동작>.png — 48×48 프레임, 가로 = 프레임, 세로 = 방향 5줄
(0 아래, 1 오른쪽 아래, 2 오른쪽, 3 오른쪽 위, 4 위). 원점 (24, 42) = 발밑 가운데. 몸은 약 14px.
망토·갑옷·장화·장갑·투구는 회색조(게임이 장비·망토 색을 곱한다), 속옷은 남색, 결정은 청백.
"""
import numpy as np

from lib import Canvas, col, save

FW = 48
CX, FEET = 24, 42
ANIMS = {"idle": 4, "run": 6, "dash": 4, "guard": 3, "hit": 2, "die": 8, "potion": 6, "interact": 4, "charge": 4,
         "attack_slash": 3, "attack_smash": 3, "attack_thrust": 3, "attack_shoot": 3, "attack_cast": 3}
LAYERS = {"cape_back": ["default", "short", "long"], "body": ["default"], "feet": ["default"], "armor": ["default", "plate"],
          "hands": ["default"], "crystal": ["0", "1", "2", "3", "4"], "helmet": ["knight", "hood", "helm"],
          "cape_front": ["default", "short", "long"]}
CAPE_LEN = {"short": 5, "default": 8, "long": 11}


def pose(anim, f, d):
    """프레임 자세: bob(몸 아래로), legs(왼·오 다리 [x, 길이]), hands([앞손 x,y], [뒷손 x,y]), cape(옆 흔들림 px, 뒤로 끌림 px), lie(누움 정도)"""
    side = d == 2 or d in (1, 3)
    p = dict(bob=0, legs=((-2, 4), (1, 4)), hand_f=(4, 3), hand_b=(-5, 3), cape=(0, 0), lie=0, low=0)
    if anim == "idle":
        p["bob"] = [0, 0, 1, 1][f]; p["cape"] = ([0, 1, 1, 0][f], 0)
    elif anim == "run":
        st = [(-3, 4), (-1, 3), (1, 4), (2, 4), (0, 3), (-2, 4)][f]
        p["legs"] = ((st[0], st[1]), (-st[0] if side else 1, 4 if st[1] == 3 else 3))
        p["bob"] = [0, 1, 0, 0, 1, 0][f]; p["cape"] = (0, [2, 3, 2, 3, 2, 3][f])
        p["hand_f"] = (3 + (1 if f < 3 else -1), 3); p["hand_b"] = (-4 - (1 if f < 3 else -1), 3)
    elif anim == "dash":
        p["low"] = 1; p["cape"] = (0, [4, 5, 5, 4][f]); p["legs"] = ((-3, 3), (2, 3))
    elif anim == "guard":
        p["hand_f"] = (4, -1); p["hand_b"] = (2, 0); p["bob"] = [0, 1, 1][f]
    elif anim == "hit":
        p["bob"] = 1; p["cape"] = (-1, 1); p["hand_f"] = (3, 4)
    elif anim == "die":
        p["bob"] = min(f, 4); p["lie"] = max(0, f - 3)
    elif anim == "potion":
        p["hand_f"] = [(4, 3), (3, 1), (2, -2), (2, -3), (3, 0), (4, 3)][f]
    elif anim == "interact":
        p["hand_f"] = [(4, 3), (6, 2), (7, 2), (5, 3)][f]
    elif anim == "charge":
        p["low"] = 1; p["hand_f"] = (-2, 2); p["cape"] = ([0, 1, 0, 1][f], 1)
    elif anim.startswith("attack"):
        kind = anim.split("_")[1]
        hf = {"slash": [(-3, 0), (6, 2), (5, 4)], "smash": [(-1, -4), (5, 1), (6, 5)], "thrust": [(-1, 3), (8, 3), (6, 3)],
              "shoot": [(5, 2), (6, 2), (5, 2)], "cast": [(2, -2), (5, 0), (4, 2)]}[kind][f]
        p["hand_f"] = hf; p["cape"] = (0, [0, 2, 1][f]); p["legs"] = ((-3, 4), (2, 4)) if f else p["legs"]
    return p


def R(cv, x, y, w, h, c, hgt=1.0, flip=False):
    x, y, w, h = int(x), int(y), int(w), int(h)
    x0, y0, x1, y1 = max(0, x), max(0, y), min(cv.w, x + w), min(cv.h, y + h)
    if x1 > x0 and y1 > y0:
        cv.rgb[y0:y1, x0:x1] = col(c); cv.alpha[y0:y1, x0:x1] = True; cv.height[y0:y1, x0:x1] = hgt


def frame(layer, variant, anim, f, d):
    cv = Canvas(FW, FW)
    p = pose(anim, f, d)
    front = d in (0, 1)            # 얼굴이 보임
    back = d in (3, 4)
    side = d == 2
    tw = 8 if d in (0, 4) else (7 if d in (1, 3) else 6)       # 몸통 폭
    b = p["bob"] + p["low"]
    if p["lie"] >= 2:
        return lying(cv, layer, variant, p["lie"])
    feet_y = FEET
    leg_top = feet_y - 4 + p["low"]
    torso_top = leg_top - 6 + b - p["low"]
    head_top = torso_top - 6
    x0 = CX - tw // 2
    if layer == "body":
        for (lx, ll) in p["legs"]:
            R(cv, CX + lx - (0 if side else 0), feet_y - ll, 2, ll, "D2", 0.8)
        R(cv, x0, torso_top, tw, 6, "D2", 1.0)
        R(cv, x0, torso_top, 1, 6, "D3", 1.0)
    elif layer == "feet":
        for (lx, ll) in p["legs"]:
            R(cv, CX + lx, feet_y - 2, 2 + (1 if side else 0), 2, "S2", 0.7)
            R(cv, CX + lx, feet_y - 2, 2, 1, "S3", 0.7)
    elif layer == "armor":
        R(cv, x0, torso_top, tw, 5, "S3", 1.6)
        R(cv, x0, torso_top, tw, 1, "S5", 1.7)                    # 어깨 위 밝은 면
        R(cv, x0 + tw - 2, torso_top + 1, 2, 4, "S2", 1.5)       # 오른쪽 그늘 (세로 색면)
        if variant == "plate":
            R(cv, x0 - 1, torso_top, 2, 2, "S4", 1.8); R(cv, x0 + tw - 1, torso_top, 2, 2, "S3", 1.8)
            R(cv, x0 + 1, torso_top + 4, tw - 2, 1, "S2", 1.6)
        if front or side:
            R(cv, x0 + 1, torso_top + 1, 1, 1, "S6", 1.8)         # 갑옷 밝은 면 1px
    elif layer == "hands":
        for (hx, hy) in (p["hand_f"], p["hand_b"]):
            if back and (hx, hy) == p["hand_b"]: continue
            R(cv, CX + hx - 1, torso_top + hy, 2, 2, "S3", 1.8)
            R(cv, CX + hx - 1, torso_top + hy, 1, 1, "S5", 1.9)
    elif layer == "crystal":
        st = int(variant)
        if st and not back:
            cxp = CX - (1 if d == 0 else 0)
            R(cv, cxp, torso_top + 2, 1, 1, "B4", 2.0)
            if st >= 2: R(cv, cxp, torso_top + 1, 1, 3, "B4", 2.0)
            if st >= 3: R(cv, cxp - 1, torso_top + 2, 3, 1, "B3", 2.0); R(cv, cxp, torso_top + 2, 1, 1, "B5", 2.1)
            if st >= 4: R(cv, cxp, torso_top, 1, 5, "B5", 2.1)
    elif layer == "helmet":
        hw = 8 if d in (0, 4) else 7
        hx = CX - hw // 2 + (1 if side else 0)
        R(cv, hx, head_top, hw, 6, "S3", 2.2)
        R(cv, hx, head_top, hw, 1, "S5", 2.3)
        R(cv, hx, head_top, 1, 6, "S4", 2.3)                     # 왼쪽 밝은 세로 면
        R(cv, hx + hw - 1, head_top + 1, 1, 5, "S2", 2.1)
        if not back:                                              # 눈 틈 (수평 한 줄)
            ex = hx + (2 if d == 0 else (3 if d == 1 else 4))
            R(cv, ex, head_top + 3, 4 if d == 0 else 3, 1, "D0", 2.0)
        if variant == "hood":
            R(cv, hx - 1, head_top - 1, hw + 2, 2, "S2", 2.4); R(cv, hx - 1, head_top, 1, 7, "S2", 2.2)
            R(cv, hx + hw, head_top, 1, 7 if back else 4, "S1", 2.2)
        elif variant == "helm":
            R(cv, CX - 1, head_top - 3, 2, 3, "S4", 2.5); R(cv, CX - 1, head_top - 3, 1, 1, "S6", 2.6)
    elif layer in ("cape_back", "cape_front"):
        if (layer == "cape_back") == back and not (layer == "cape_front" and not back):
            pass
        show = (layer == "cape_back" and not back) or (layer == "cape_front" and back)
        if show:
            L = CAPE_LEN[variant]
            sway, trail = p["cape"]
            top = torso_top
            if back:      # 등 전체를 덮는 망토, 아래 끝이 직각으로 해짐
                cw = tw + 2
                R(cv, CX - cw // 2 + sway, top, cw, L + 2, "S3", 1.2)
                R(cv, CX - cw // 2 + sway, top, cw, 1, "S4", 1.3)
                R(cv, CX + cw // 2 - 2 + sway, top + 1, 2, L + 1, "S2", 1.1)
                R(cv, CX - cw // 2 + 2 + sway, top + L + 2, 2, 1, "S3", 1.2)          # 해진 끝 (직각)
                cv.alpha[min(FW - 1, top + L):min(FW, top + L + 2), CX + sway:CX + sway + 2] = False
            else:         # 앞·옆에서는 몸 뒤로 보이는 망토 자락 (움직일 때 뒤로 끌림)
                dirx = -1                       # 오른쪽을 보면 망토는 왼쪽(뒤)으로
                if d == 0:
                    R(cv, CX - tw // 2 - 1, top + 1, 1, L - 1, "S2", 0.9)
                    R(cv, CX + tw // 2, top + 1, 1, L - 1, "S2", 0.9)
                    R(cv, CX - tw // 2, top + L - 1, tw, 2, "S2", 0.9)
                else:
                    bx = CX - tw // 2 - 1 - trail
                    seg = max(2, L - trail // 2)
                    R(cv, bx, top, 3 + trail, 3, "S3", 0.9)            # 어깨에서 뒤로
                    R(cv, bx, top + 3, 3, seg, "S3", 0.9)              # 아래로 늘어짐
                    R(cv, bx, top + 3, 1, seg, "S4", 1.0)
                    R(cv, bx + 2, top + 3 + seg - 2, 1, 2, "S2", 0.9)
                    if top + 2 + seg < FW: cv.alpha[top + 2 + seg, bx + 1] = False   # 해진 끝
    return cv


def lying(cv, layer, variant, lv):
    """쓰러진 모습 (옆으로 누움, 수평 직사각형)."""
    y = FEET - 3
    if layer == "body": R(cv, CX - 8, y, 14, 3, "D2", 0.8)
    elif layer == "armor": R(cv, CX - 4, y - 1, 7, 3, "S3", 1.2); R(cv, CX - 4, y - 1, 7, 1, "S5", 1.3)
    elif layer == "helmet": R(cv, CX + 4, y - 2, 5, 5, "S3", 1.4); R(cv, CX + 4, y - 2, 5, 1, "S5", 1.5)
    elif layer == "feet": R(cv, CX - 9, y, 3, 3, "S2", 0.7)
    elif layer == "cape_back": R(cv, CX - 7, y + 2, 12, 2, "S3", 0.6); R(cv, CX - 9, y + 3, 3, 1, "S2", 0.6)
    return cv


def build():
    n = 0
    for layer, variants in LAYERS.items():
        for v in variants:
            for anim, nf in ANIMS.items():
                rows = [[frame(layer, v, anim, f, d) for f in range(nf)] for d in range(5)]
                img = np.zeros((FW * 5, FW * nf, 4), np.uint8)
                from lib import sheet
                im, nim = sheet(rows, FW, FW)
                save(im, f"player/{layer}/{v}/{anim}", nim)
                n += 1
    return n


if __name__ == "__main__":
    print("player sheets:", build())

"""마을·구역 오브젝트: 울타리, 메리디안 집, 우물, 그네, 식탁, 빨래줄, 동상, 쉼터 등불, 제작대, 창고, 풍차,
스킬서 상자, 땅에 꽂힌 낡은 검, 부서진 크로놀리스."""
import math

import numpy as np

from lib import Sprite, jag, save, seeded
from palette import COLORS


def plank_rect(sp, x, y, w, h, rmp="wood", bias=0.0, vertical=False):
    m = sp.rect(x, y, w, h)
    sp.blob(m, rmp, bias=bias, height=0.6, flat_top=True)
    return m


def fence(kind):
    if kind == "h":
        sp = Sprite(16, 16)
        plank_rect(sp, 0, 6, 16, 2, bias=0.15)
        plank_rect(sp, 0, 10, 16, 2, bias=0.0)
        plank_rect(sp, 6, 3, 3, 12, bias=0.05)
    else:
        sp = Sprite(8, 16)
        plank_rect(sp, 2, 3, 3, 12, bias=0.05)
    sp.outline()
    return sp


def house(variant):
    rng, r = seeded("house", variant)
    w, h = (72, 76) if variant == 0 else (60, 70)
    sp = Sprite(w, h)
    wall_top = int(h * 0.48)
    # 벽 (회색 돌 + 흰 회반죽)
    walls = sp.rect(4, wall_top, w - 8, h - wall_top - 2)
    sp.blob(walls, "wall", bias=-0.2, height=0.5, flat_top=True)
    for y in range(wall_top + 2, h - 3, 5):
        off = 0 if (y // 5) % 2 else 4
        for x in range(5 + off, w - 5, 9):
            sp.pixel(x, y, "S1")
    # 기단
    sp.blob(sp.rect(2, h - 5, w - 4, 4), "stone", bias=-0.1, height=0.4, flat_top=True)
    # 지붕 (테라코타, 처마가 벽 위로 나옴)
    roof = sp.poly([(0, wall_top + 3), (w, wall_top + 3), (w - 10, 6), (10, 6)])
    sp.blob(roof, "roof", bias=-0.12, height=0.7, flat_top=True)
    for y in range(9, wall_top + 2, 4):
        for x in range(2, w - 2):
            if sp.alpha[y, x] and roof[y, x] and (x + y // 4 * 3) % 6 == 0:
                sp.pixel(x, y, "R1")
        for x in range(2, w - 2):
            if roof[y, x]: sp.pixel(x, y + 1, "R1") if (x % 2 == 0 and roof[min(y + 1, h - 1), x]) else None
    # 굴뚝
    if variant == 0:
        sp.blob(sp.rect(w - 22, 0, 7, 14), "stone", bias=0.0, height=0.5, flat_top=True)
    # 문 (어둡게 열린 채) 과 창 (불 꺼진 창)
    dx = w // 2 - 6 if variant == 0 else 10
    sp.blob(sp.rect(dx, h - 22, 12, 18), "bark", bias=-0.1, height=0.4, flat_top=True)
    sp.flat(sp.rect(dx + 2, h - 20, 8, 15), "E0")
    for wx in ([12, w - 22] if variant == 0 else [w - 22]):
        sp.flat(sp.rect(wx, wall_top + 8, 10, 9), "E2")
        sp.flat(sp.rect(wx + 1, wall_top + 9, 8, 7), "W0")
        sp.flat(sp.rect(wx + 4, wall_top + 9, 1, 7), "E2")
        sp.pixel(wx + 2, wall_top + 10, "N1")
    sp.outline()
    return sp


def well():
    sp = Sprite(32, 36)
    # 지붕 기둥
    plank_rect(sp, 4, 4, 2, 24, bias=0.0)
    plank_rect(sp, 26, 4, 2, 24, bias=-0.1)
    roof = sp.poly([(1, 8), (31, 8), (26, 1), (6, 1)])
    sp.blob(roof, "roof", bias=0.1, height=0.6, flat_top=True)
    ring = sp.ellipse(16, 27, 13, 7)
    sp.blob(ring, "stone", bias=-0.05, height=1.2)
    inner = sp.ellipse(16, 25.5, 9, 4)
    sp.flat(inner, "W0")
    sp.flat(sp.ellipse(16, 26.5, 7, 2.5), "W1")
    sp.pixel(13, 26, "W3"); sp.pixel(14, 26, "W2")
    # 도르래 줄 (두레박은 없다 — 우물 속으로 떨어졌다)
    for y in range(9, 24):
        sp.pixel(16, y, "E4")
    sp.outline()
    return sp


def swing_frame():
    sp = Sprite(40, 40)
    sp.blob(sp.poly([(3, 38), (6, 38), (12, 4), (10, 4)]), "wood", height=0.5)
    sp.blob(sp.poly([(34, 38), (37, 38), (30, 4), (28, 4)]), "wood", bias=-0.1, height=0.5)
    plank_rect(sp, 8, 2, 25, 3, bias=0.15)
    sp.outline()
    return sp


def swing_seat():
    """줄과 의자. 위쪽 가운데(6, 0)를 축으로 흔들린다."""
    sp = Sprite(13, 30)
    for y in range(0, 26):
        sp.pixel(2, y, "E4"); sp.pixel(10, y, "E4")
    plank_rect(sp, 0, 25, 13, 3, bias=0.1)
    sp.outline()
    return sp


def dining_table():
    sp = Sprite(40, 30)
    plank_rect(sp, 4, 14, 2, 14, bias=-0.1)
    plank_rect(sp, 34, 14, 2, 14, bias=-0.2)
    top = sp.rect(1, 8, 38, 9)
    sp.blob(top, "wood", bias=0.15, height=0.4, flat_top=True)
    # 차려진 접시와 빵, 컵
    for px in (7, 19, 31):
        sp.blob(sp.ellipse(px, 11, 4, 2), "cloth_white", bias=0.2, height=0.4)
    sp.blob(sp.ellipse(19, 10, 3, 2), "gold", bias=0.0, height=0.8)
    sp.blob(sp.rect(10, 7, 2, 3), "silver", bias=0.1, height=0.3)
    sp.blob(sp.rect(28, 7, 2, 3), "silver", bias=0.1, height=0.3)
    sp.flat(sp.rect(6, 10, 2, 1), "R2"); sp.flat(sp.rect(31, 10, 2, 1), "G4")
    # 의자
    plank_rect(sp, 0, 18, 6, 2, bias=0.0)
    plank_rect(sp, 34, 18, 6, 2, bias=-0.1)
    sp.outline()
    return sp


def laundry_posts():
    sp = Sprite(64, 34)
    plank_rect(sp, 2, 4, 3, 29, bias=0.05)
    plank_rect(sp, 59, 4, 3, 29, bias=-0.1)
    for x in range(4, 60):
        sag = int(round(3 * math.sin(math.pi * (x - 4) / 56)))
        sp.pixel(x, 6 + sag, "S3")
    sp.outline()
    return sp


def cloth(variant):
    rmp = ["cloth_white", "cloth_pink", "cloth_blue"][variant]
    sp = Sprite(12, 14)
    m = sp.poly([(1, 0), (10, 0), (11, 11 + variant % 2), (0, 12)])
    sp.blob(m, rmp, bias=0.1, height=0.5)
    for x in (2, 9):
        sp.pixel(x, 0, "E2")
    sp.outline()
    return sp


def statue():
    """젊은 아우렐리안 동상: 단 위에 선 로브 입은 인물, 한 손을 하늘로."""
    sp = Sprite(32, 64)
    sp.blob(sp.rect(4, 50, 24, 12), "stone", bias=-0.05, height=0.6, flat_top=True)
    sp.blob(sp.rect(2, 58, 28, 5), "stone", bias=-0.15, height=0.5, flat_top=True)
    robe = sp.poly([(10, 50), (22, 50), (19, 24), (13, 24)])
    sp.blob(robe, "silver", bias=0.05, height=1.0)
    sp.blob(sp.ellipse(16, 20, 3.5, 4), "silver", bias=0.1, height=1.0)
    arm = sp.poly([(19, 27), (21, 27), (25, 10), (23, 10)])
    sp.blob(arm, "silver", bias=0.15, height=0.8)
    sp.blob(sp.ellipse(24, 8, 2, 2), "silver", bias=0.2, height=0.8)
    for y in (32, 38, 44):
        for x in range(12, 21):
            if robe[y, x]: sp.pixel(x, y, "S1") if (x + y) % 3 == 0 else None
    # 이끼
    rng, r = seeded("statue")
    moss = jag(sp.rect(4, 49, 10, 3), rng, 0.5)
    sp.blob(moss & sp.alpha, "moss", bias=0.1, height=0.4)
    sp.outline()
    return sp


def lantern(lit):
    sp = Sprite(16, 40)
    plank_rect(sp, 7, 12, 3, 27, bias=0.0)
    sp.blob(sp.rect(4, 36, 9, 3), "stone", bias=-0.1, height=0.4, flat_top=True)
    sp.blob(sp.poly([(3, 6), (13, 6), (11, 2), (5, 2)]), "bark", bias=0.0, height=0.4)
    sp.flat(sp.rect(4, 6, 9, 8), "E1")
    glass = sp.rect(5, 7, 7, 6)
    if lit:
        sp.flat(glass, "L1"); sp.flat(sp.rect(7, 8, 3, 4), "L2"); sp.pixel(8, 9, "S5")
    else:
        sp.flat(glass, "N0"); sp.pixel(6, 8, "S2")
    sp.blob(sp.rect(4, 14, 9, 2), "bark", bias=0.0, height=0.3)
    sp.outline()
    return sp


def workbench():
    sp = Sprite(40, 30)
    plank_rect(sp, 3, 14, 3, 15, bias=-0.1)
    plank_rect(sp, 34, 14, 3, 15, bias=-0.2)
    sp.blob(sp.rect(1, 9, 38, 7), "wood", bias=0.1, height=0.5, flat_top=True)
    # 연장: 망치, 톱, 결정 조각
    sp.blob(sp.rect(6, 6, 8, 3), "silver", bias=0.1, height=0.5)
    sp.flat(sp.rect(9, 4, 2, 6), "E2")
    sp.blob(sp.poly([(20, 9), (30, 9), (29, 6), (21, 7)]), "silver", bias=0.0, height=0.4)
    sp.blob(sp.poly([(33, 9), (36, 9), (35, 3)]), "crystal", bias=0.1, height=0.8)
    sp.flat(sp.rect(2, 20, 36, 2), "E2")
    sp.outline()
    return sp


def chest(open_, gold=False):
    sp = Sprite(20, 18)
    rmp = "gold" if gold else "wood"
    body = sp.rect(2, 7, 16, 10)
    sp.blob(body, "wood", bias=0.0, height=0.5, flat_top=True)
    if open_:
        sp.blob(sp.rect(2, 1, 16, 6), "wood", bias=-0.15, height=0.4, flat_top=True)
        sp.flat(sp.rect(3, 7, 14, 3), "E0")
        sp.pixel(9, 8, "C1"); sp.pixel(10, 8, "C0")
    else:
        sp.blob(sp.rect(2, 3, 16, 6), "wood", bias=0.15, height=0.5, flat_top=True)
    sp.blob(sp.rect(9, 6, 2, 4), rmp if gold else "silver", bias=0.2, height=0.4)
    for x in (2, 17):
        sp.blob(sp.rect(x, 7, 1, 10), "silver" if not gold else "gold", bias=0.0, height=0.3)
    sp.outline()
    return sp


def storage():
    sp = Sprite(24, 22)
    sp.blob(sp.rect(1, 6, 22, 15), "wood", bias=0.0, height=0.5, flat_top=True)
    sp.blob(sp.rect(1, 2, 22, 5), "wood", bias=0.2, height=0.5, flat_top=True)
    for y in (9, 14):
        sp.flat(sp.rect(2, y, 20, 1), "E2")
    sp.blob(sp.rect(10, 5, 4, 4), "silver", bias=0.1, height=0.4)
    sp.outline()
    return sp


def windmill_body():
    sp = Sprite(40, 72)
    body = sp.poly([(6, 70), (34, 70), (28, 18), (12, 18)])
    sp.blob(body, "wall", bias=0.0, height=0.8)
    sp.blob(sp.poly([(8, 20), (32, 20), (20, 4)]), "roof", bias=0.1, height=0.6)
    sp.flat(sp.rect(16, 54, 8, 14), "E1")
    sp.flat(sp.rect(17, 34, 5, 6), "W0")
    sp.outline()
    return sp


def windmill_blades():
    sp = Sprite(64, 64)
    for k in range(4):
        a = k * math.pi / 2 + 0.3
        ca, sa = math.cos(a), math.sin(a)
        pts = [(32 + ca * 3 - sa * 1, 32 + sa * 3 + ca * 1), (32 + ca * 30 - sa * 1, 32 + sa * 30 + ca * 1),
               (32 + ca * 30 - sa * 7, 32 + sa * 30 + ca * 7), (32 + ca * 8 - sa * 6, 32 + sa * 8 + ca * 6)]
        sp.blob(sp.poly(pts), "cloth_white", bias=-0.05, height=0.4)
        sp.blob(sp.line_mask([(32, 32), (32 + ca * 31, 32 + sa * 31)], 2), "wood", bias=0.0, height=0.3)
    sp.blob(sp.ellipse(32, 32, 3, 3), "bark", bias=0.1, height=0.8)
    sp.outline()
    return sp


def sword_in_ground():
    sp = Sprite(12, 26)
    sp.blob(sp.rect(5, 8, 2, 15), "silver", bias=0.1, height=0.4)
    sp.flat(sp.rect(6, 8, 1, 15), "S2")
    sp.blob(sp.rect(2, 6, 8, 2), "gold", bias=0.0, height=0.4)
    sp.blob(sp.rect(5, 1, 2, 5), "bark", bias=0.0, height=0.4)
    sp.pixel(5, 0, "E3"); sp.pixel(6, 0, "E3")
    sp.blob(sp.ellipse(6, 23.5, 5, 1.6), "dirt", bias=0.0, height=0.3)
    sp.outline()
    return sp


def chronolith_broken():
    """멀리 땅에 비스듬히 박힌 부서진 결정 기둥 (깨어난 풀밭에서 보이는 목표)."""
    sp = Sprite(48, 96)
    rng, r = seeded("chronolith")
    body = sp.poly([(12, 94), (30, 94), (40, 14), (34, 4), (22, 10)])
    sp.blob(body, "crystal", bias=0.0, height=1.6, levels=5)
    # 깨진 금
    x, y = 26, 30
    for i in range(30):
        if sp.alpha[y, x]: sp.pixel(x, y, "W1")
        y += 1; x += int(rng.integers(-1, 2))
    shard = sp.poly([(36, 40), (44, 30), (42, 46)])
    sp.blob(shard, "crystal", bias=0.1, height=0.8)
    sp.blob(jag(sp.rect(8, 88, 30, 7), rng, 0.5), "moss", bias=0.0, height=0.4)
    sp.outline()
    return sp


def build():
    out = {
        "props/fence_h": fence("h"), "props/fence_post": fence("p"),
        "props/house_0": house(0), "props/house_1": house(1),
        "props/well": well(), "props/swing_frame": swing_frame(), "props/swing_seat": swing_seat(),
        "props/dining_table": dining_table(), "props/laundry_posts": laundry_posts(),
        "props/cloth_0": cloth(0), "props/cloth_1": cloth(1), "props/cloth_2": cloth(2),
        "props/statue": statue(), "props/lantern_off": lantern(False), "props/lantern_on": lantern(True),
        "props/workbench": workbench(), "props/chest_closed": chest(False), "props/chest_open": chest(True),
        "props/storage": storage(), "props/windmill_body": windmill_body(), "props/windmill_blades": windmill_blades(),
        "props/sword_in_ground": sword_in_ground(), "props/chronolith_broken": chronolith_broken(),
    }
    for k, sp in out.items():
        save(sp, k)
    return len(out)


if __name__ == "__main__":
    print("props:", build())

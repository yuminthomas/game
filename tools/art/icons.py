"""16×16 아이콘: 무기(무기 그림을 기울여 축소), 방어구, 소모품, 재료, 스킬서, 스킬, 기본 행동."""
import json
import math
import os

import numpy as np
from PIL import Image

from lib import OUT_ROOT, Sprite, save, seeded
from palette import COLORS

DATA = os.path.join(os.path.dirname(__file__), "..", "..", "data")


def load(name):
    return json.load(open(os.path.join(DATA, name), encoding="utf-8"))


def from_image(img):
    sp = Sprite(img.width, img.height)
    a = np.array(img)
    sp.alpha = a[..., 3] > 0
    sp.rgb = a[..., :3].copy()
    return sp


def weapon_icon(wid):
    im = Image.open(os.path.join(OUT_ROOT, "weapons", wid + ".png"))
    bbox = im.getbbox()
    im = im.crop(bbox)
    # 외곽선 제거 후 축소·회전 → 다시 외곽선
    arr = np.array(im)
    out_col = np.array(COLORS["O0"])
    mask = (arr[..., :3] == out_col).all(-1)
    arr[mask, 3] = 0
    im = Image.fromarray(arr)
    s = min(1.0, 17.0 / im.width)
    im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * max(s, 0.6)))), Image.NEAREST)
    im = im.rotate(45, resample=Image.NEAREST, expand=True)
    canvas = Image.new("RGBA", (16, 16))
    canvas.paste(im, ((16 - im.width) // 2, (16 - im.height) // 2), im)
    sp = from_image(canvas)
    sp.outline()
    return sp


def armor_icon(a):
    sp = Sprite(16, 16)
    slot = a["slot"]
    rmp = {"#6b5a44": "bark", "#7a5434": "wood", "#8a6a3a": "wood", "#4a3424": "bark", "#b08a3a": "gold", "#8c96a6": "silver"}.get(a.get("look", {}).get("color", ""), "silver")
    if slot == "helmet": sp.blob(sp.ellipse(8, 8, 6, 5) | sp.rect(2, 8, 12, 3), rmp, height=1.0)
    elif slot == "chest": sp.blob(sp.poly([(3, 2), (13, 2), (12, 14), (4, 14)]) | sp.rect(1, 2, 14, 4), rmp, height=1.0)
    elif slot == "gloves": sp.blob(sp.rect(4, 4, 7, 9) | sp.rect(11, 6, 2, 4), rmp, height=0.8)
    elif slot == "boots": sp.blob(sp.rect(4, 2, 5, 11) | sp.rect(4, 10, 9, 4), rmp, height=0.8)
    elif slot == "ring":
        sp.blob(sp.ellipse(8, 9, 5, 4.5) & ~sp.ellipse(8, 9, 2.5, 2), "gold", height=0.8)
        sp.blob(sp.ellipse(8, 4, 2, 2), "cloth_pink", bias=0.1, height=0.8)
    elif slot == "necklace":
        for i in range(10):
            t = i / 9
            sp.pixel(int(3 + 10 * t), int(2 + 6 * math.sin(math.pi * t)), "E4")
        sp.blob(sp.ellipse(8, 11, 3, 3), "slime", bias=0.1, height=1.0)
    sp.outline()
    return sp


def misc_icon(kind):
    sp = Sprite(16, 16)
    if kind == "potion":
        sp.blob(sp.rect(6, 2, 4, 3), "wood", height=0.3); sp.blob(sp.ellipse(8, 10, 5, 5), "roof", bias=0.1, height=1.0); sp.pixel(6, 8, "S5")
    elif kind == "herb_bundle":
        for i in range(5): sp.blob(sp.ellipse(4 + i * 2, 5 + (i % 2), 2, 4), "leaf", height=0.6)
        sp.blob(sp.rect(6, 9, 4, 6), "wood", height=0.3)
    elif kind == "stamina_candy":
        sp.blob(sp.ellipse(8, 8, 4, 4), "crystal", bias=0.1, height=1.0); sp.blob(sp.poly([(1, 6), (4, 8), (1, 10)]), "cloth_white", height=0.3); sp.blob(sp.poly([(15, 6), (12, 8), (15, 10)]), "cloth_white", height=0.3)
    elif kind in ("return_sand", "oblivion_sand", "time_sand"):
        col = {"return_sand": "gold", "oblivion_sand": "cloth_pink", "time_sand": "dirt"}[kind]
        sp.blob(sp.rect(4, 1, 8, 2), "wood", height=0.3); sp.blob(sp.rect(4, 13, 8, 2), "wood", height=0.3)
        sp.blob(sp.poly([(5, 3), (11, 3), (8, 8)]) | sp.poly([(8, 8), (11, 13), (5, 13)]), col, bias=0.1, height=0.6)
    elif kind == "antidote":
        sp.blob(sp.rect(6, 2, 4, 3), "wood", height=0.3); sp.blob(sp.ellipse(8, 10, 5, 5), "slime", bias=0.0, height=1.0)
    elif kind == "chrono_shard":
        sp.blob(sp.poly([(8, 1), (12, 7), (8, 15), (4, 7)]), "crystal", bias=0.1, height=1.2)
    elif kind.startswith("dust_"):
        g = kind[5:]
        col = {"common": "stone", "rare": "water", "epic": "cloth_pink", "legendary": "fire", "mythic": "roof"}.get(g, "stone")
        for (x, y, r) in [(6, 9, 3), (10, 10, 3), (8, 7, 3)]: sp.blob(sp.ellipse(x, y, r, r * 0.8), col, height=0.6)
    else:
        rmp = {"slime_goo": "slime", "wolf_hide": "bark", "firefly_dust": "fire", "moss_chunk": "moss", "glow_spore": "water", "stag_antler": "cloth_white"}.get(kind, "stone")
        rng, r = seeded("mat", kind)
        sp.blob(sp.ellipse(8, 9, 5, 4) | sp.ellipse(7 + rng.random() * 2, 7, 3, 3), rmp, bias=0.05, height=1.0)
    sp.outline()
    return sp


TIER = {"old": "stone", "trainee": "water", "master": "cloth_pink", "meridian": "fire", "chrono": "crystal"}


def book_icon(tier):
    sp = Sprite(16, 16)
    sp.blob(sp.rect(3, 2, 10, 12), TIER[tier], bias=-0.1, height=0.6, flat_top=True)
    sp.flat(sp.rect(4, 12, 9, 1), "S5")
    sp.flat(sp.rect(5, 4, 1, 8), "O1")
    sp.flat(sp.rect(7, 5, 4, 1), "S5"); sp.flat(sp.rect(7, 7, 3, 1), "S4")
    sp.outline()
    return sp


def glyph(sp, pose, col):
    if pose == "slash":
        for i in range(10): sp.pixel(3 + i, 12 - i, col); sp.pixel(4 + i, 12 - i, "S3")
        sp.pixel(3, 12, "E4"); sp.pixel(2, 13, "E4")
    elif pose == "thrust":
        for x in range(2, 12): sp.pixel(x, 8, col)
        for d in range(3): sp.pixel(12 + d, 8, col); sp.pixel(12, 7 + d, col)
    elif pose == "smash":
        for y in range(2, 10): sp.pixel(8, y, col); sp.pixel(7, y, "S3")
        for x in range(3, 14): sp.pixel(x, 12, col)
        sp.pixel(4, 11, col); sp.pixel(12, 11, col)
    elif pose == "spin":
        for i in range(14):
            a = i / 14 * math.tau
            sp.pixel(int(8 + math.cos(a) * 5), int(8 + math.sin(a) * 5), col if i % 3 else "S3")
    elif pose == "shoot":
        for x in range(2, 13): sp.pixel(x, 8, col)
        sp.pixel(12, 7, col); sp.pixel(12, 9, col); sp.pixel(13, 8, col); sp.pixel(2, 7, "L1"); sp.pixel(2, 9, "L1")
    elif pose == "guard":
        sp.blob(sp.poly([(4, 3), (12, 3), (12, 9), (8, 13), (4, 9)]), "silver", bias=0.0, height=0.6)
    else:
        for i in range(-4, 5): sp.pixel(8 + i, 8, col); sp.pixel(8, 8 + i, col)
        sp.pixel(6, 6, col); sp.pixel(10, 6, col); sp.pixel(6, 10, col); sp.pixel(10, 10, col)


def skill_icon(s):
    sp = Sprite(16, 16)
    tier = s["tier"]
    bg = {"old": "S1", "trainee": "W1", "master": "V0", "meridian": "R1", "chrono": "W2"}[tier]
    sp.flat(sp.rect(0, 0, 16, 16), "O1")
    sp.flat(sp.rect(1, 1, 14, 14), bg)
    glyph(sp, s.get("pose", "cast"), "S5" if tier != "chrono" else "C1")
    return sp


def action_icon(a):
    sp = Sprite(16, 16)
    sp.flat(sp.rect(0, 0, 16, 16), "O1")
    sp.flat(sp.rect(1, 1, 14, 14), "N0")
    if a == "attack": glyph(sp, "slash", "S5")
    elif a == "dash":
        for x in range(2, 11): sp.pixel(x, 8, "C1")
        for d in range(4): sp.pixel(10 + d, 8, "C1"); sp.pixel(10, 5 + d, "C1"); sp.pixel(10, 11 - d, "C1")
        sp.pixel(3, 5, "C0"); sp.pixel(3, 11, "C0")
    elif a == "parry": glyph(sp, "guard", "S5")
    elif a == "interact":
        sp.blob(sp.rect(5, 3, 3, 9) | sp.rect(8, 6, 3, 6) | sp.rect(4, 10, 8, 3), "cloth_white", height=0.5)
    elif a == "menu":
        for y in (4, 7, 10): sp.flat(sp.rect(3, y, 10, 2), "S4")
    else:
        col = {"win_inventory": "E4", "win_equipment": "S4", "win_stats": "R3", "win_skills": "V1", "win_keyconfig": "G5", "win_worldmap": "W3", "win_codex": "L2", "minimap": "C0"}.get(a, "S4")
        sp.flat(sp.rect(3, 3, 10, 10), "S3"); sp.flat(sp.rect(4, 6, 8, 6), "N1"); sp.flat(sp.rect(6, 8, 4, 2), col)
    return sp


def build():
    n = 0
    for w in load("weapons.json")["weapons"]:
        save(weapon_icon(w["id"]), "icons/" + w["id"], with_normal=False); n += 1
    items = load("items.json")
    for a in items["armor"]:
        save(armor_icon(a), "icons/" + a["id"], with_normal=False); n += 1
    for c in items["consumables"] + items["materials"]:
        save(misc_icon(c["id"]), "icons/" + c["id"], with_normal=False); n += 1
    for t in TIER:
        save(book_icon(t), "icons/book_" + t, with_normal=False); n += 1
    for s in load("skills.json")["skills"]:
        save(skill_icon(s), "skills/" + s["id"], with_normal=False); n += 1
    for a in ["attack", "dash", "parry", "interact", "menu", "win_inventory", "win_equipment", "win_stats", "win_skills", "win_keyconfig", "win_worldmap", "win_codex", "minimap"]:
        save(action_icon(a), "icons/action_" + a, with_normal=False); n += 1
    return n


if __name__ == "__main__":
    print("icons:", build())

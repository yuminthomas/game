"""15단계 [3] 구조물 부품 키트 + 설계도 조립 (docs/ART_STYLE.md 10장 '구조물 규칙').

무작위 상자를 쌓지 않는다. 구조물은 data/structures/<이름>.json 설계도(손으로 고칠 수 있는 부품 목록)로 조립한다.
  설계도: {"size": [W, H], "bottom": 1, "parts": [{"part": "plinth", "x": .., "y": .., "w": .., "h": .., ...}, ...],
          "colliders": [[x, y, w, h], ...] (없으면 땅에 닿은 부품의 바닥 면에서 자동), "rule": {props.json 규칙에 더할 값}}
  x, y = 부품 상자(윗면 포함)의 왼쪽 위, w = 앞면 폭 + 오른쪽 옆면(side, 기본 2), h = 윗면 + 앞면.
  나중에 적은 부품이 앞(가림). 땅 줄 = H - bottom.
결과: assets/sprites/structures/<이름>.png (+ _n) 와 <이름>.json (크기·바닥·충돌 — Prop 이 읽음).

명암(규칙 3): 빛은 왼쪽 위 — 윗면 R0(가장 밝음) / 앞면 R2 / 오른쪽 옆면 S2(어둡게), 한 면 한 색.
  예외는 벽돌·이음 줄(S3)과 덩굴·이끼(T2·T3) 뿐.
부서짐(규칙 4): 윗부분에만 큰 직각 계단(최소 6px), 떨어진 조각은 바로 아래 땅에 몇 개(rubble).
"""
import json
import os

import numpy as np

import stone
from lib import Canvas, N_FRONT, N_SIDE, N_TOP, OUT_ROOT, face, rng_for, runs, save
from stone import BRICK, FRONT, SIDE, TOP

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BP_DIR = os.path.join(ROOT, "data", "structures")
DARK = "D2"          # 깊은 안쪽 (우물 물, 묻힌 문 안쪽 어둠)
WOOD_TOP, WOOD_FRONT = "E3", "E2"
VINE, LEAF = "T2", "T3"
MIN_STEP = 6         # 부서진 계단 한 단의 최소 길이·깊이 (규칙 4: 큰 계단만)


# ---------------------------------------------------------------- 기본 상자
def _box(cv, x, y, w, h, top, side=2, colors=(TOP, FRONT, SIDE), hgt=1.0):
    """윗면 top px + 앞면 (h - top) + 오른쪽 옆면 side px. w 는 옆면 포함."""
    fw = w - side
    t, f, s = colors
    face(cv, x, y, fw, top, t, N_TOP, hgt + 1.0)
    face(cv, x, y + top, fw, h - top, f, N_FRONT, hgt)
    if side > 0:
        face(cv, x + fw, y + 1, side, h - 2, s, N_SIDE, hgt + 0.5)


def _line(cv, x, y, w, name=BRICK):
    face(cv, x, y, w, 1, name, N_FRONT, 1.0)


def _vline(cv, x, y, h, name=BRICK):
    face(cv, x, y, 1, h, name, N_FRONT, 1.0)


def _steps(rng, w, spec):
    """부서진 윗부분 계단 목록 [(길이, 깊이)]. spec = {"depth": d, "lo": .., "hi": ..} 또는 {"steps": [[길이, 깊이], ...]}."""
    if spec is None:
        return []
    if "steps" in spec:
        return [(int(a), int(b)) for a, b in spec["steps"]]
    d = int(spec.get("depth", 12))
    lo, hi = max(MIN_STEP, int(spec.get("lo", 8))), max(MIN_STEP, int(spec.get("hi", 18)))
    shape = spec.get("shape", "random")
    rs = runs(rng, w, lo, hi)
    out = []
    n = len(rs)
    for i, L in enumerate(rs):
        if shape == "center":        # 가운데가 가장 깊게 (윗돌 가운데 부서짐)
            k = 1.0 - abs((i + 0.5) / n - 0.5) * 2.0
            dd = int(round(d * k / MIN_STEP)) * MIN_STEP if d >= MIN_STEP else 0
        elif shape == "right":       # 오른쪽으로 갈수록 깊게
            dd = int(round(d * i / max(1, n - 1) / MIN_STEP)) * MIN_STEP
        elif shape == "left":
            dd = int(round(d * (n - 1 - i) / max(1, n - 1) / MIN_STEP)) * MIN_STEP
        else:
            dd = int(rng.integers(0, d // MIN_STEP + 1)) * MIN_STEP
        out.append((L, min(d, dd)))
    return out


def _break_top(cv, x, y, fw, top, steps, side=2):
    """윗부분을 계단으로 깎는다: 계단마다 깎인 깊이 아래에 윗면(top px)을 다시 칠한다. 오른쪽 옆면도 같이 깎인다."""
    sx = x
    for i, (L, d) in enumerate(steps):
        last = i == len(steps) - 1
        L2 = L + (side if last else 0)
        if d > 0:
            cv.alpha[max(0, y):y + d, sx:sx + L2] = False
            face(cv, sx, y + d, L, top, TOP, N_TOP, 2.0)
        sx += L


def _bricks(cv, rng, x, y, w, h, amount=1.0):
    """앞면 일부에만 벽돌 (stone.brick_lines). amount 0 이면 없음."""
    if amount <= 0 or w < 12 or h < 12:
        return
    stone.brick_lines(cv, rng, x, y, w, h)
    if amount >= 2 and h >= 40:
        stone.brick_lines(cv, rng, x, y + h // 2, w, h // 2)


def _vines(cv, rng, x, y, fw, n):
    """덩굴(규칙 6): 윗면 앞 가장자리에서 앞면으로 조금 늘어짐 — 잎 덩어리 2px 사각형 + 1px 줄기."""
    for _ in range(int(n)):
        vx = x + int(rng.integers(1, max(2, fw - 4)))
        L = int(rng.integers(5, 12))
        face(cv, vx - 1, y - 1, 4, 2, LEAF, N_TOP, 2.0)          # 윗면 가장자리 잎
        _vline(cv, vx, y + 1, L, VINE)
        for k in range(2, L, 4):
            face(cv, vx + (1 if k % 8 == 2 else -1), y + k, 2, 2, VINE, N_FRONT, 1.0)


# ---------------------------------------------------------------- 부품
def p_block(cv, rng, b):
    """일반 돌 상자 (모든 부품의 바탕)."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    side = b.get("side", 2)
    top = b.get("top", 6)
    _box(cv, x, y, w, h, top, side)
    fw = w - side
    _bricks(cv, rng, x, y + top, fw, h - top, b.get("bricks", 0))
    for jy in b.get("joints", []):                            # 가로 이음 줄 (앞면 기준 y)
        _line(cv, x, y + top + jy, fw)
    if "break" in b:
        _break_top(cv, x, y, fw, top, _steps(rng, fw, b["break"]), side)
    if b.get("vines"):
        _vines(cv, rng, x, y + top, fw, b["vines"])


def p_plinth(cv, rng, b):
    """기단: 넓고 낮은(또는 높은) 받침. 윗면이 넓어 위 부품이 그 위에 선다. 앞면 일부에 벽돌."""
    b = dict({"top": 8, "bricks": 1}, **b)
    p_block(cv, rng, b)


def p_column(cv, rng, b):
    """기둥 몸통: 좁고 높은 상자. broken 0 = 온전(위에 기둥머리), 1~3 = 위가 큰 계단으로 부서짐(깊이 12·24·36)."""
    br = int(b.get("broken", 0))
    bb = dict({"top": 4, "bricks": b.get("bricks", 0)}, **b)
    if br and "break" not in bb:
        bb["break"] = {"depth": 12 * br, "lo": 6, "hi": 12}
    n = int(b.get("drums", 0))                                # 원통 마디 (가로 이음 줄)
    if n:
        seg = (b["h"] - bb["top"]) // (n + 1)
        bb["joints"] = [seg * (i + 1) for i in range(n)]
    p_block(cv, rng, bb)


def p_capital(cv, rng, b):
    """기둥머리: 기둥보다 넓은 얇은 상자, 맨 위·아래에 이음 줄(윗돌·기둥과의 경계)."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    side = b.get("side", 2)
    top = b.get("top", 3)
    _box(cv, x, y, w, h, top, side)
    _line(cv, x, y + h - 1, w - side)


def p_lintel(cv, rng, b):
    """윗돌: 기둥들을 가로지르는 긴 상자. break = 윗부분만 큰 계단으로 부서짐 (shape center = 가운데 부서짐)."""
    bb = dict({"top": 10, "joints": [int((b["h"] - b.get("top", 10)) * 0.6)]}, **b)
    p_block(cv, rng, bb)


def p_wall(cv, rng, b):
    """벽 조각: windows = [[x, y, w, h]] (부품 기준) 뚫린 창 — 아래턱에 윗면 한 줄, 위턱 아래에 옆면 그늘 한 줄."""
    bb = dict({"top": 6, "bricks": 1}, **b)
    p_block(cv, rng, bb)
    for wx, wy, ww, wh in b.get("windows", []):
        X, Y = b["x"] + wx, b["y"] + wy
        cv.alpha[Y:Y + wh, X:X + ww] = False
        face(cv, X, Y + wh, ww, 1, TOP, N_TOP, 2.0)
        face(cv, X, Y - 1, ww, 1, SIDE, N_FRONT, 1.0)


def p_arch(cv, rng, b):
    """아치: 벽 상자에 직각 계단으로 좁아지는 문 구멍 (opening = [x, 폭, 높이], 위로 3단 좁아짐)."""
    p_wall(cv, rng, dict(b, windows=[]))
    ox, ow, oh = b["opening"]
    X, base = b["x"] + ox, b["y"] + b["h"]
    st = int(b.get("step", 4))
    cv.alpha[base - oh:base, X:X + ow] = False
    for k in range(1, 4):
        cv.alpha[base - oh - st * k:base - oh - st * (k - 1), X + st * k:X + ow - st * k] = False
    face(cv, X + st * 3, base - oh - st * 3 - 1, ow - st * 6, 1, SIDE, N_FRONT, 1.0)   # 구멍 위 그늘
    for v in b.get("windows", []):
        wx, wy, ww, wh = v
        cv.alpha[b["y"] + wy:b["y"] + wy + wh, b["x"] + wx:b["x"] + wx + ww] = False
        face(cv, b["x"] + wx, b["y"] + wy + wh, ww, 1, TOP, N_TOP, 2.0)


def p_stairs(cv, rng, b):
    """정면 계단: 위에서부터 디딤판(윗면 tread px) + 챌판(앞면 riser px)을 번갈아. 오른쪽 옆면은 계단 전체 높이."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    side = b.get("side", 2)
    fw = w - side
    tread, riser = int(b.get("tread", 3)), int(b.get("riser", 4))
    yy = y
    while yy < y + h:
        face(cv, x, yy, fw, min(tread, y + h - yy), TOP, N_TOP, 2.0)
        yy += tread
        if yy >= y + h:
            break
        face(cv, x, yy, fw, min(riser, y + h - yy), FRONT, N_FRONT, 1.0)
        _line(cv, x, min(y + h - 1, yy + riser - 1), fw)     # 챌판 아래 그늘 줄 (디딤판과 구분)
        yy += riser
    if side:
        face(cv, x + fw, y + 1, side, h - 2, SIDE, N_SIDE, 1.5)


def p_dais(cv, rng, b):
    """단상: 넓은 윗면(위에 올라설 수 있어 보이게) + 낮은 앞면, 윗면 앞 가장자리 아래에 처마 줄."""
    bb = dict({"top": max(8, b["h"] // 2), "bricks": 0}, **b)
    p_block(cv, rng, bb)
    _line(cv, b["x"], b["y"] + bb["top"] + 2, b["w"] - b.get("side", 2))


def p_roof(cv, rng, b):
    """지붕 조각: 층마다 좁아지는 계단식 지붕(직각). tiers = 층 수, inset = 층마다 안쪽으로."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    n = int(b.get("tiers", 3))
    inset = int(b.get("inset", 8))
    th = h // n
    for i in range(n):
        tx = x + inset * (n - 1 - i)
        tw = w - inset * 2 * (n - 1 - i)
        _box(cv, tx, y + th * i, tw, th + (h - th * n if i == n - 1 else 0), max(3, th // 3), b.get("side", 2))
    if "break" in b:
        _break_top(cv, x, y, w - b.get("side", 2), max(3, th // 3), _steps(rng, w - b.get("side", 2), b["break"]), b.get("side", 2))


def p_tower(cv, rng, b):
    """탑 밑동: 큰 상자 + door [x, 폭, 높이] 뚫린 입구(위 그늘) + slits [[x, y]] 좁은 창(3×10)."""
    bb = dict({"top": 10, "bricks": 2}, **b)
    p_block(cv, rng, bb)
    if "door" in b:
        dx, dw, dh = b["door"]
        X, base = b["x"] + dx, b["y"] + b["h"]
        cv.alpha[base - dh:base, X:X + dw] = False
        face(cv, X, base - dh - 3, dw, 3, SIDE, N_FRONT, 1.0)                 # 문 위 돌(그늘진 상인방)
    for sx, sy in b.get("slits", []):
        X, Y = b["x"] + sx, b["y"] + sy
        cv.alpha[Y:Y + 10, X:X + 3] = False
        face(cv, X, Y + 10, 3, 1, TOP, N_TOP, 2.0)


def p_statue_head(cv, rng, b):
    """석상 머리: 상자 + 이마 띠, 눈두덩(가로 줄 둘), 코(앞면에 작은 상자, 오른쪽 그늘), 입(짧은 줄). face = 얼굴이 앞을 봄."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    side = b.get("side", 2)
    top = b.get("top", max(4, h // 5))
    _box(cv, x, y, w, h, top, side)
    fw = w - side
    fy = y + top
    fh = h - top
    _line(cv, x, fy + fh // 6, fw)                                       # 이마 띠 (관)
    ew = max(3, fw // 5)
    ey = fy + fh * 2 // 5
    face(cv, x + fw // 5, ey, ew, 2, BRICK, N_FRONT, 1.0)                 # 눈
    face(cv, x + fw - fw // 5 - ew, ey, ew, 2, BRICK, N_FRONT, 1.0)
    nx = x + fw // 2 - 2
    face(cv, nx, ey, 4, fh // 4, TOP, N_TOP, 1.6)                          # 코 (밝은 윗면 쪽)
    face(cv, nx + 4, ey + 1, 1, fh // 4, SIDE, N_SIDE, 1.2)                # 코 오른쪽 그늘
    face(cv, x + fw // 2 - ew // 2 - 1, fy + fh * 3 // 4, ew + 2, 1, BRICK, N_FRONT, 1.0)   # 입
    if "break" in b:
        _break_top(cv, x, y, fw, top, _steps(rng, fw, b["break"]), side)


def p_statue_hand(cv, rng, b):
    """석상 손: 손바닥 상자 + 위로 선 손가락 넷(좁은 상자, 길이 다름) + 옆으로 엄지."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    side = b.get("side", 2)
    fw = w - side
    ph = h * 5 // 9
    py = y + h - ph
    fing = [0.75, 1.0, 0.9, 0.65]
    gw = max(4, (fw - 6) // 4)
    for i, k in enumerate(fing):                       # 손가락 (뒤 → 앞 순서 상관없이 같은 줄)
        fl = int((h - ph) * k) + 4
        _box(cv, x + 2 + i * (gw + 1), py - fl + 4, gw + 1, fl, 3, 1)
    _box(cv, x, py, w, ph, max(4, ph // 4), side)
    _box(cv, x - gw, py + ph // 3, gw + 2, ph // 2, 3, 0)                  # 엄지 (왼쪽, 밝은 쪽)


def p_statue_torso(cv, rng, b):
    """누운 석상 몸통: 긴 상자 + 어깨 턱(위쪽 넓은 단) + 허리띠·옷 주름(세로 이음 줄 몇 개)."""
    bb = dict({"top": max(8, b["h"] // 3)}, **b)
    p_block(cv, rng, bb)
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    fw = w - b.get("side", 2)
    top = bb["top"]
    _vline(cv, x + fw * 2 // 5, y + top, h - top)                       # 허리띠
    _vline(cv, x + fw * 2 // 5 + 3, y + top, h - top)
    for k in (0.62, 0.74, 0.86):                                         # 옷 주름 (세로, 앞면 아래쪽 반만)
        _vline(cv, x + int(fw * k), y + top + (h - top) // 2, (h - top) // 2)


def p_column_fallen(cv, rng, b):
    """쓰러진 기둥: 누운 긴 상자, 원통 마디(세로 이음 줄), 오른쪽 끝 단면(옆면 S2 + 안쪽 사각 테두리)."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    end = int(b.get("end", h - 2))
    top = b.get("top", max(4, h // 3))
    fw = w - end
    _box(cv, x, y, fw, h, top, 0)
    for k in range(1, int(b.get("drums", 3)) + 1):
        _vline(cv, x + fw * k // (int(b.get("drums", 3)) + 1), y + top, h - top)
    face(cv, x + fw, y + 1, end, h - 1, SIDE, N_SIDE, 1.5)               # 끝 단면 (오른쪽 = 그늘)
    face(cv, x + fw + 2, y + 3, end - 4, 1, BRICK, N_SIDE, 1.5)           # 단면 안쪽 테두리 (조금 밝은 줄)
    face(cv, x + fw + 2, y + h - 3, end - 4, 1, BRICK, N_SIDE, 1.5)


def p_rubble(cv, rng, b):
    """돌무더기: 땅 위 작은 돌 상자 n 개 (뒤 → 앞, 아래에서 위로 겹쳐). 부서진 곳 바로 아래에만 둔다."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    n = int(b.get("n", 4))
    base = y + h
    pieces = []
    for i in range(n):
        pw = int(rng.integers(10, max(11, min(20, w // 2) + 1)))
        ph = int(rng.integers(7, max(8, min(13, h) + 1)))
        px = x + int(rng.integers(0, max(1, w - pw)))
        lift = 0 if i < max(1, n - 1) else int(rng.integers(0, max(1, ph // 2)))
        pieces.append((base - ph - lift + int(rng.integers(0, 3)), px, pw, ph))
    for py, px, pw, ph in sorted(pieces):
        _box(cv, px, min(py, base - ph), pw, ph, max(2, ph // 3), 2)


def p_well(cv, rng, b):
    """우물: 네모 돌 테 (두꺼운 윗면 안에 안쪽 벽 앞면 + 어두운 물) + 양쪽 돌 기둥과 나무 들보·두레박."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    post_h = int(b.get("post_h", 22))
    ry = y + post_h                       # 테 윗면 시작
    rh = h - post_h
    top = int(b.get("top", 12))
    side = 2
    # 기둥 (테 뒤쪽 가장자리에 박힘) + 들보
    pw = 4
    _box(cv, x + 2, y + 4, pw + 2, post_h + 4, 2, 2)
    _box(cv, x + w - side - pw - 4, y + 4, pw + 2, post_h + 4, 2, 2)
    face(cv, x, y, w - side, 2, WOOD_TOP, N_TOP, 2.0)
    face(cv, x, y + 2, w - side, 3, WOOD_FRONT, N_FRONT, 1.0)
    _box(cv, x, ry, w, rh, top, side)
    rim = 3
    face(cv, x + rim, ry + rim, w - side - rim * 2, 3, FRONT, N_FRONT, 1.0)              # 안쪽 북쪽 벽 (빛 받는 앞면)
    face(cv, x + rim, ry + rim + 3, w - side - rim * 2, top - rim * 2 - 3, DARK, N_TOP, 0.2)   # 깊은 물
    face(cv, x + w // 2 - 1, y + 5, 1, ry + rim + 2 - (y + 5), "E1", N_FRONT, 1.0)       # 줄
    _box(cv, x + w // 2 - 3, ry - 2, 6, 5, 2, 0, (WOOD_TOP, WOOD_FRONT, WOOD_FRONT))     # 두레박
    _bricks(cv, rng, x, ry + top, w - side, rh - top, b.get("bricks", 1))


def p_bridge(cv, rng, b):
    """돌다리 (동서로 건넘): 걷는 다리 바닥(넓은 윗면) + 다리 옆면에 직각 아치 구멍(물이 보임) + 앞·뒤 낮은 난간."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    deck = int(b.get("deck", 40))         # 걷는 면 깊이(윗면 높이)
    par = int(b.get("parapet", 6))        # 난간 높이
    side = 2
    fw = w - side
    _box(cv, x, y, w, par + 3, 3, side)                                 # 뒤 난간
    face(cv, x, y + par + 3, fw, deck, TOP, N_TOP, 2.0)                 # 다리 바닥 (윗면)
    for jx in range(x + 32, x + fw - 8, 32):                            # 바닥 돌판 이음 (큰 면이라 줄 몇 개만)
        face(cv, jx, y + par + 3, 1, deck, "S4", N_TOP, 2.0)
    fy = y + par + 3 + deck
    _box(cv, x, fy - par, w, par + 2, 3, side)                          # 앞 난간 (바닥 앞 가장자리)
    _line(cv, x, fy + 1, fw)                                            # 난간 아래 이음 (다리 옆면과 구분)
    face(cv, x, fy + 2, fw, h - (fy + 2 - y), FRONT, N_FRONT, 1.0)      # 다리 옆면
    face(cv, x + fw, fy + 2, side, h - (fy + 2 - y) - 1, SIDE, N_SIDE, 1.5)
    for ax, aw in b.get("arches", []):                                  # 아치 구멍 (아래에서 위로 2단 좁아짐)
        X = x + ax
        bot = y + h
        ah = bot - (fy + 8)
        cv.alpha[bot - ah + 6:bot, X:X + aw] = False
        cv.alpha[bot - ah + 3:bot - ah + 6, X + 3:X + aw - 3] = False
        cv.alpha[bot - ah:bot - ah + 3, X + 6:X + aw - 6] = False
        face(cv, X + 6, bot - ah - 1, aw - 12, 1, SIDE, N_FRONT, 1.0)


def p_doorframe(cv, rng, b):
    """묻힌 문틀: 양쪽 문설주(높은 상자) + 큰 윗돌, 문 안쪽은 어둠(D2, 깊이로 읽힘). 아래는 땅에 묻혀 땅 줄에서 끝난다."""
    x, y, w, h = b["x"], b["y"], b["w"], b["h"]
    jw = int(b.get("jamb", 28))
    lh = int(b.get("lintel_h", 34))
    top = int(b.get("top", 12))
    side = 2
    fw = w - side
    # 문 안쪽 어둠 (뒤에 먼저): 위쪽 1줄은 윗돌 그늘
    face(cv, x + jw, y + lh, fw - jw * 2, h - lh, DARK, N_FRONT, 0.2)
    face(cv, x + jw, y + lh, fw - jw * 2, 2, SIDE, N_FRONT, 0.5)
    # 땅 밑으로 내려가는 계단 (아래에서 위로: 디딤판은 밝게, 챌판은 어둡게, 깊어질수록 어두워짐) → 문 안쪽이 '깊이'로 읽힘
    yy = y + h
    for nm, hh in (("S3", 3), ("S1", 4), ("S2", 3), ("S1", 4), ("S1", 3), ("D3", 4)):
        yy -= hh
        face(cv, x + jw, yy, fw - jw * 2, hh, nm, N_TOP if hh == 3 else N_FRONT, 0.4)
    _box(cv, x, y + top, jw + side, h - top, 4, side)                    # 왼쪽 문설주
    _box(cv, x + fw - jw, y + top, jw + side, h - top, 4, side)          # 오른쪽 문설주
    _bricks(cv, rng, x, y + top + 4, jw, h - top - 4, 1)
    _box(cv, x, y, w, lh, top, side)                                     # 윗돌
    _line(cv, x, y + lh - 1, fw)
    _line(cv, x, y + top + (lh - top) // 2, fw)                          # 윗돌 앞면 가운데 줄 (두 돌을 이은 것)
    if "break" in b:
        _break_top(cv, x, y, fw, top, _steps(rng, fw, b["break"]), side)


PARTS = {
    "block": p_block, "plinth": p_plinth, "column": p_column, "capital": p_capital, "lintel": p_lintel,
    "wall": p_wall, "arch": p_arch, "stairs": p_stairs, "dais": p_dais, "roof": p_roof, "tower": p_tower,
    "statue_head": p_statue_head, "statue_hand": p_statue_hand, "statue_torso": p_statue_torso,
    "column_fallen": p_column_fallen, "rubble": p_rubble, "well": p_well, "bridge": p_bridge, "doorframe": p_doorframe,
}


# ---------------------------------------------------------------- 조립
def assemble(name, bp):
    W, H = bp["size"]
    cv = Canvas(W, H)
    for i, part in enumerate(bp["parts"]):
        if "_" in part and len(part) == 1:
            continue
        fn = PARTS[part["part"]]
        rng = rng_for("kit", name, i, part.get("seed", 0))
        fn(cv, rng, part)
    return cv


def colliders(bp):
    """충돌(규칙 7) = 땅에 닿는 면. 설계도에 colliders 가 없으면 땅 줄에 닿은 부품마다 [앞면 폭 × 깊이] 사각형.
    깊이 = depth 값, 없으면 윗면 높이 × 1.6 (6~32px). 결과는 Prop 좌표 [가운데 x, 가운데 y, 폭, 높이] (발 줄 = 0)."""
    W, H = bp["size"]
    bottom = int(bp.get("bottom", 1))
    ground = H - bottom
    out = []
    if "colliders" in bp:
        for x, y, w, h in bp["colliders"]:
            out.append([x + w / 2 - W / 2, y + h / 2 - ground, w, h])
        return out
    for p in bp["parts"]:
        if "part" not in p or p.get("solid", True) is False:
            continue
        if p["y"] + p["h"] < ground - 1 and not p.get("solid"):
            continue
        side = p.get("side", 2)
        fw = p["w"] - side
        d = p.get("depth")
        if d is None:
            d = int(round(min(32, max(6, p.get("top", 8) * 1.6))))
        out.append([p["x"] + fw / 2 - W / 2, -d / 2, fw, d])
    return out


def load_blueprints(sub=""):
    """data/structures/*.json = 새 구조물(st_*), data/structures/props/*.json = 옛 이름 그대로 다시 만드는 소품(props/<이름>, 규칙은 props.json)."""
    out = {}
    d = os.path.join(BP_DIR, sub)
    for fn in sorted(os.listdir(d)):
        if fn.endswith(".json"):
            with open(os.path.join(d, fn), encoding="utf-8") as f:
                out[fn[:-5]] = json.load(f)
    return out


def build():
    for name, bp in load_blueprints("props").items():          # 15단계 [4]: 전수 조사에서 고친 옛 유적 소품
        bp.pop("colliders", None)
        if not colliders(bp):
            raise ValueError(f"props/{name}: 땅에 닿는 부품이 없다 (떠 있음)")
        save(assemble(name, bp), "props/" + name)
    bps = load_blueprints()
    for name, bp in bps.items():
        if not colliders(bp):
            raise ValueError(f"{name}: 땅에 닿는 부품이 없다 (떠 있음, 규칙 2·7) — 부품 y + h 를 땅 줄(H - bottom)에 맞춘다")
        cv = assemble(name, bp)
        save(cv, "structures/" + name)
        meta = {"size": bp["size"], "bottom": int(bp.get("bottom", 1)), "colliders": colliders(bp),
                "rule": bp.get("rule", {}), "_comment": "tools/art/kit.py 가 data/structures/%s.json 에서 만든 것. 손대지 않는다." % name}
        with open(os.path.join(OUT_ROOT, "structures", name + ".json"), "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False, indent=1)
    return len(bps)


def parts_sheet():
    """부품 키트 한눈에 보기 (문서용): 부품마다 기본값으로 하나씩."""
    demo = [
        ("plinth", dict(w=46, h=60)), ("column", dict(w=22, h=80, drums=2)), ("column", dict(w=22, h=80, broken=1, drums=2)),
        ("column", dict(w=22, h=80, broken=3, drums=2)), ("capital", dict(w=30, h=10)), ("lintel", dict(w=90, h=30)),
        ("lintel", dict(w=90, h=30, **{"break": {"depth": 18, "shape": "center", "lo": 10, "hi": 16}})),
        ("wall", dict(w=60, h=50)), ("wall", dict(w=60, h=70, windows=[[22, 22, 12, 16]])), ("wall", dict(w=60, h=60, **{"break": {"depth": 24, "shape": "right"}})),
        ("arch", dict(w=70, h=80, opening=[18, 34, 46])), ("stairs", dict(w=40, h=34)), ("dais", dict(w=80, h=24)),
        ("roof", dict(w=90, h=36, tiers=3)), ("tower", dict(w=80, h=110, door=[28, 22, 34], slits=[[16, 30], [58, 30]])),
        ("statue_head", dict(w=40, h=44)), ("statue_hand", dict(w=34, h=40)), ("statue_torso", dict(w=110, h=34)),
        ("column_fallen", dict(w=100, h=22)), ("rubble", dict(w=40, h=14, n=5)), ("well", dict(w=40, h=46)),
        ("bridge", dict(w=110, h=70, arches=[[14, 30], [64, 30]])), ("doorframe", dict(w=110, h=90)),
    ]
    from PIL import Image
    pad = 10
    tiles = []
    for i, (p, kw) in enumerate(demo):
        cw, ch = kw["w"] + 20, kw["h"] + 20
        cv = Canvas(cw, ch)
        kw = dict(kw, x=12, y=6, part=p)
        PARTS[p](cv, rng_for("kitdemo", i), kw)
        tiles.append(cv.image())
    width = 1100
    x = y = pad
    rowh = 0
    pos = []
    for im in tiles:
        if x + im.width * 2 > width:
            x = pad; y += rowh + pad; rowh = 0
        pos.append((x, y)); x += im.width * 2 + pad; rowh = max(rowh, im.height * 2)
    sh = Image.new("RGBA", (width, y + rowh + pad), (58, 74, 70, 255))
    for im, p in zip(tiles, pos):
        sh.alpha_composite(im.resize((im.width * 2, im.height * 2), Image.NEAREST), p)
    return sh

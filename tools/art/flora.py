"""덤불·풀 덩어리·꽃·버섯·빛나는 식물·바위·자갈·낙엽 — 7단계 '상자 세계' (docs/ART_STYLE.md 1장).

모든 부피는 상자(밝은 윗면 + 어두운 앞면 [+ 오른쪽 옆면]), 면마다 한 색, 무늬·점·디더링 없음.
파일 이름·크기 규약은 6단계와 같다 (data/props.json 규칙·구역 배치를 그대로 쓴다).

nature/bush_<low|fern|flower|big|thicket>_<변형 0~3>_<색 0~2>.png   작은 상자 2~5개 덩어리 (flower 는 분홍 꽃 점 1~2)
nature/grass_<0~5>, tuft_<0~3>    풀 덩어리 상자 (한 가닥 한 가닥 그리지 않는다)
nature/flower_<pink|white|blue>_<0~2>   꽃 점 1~2 + 작은 잎 상자
nature/mushroom_<0~3> (2·3 빛남), glowplant_<0~3>, rock_<s|m|l>_<0~2>_<이끼 0/1>, pebble_<0~3>, leaves_<0~3>
"""
from lib import Canvas, box, face, N_TOP, rng_for, save
import trees

# (윗면, 앞면, 옆면) — 잎 상자 색 조합 (나무와 같은 계열, 채도 낮게)
LEAF = [("G3", "M3", "M1"), ("G2", "M2", "M0"), ("G1", "M1", "M0")]
BUSH = {   # 캔버스 (w, h), 상자 수, 큰 상자 (w, h)
    "low": ((22, 14), (2, 3), (11, 8)),
    "fern": ((26, 16), (3, 3), (11, 9)),
    "flower": ((24, 16), (2, 3), (12, 9)),
    "big": ((38, 26), (3, 4), (20, 15)),
    "thicket": ((52, 24), (4, 5), (20, 14)),
}


def cluster(cv, rng, n, bw, bh, colors, base_y):
    """상자 n 개 덩어리: 가운데 큰 상자 + 양옆·위로 어긋난 작은 상자들. 뒤(아래 끝이 위)부터 그려 앞 상자가 가린다.
    반환: 그린 상자 목록 [(x, y, w, h)]"""
    W = cv.w
    boxes = []
    cx = W // 2
    # 가운데 큰 상자
    boxes.append((cx - bw // 2 + int(rng.integers(-1, 2)), base_y - bh, bw, bh))
    for i in range(n - 1):
        w = max(4, int(bw * rng.uniform(0.45, 0.75)))
        h = max(4, int(bh * rng.uniform(0.5, 0.8)))
        side = [-1, 1, 0][i % 3] if i < 3 else (1 if rng.random() < 0.5 else -1)
        if side == 0:                                   # 위로 솟은 작은 상자
            x = cx - w // 2 + int(rng.integers(-bw // 4, bw // 4 + 1))
            y = base_y - bh - h // 2 - int(rng.integers(0, 3))
        else:
            x = cx + side * (bw // 2 - w // 3) - (w if side < 0 else 0) + int(rng.integers(-2, 3))
            y = base_y - h - int(rng.integers(0, max(1, bh - h + 1)))
        boxes.append((max(0, min(W - w - 1, x)), max(0, y), w, h))
    order = sorted(boxes, key=lambda b: b[1] + b[3])            # 아래 끝이 위인 것부터
    top, front, side = colors
    for (x, y, w, h) in order:
        th = max(2, round(h * 0.4))
        box(cv, x, y, w, th, h - th, top, front, side if w >= 8 else None, 1 if w >= 8 else 0, 1.0)
    return order


# 15단계 [4] 덤불 = 나무 규칙의 잎 덩어리 (trees.rects: 겹친 직사각형, 두 톤, 위·왼쪽 밝게) — 단색 직사각형 상자 쌓기 금지
BUSH_COLORS = {"low": [1, 2, 3], "big": [1, 2, 3], "thicket": [1, 5, 2], "flower": [0, 3, 2], "fern": [3, 4, 2]}


def leaf_mass(cv, rng, kind, x0, y0, cw, ch, var, ci):
    """나무 잎과 같은 방식의 잎 덩어리 (줄기 없음)."""
    tones = trees.COLORS[ci]
    for (x, y, w, h, t) in trees.rects(kind, rng, x0, y0, cw, ch, var):
        face(cv, x, y, w, h, tones[[1, 1, 2, 2][t]], trees.N_MID, 1.4)


def fern(cv, rng, W, H, ci):
    """고사리: 가운데가 높고 바깥이 낮은 세로 잎줄기 5~7개 (폭 3px, 위 끝 한 단 좁아짐), 두 톤 번갈아."""
    tones = trees.COLORS[ci]
    n = int(rng.integers(5, 8))
    bw = 3
    span = n * (bw + 1) - 1
    x = (W - span) // 2
    for i in range(n):
        k = 1.0 - abs((i + 0.5) / n - 0.5) * 1.4
        h = max(5, int((H - 2) * k) + int(rng.integers(-1, 2)))
        col = tones[1] if i % 2 == 0 else tones[2]
        face(cv, x, H - h, bw, h, col, trees.N_MID, 1.4)
        face(cv, x + 1, H - h - 2, 1, 2, col, trees.N_MID, 1.4)              # 끝 한 단
        x += bw + 1
    face(cv, (W - span) // 2 + 1, H - 2, span - 2, 2, tones[2], trees.N_MID, 1.2)   # 밑동 그늘 띠


def bush(kind, v, c):
    (W, H), _, _ = BUSH[kind]
    rng = rng_for("bush15", kind, v, c)
    W += v * 2
    cv = Canvas(W, H)
    ci = BUSH_COLORS[kind][c]
    if kind == "fern":
        fern(cv, rng, W, H, ci)
    elif kind == "thicket":                                # 덩어리 둘이 겹친 넓은 덤불
        leaf_mass(cv, rng, "round", 0, 3, W * 3 // 5, H - 4, v, ci)
        leaf_mass(cv, rng, "round", W * 2 // 5, 0, W * 3 // 5 - 1, H - 1, (v + 1) % 4, ci)
    else:
        leaf_mass(cv, rng, "small" if kind == "low" else "round", 0, 0, W - 1, H - 1, v, ci)
    if kind == "flower":                                   # 꽃 2~3송이: 밝은 잎 위 2px 사각 (분홍·흰)
        ys, xs = (cv.alpha[: H // 2]).nonzero()
        for i in range(int(rng.integers(2, 4))):
            if len(xs) == 0: break
            k = int(rng.integers(0, len(xs)))
            face(cv, min(W - 2, xs[k]), max(0, ys[k]), 2, 2, "P3" if (v + i) % 3 else "S6", N_TOP, 2.2)
    return cv


def grass(v):
    """풀 덩어리: 낮은 상자 1~3개 (한 가닥씩 그리지 않음)."""
    rng = rng_for("grass8", v)
    W, H = 10 + v * 2, 8 + (v % 3) * 2
    cv = Canvas(W, H)
    cluster(cv, rng, 1 + v % 3, max(5, W - 4 - v % 3), max(4, H - 2), ("T3", "T1", "D2"), H - 1)
    return cv


def tuft(v):
    rng = rng_for("tuft8", v)
    cv = Canvas(10, 8)
    cluster(cv, rng, 1 + v % 2, 5 + v % 3, 4, ("T3", "T2", "T1"), 7)
    return cv


def flower(color, v):
    """꽃 점 1~2 + 작은 잎 상자."""
    rng = rng_for("flower8", color, v)
    cv = Canvas(12, 10)
    box(cv, 3 + v, 6, 5, 2, 2, "T3", "T1")
    c = {"pink": "P3", "white": "S6", "blue": "B4"}[color]
    face(cv, 4 + v, 4, 2, 2, c, N_TOP, 2.0)
    if v != 1: face(cv, 7 + v - (2 if v == 2 else 0), 5 + (v % 2), 1, 1, c, N_TOP, 2.0)
    return cv


def mushroom(v):
    cv = Canvas(14, 12)
    top, front = [("E4", "E2"), ("S5", "S2"), ("B5", "B2"), ("P4", "P1")][v]
    face(cv, 6, 7, 2, 4, "S3", (0, 0.6, 0.8), 1.0)                  # 대
    box(cv, 3, 3, 8, 2, 3, top, front, hgt=1.5)                      # 갓 (상자)
    if v >= 2: face(cv, 5, 3, 2, 1, "S6", N_TOP, 2.6)               # 빛나는 점 하나
    return cv


def glowplant(v):
    rng = rng_for("glow8", v)
    cv = Canvas(16, 12)
    cluster(cv, rng, 2 + v % 2, 7 + v, 6, ("B4", "T2", "D2"), 11)
    return cv


def rock(size, v, moss):
    """바위 = 상자 하나 (+ 큰 바위는 옆에 떨어진 작은 바위 하나, 1px 띄움). 윗면 모서리는 큰 계단으로 깎는다.
    15단계 [4]: 작은 바위를 큰 바위 앞에 겹쳐 그려 설명 안 되는 밝은 사각형으로 보이던 것을 고침. 이끼는 윗면 왼쪽 일부만."""
    rng = rng_for("rock8", size, v, moss)
    W, H = {"s": (16, 13), "m": (24, 18), "l": (34, 24)}[size]
    cv = Canvas(W, H)
    w = W - 4 - int(rng.integers(0, 3))
    h = H - 3
    side_rock = size != "s" and v % 2 == 0
    sw, sh = max(5, w // 3), max(5, h // 2)
    if side_rock:
        w -= sw + 1
    th = max(3, round(h * 0.45))
    x = 1 if (side_rock and v == 0) else (sw + 2 if side_rock else 1 + int(rng.integers(0, 2)))
    box(cv, x, 1, w, th, h - th, "S3", "S1", "S0", 1)
    if moss:
        mw = max(4, int(w * rng.uniform(0.45, 0.65)))
        face(cv, x, 1, mw, th, "T3", N_TOP, 2.0)
        face(cv, x + mw, 1 + th // 2, 2, th - th // 2, "T3", N_TOP, 2.0)
    k = max(2, w // 5)
    cv.alpha[1:1 + max(1, th // 3), x:x + k] = False
    cv.alpha[1:1 + max(1, th // 3), x + w - k:x + w + 1] = False
    if side_rock:
        sx = x + w + 2 if v == 0 else 0
        box(cv, sx, H - sh - 1, sw, max(2, sh // 2), sh - max(2, sh // 2), "S3", "S1", "S0", 1)
    return cv


def pebble(v):
    cv = Canvas(10, 6)
    box(cv, 1 + v % 2, 1, 5 + v % 3, 2, 2, "S4", "S2")
    return cv


def leaves(v):
    """낙엽: 2×1 조각 1~2개 (무늬 없음)."""
    cv = Canvas(16, 8)
    face(cv, 2 + v, 3, 3, 1, "M4", N_TOP, 0.2)
    if v % 2 == 0: face(cv, 8 + v, 5, 2, 1, "M3", N_TOP, 0.2)
    return cv


def build():
    n = 0
    for kind in BUSH:
        for v in range(4):
            for c in range(3):
                save(bush(kind, v, c), f"nature/bush_{kind}_{v}_{c}"); n += 1
    for v in range(6): save(grass(v), f"nature/grass_{v}"); n += 1
    for v in range(4): save(tuft(v), f"nature/tuft_{v}"); n += 1
    for c in ("pink", "white", "blue"):
        for v in range(3): save(flower(c, v), f"nature/flower_{c}_{v}"); n += 1
    for v in range(4): save(mushroom(v), f"nature/mushroom_{v}"); n += 1
    for v in range(4): save(glowplant(v), f"nature/glowplant_{v}"); n += 1
    for s in ("s", "m", "l"):
        for v in range(3):
            for m in (0, 1): save(rock(s, v, m), f"nature/rock_{s}_{v}_{m}"); n += 1
    for v in range(4): save(pebble(v), f"nature/pebble_{v}"); n += 1
    for v in range(4): save(leaves(v), f"nature/leaves_{v}"); n += 1
    return n


if __name__ == "__main__":
    print("flora:", build())

"""나무 — 8단계: 깔끔하고 풍성한 직사각형 잎 (기준: docs/reference/trees/tree_target.png + HLD 참고 이미지, docs/ART_STYLE.md 4장).

규칙
- 잎 = 직사각형 6~10개가 빈틈없이 겹친 한 덩어리. 직사각형 하나 = 한 색 (그라데이션·무늬·점·테두리 없음)
- 명암은 직사각형끼리의 색 차이로만: 위·왼쪽 = 밝음(L), 가운데 = 중간(M), 아래·오른쪽 = 어두움(D) (+ 가장 아래 그늘 X)
- 잎 덩어리 = 나무 높이의 60~70%, 폭은 보이는 줄기 길이보다 넓게. 위로 솟은 직사각형 1~2개
- 가지 0~3개: 줄기 위쪽 절반에서만, 수평 2~5px → 직각으로 위로 꺾여 바로 잎 속으로 (굵기 1px)
- 줄기 하나 곧게 (2~4px, 왼쪽 1px 밝게), 윗부분은 잎 속에 가려짐, 밑동 한 단. 그림자용 높이 상자는 tree_shadows.json (10단계: 해 방향·길이에 따라 RectShadow 가 땅에 비춤)
종류: round(둥글고 넓은) / tall(잎이 위로 길쭉) / small(작은 나무), 변형 0~3, 크기 s·m·l, 색 조합 0~5
파일: nature/tree_<kind>_<var>_<s|m|l>_<색>.png (+ _n), 밑동 가운데 = 그림 아래 3px 위
"""
import glob
import json
import os

from lib import N_FRONT, N_TOP, OUT_ROOT, Canvas, face, rng_for, save

KINDS = ["round", "tall", "small"]
SIZES = {"s": 0.62, "m": 0.8, "l": 1.0}
# 색 조합 (밝음 L, 중간 M, 어두움 D, 가장 아래 그늘 X) — 탁한 초록·파랑 계열, 어두운 쪽은 남색·청보라로
COLORS = [
    ("Q0", "Q1", "Q2", "Q9"),      # 0 밝은 연두 초록
    ("G3", "Q2", "G0", "Q9"),      # 1 짙은 숲 초록
    ("G2", "G1", "Q7", "Q8"),      # 2 청록
    ("Q3", "Q4", "G1", "Q8"),      # 3 민트 초록
    ("Q5", "Q6", "Q7", "Q9"),      # 4 푸른 청록
    ("Q6", "Q7", "Q8", "Q9"),      # 5 짙은 남청
]
BARK_LIGHT, BARK = "M4", "M2"
# 종류별 큰 크기 캔버스 · 잎 덩어리 높이 비율 · 잎 폭 비율
SPEC = {"round": dict(W=76, H=80, ch=0.64, cw=0.94), "tall": dict(W=52, H=92, ch=0.70, cw=0.94), "small": dict(W=44, H=46, ch=0.62, cw=0.95)}
TRUNK_W = {"s": 2, "m": 3, "l": 4}
N_MID = (0.0, 0.1, 0.99)


def rects(kind, rng, x0, y0, cw, ch, var):
    """잎 직사각형 목록 [(x, y, w, h, 톤)] — 그리는 순서(어두움 → 중간 → 밝음, 밝은 것이 위에 겹친다).
    톤: 0 밝음 1 중간 2 어두움 3 가장 아래 그늘. 분수 좌표를 덩어리 상자에 맞춘다."""
    j = lambda a=0.05: rng.uniform(-a, a)
    F = []
    # 어두움: 아래 판 + 오른쪽 덩어리 (+ 맨 아래 그늘 한 줄)
    F.append((0.06 + j(), 0.58 + j(0.03), 0.88 + j(), 0.42, 2))
    F.append((0.70 + j(), 0.34 + j(), 0.30, 0.46, 2))
    F.append((0.16 + j(), 0.90, 0.62 + j(), 0.10, 3))
    # 중간: 가운데 큰 판 + 오른쪽 위로 솟은 판
    F.append((0.0, 0.24 + j(0.03), 0.80 + j(), 0.44, 1))
    F.append((0.56 + j(), 0.06 + j(0.03), 0.30, 0.30, 1))
    # 밝음: 왼쪽 위 판 + 위로 솟은 판
    F.append((0.08 + j(), 0.10 + j(0.03), 0.52 + j(), 0.28, 0))
    F.append((0.26 + j(), 0.0, 0.30 + j(), 0.16, 0))
    if kind != "small":                      # 변형: 덧붙는 직사각형 (윤곽을 계단처럼 들쭉날쭉하게)
        if var % 2 == 0: F.append((-0.02, 0.46 + j(), 0.22, 0.30, 1))          # 왼쪽 아래로 불룩 (중간)
        if var in (1, 3): F.append((0.82 + j(0.02), 0.18 + j(), 0.18, 0.22, 1))  # 오른쪽 위 어깨
        if var >= 2: F.append((0.02, 0.18 + j(), 0.18, 0.20, 0))               # 왼쪽 위 어깨 (밝음)
    if kind == "tall":                       # 키 큰 나무: 가운데 한 층 더 (위아래로 두툼하게)
        F.append((0.12 + j(), 0.40 + j(0.03), 0.70, 0.20, 1))
    out = []
    for (fx, fy, fw, fh, t) in F:
        x = x0 + round(fx * cw); y = y0 + round(fy * ch)
        w = max(3, round(fw * cw)); h = max(2, round(fh * ch))
        out.append((x, y, w, h, t))
    order = {3: 0, 2: 1, 1: 2, 0: 3}
    out.sort(key=lambda r: order[r[4]])
    return out


def make(kind, var, size, ci):
    sp = SPEC[kind]
    k = SIZES[size]
    W, H = max(20, round(sp["W"] * k)), max(24, round(sp["H"] * k))
    rng = rng_for("tree9", kind, var, size, ci)
    cv = Canvas(W, H)
    ground = H - 3
    ch = round(H * sp["ch"] * rng.uniform(0.96, 1.04))
    cw = min(W - 2, round(W * sp["cw"]))
    x0 = (W - cw) // 2
    y0 = 0
    cb = y0 + ch                                       # 잎 덩어리 아래 끝
    tw = TRUNK_W[size] if kind != "small" else max(2, TRUNK_W[size] - 1)
    tx = W // 2 - tw // 2 + int(rng.integers(-1, 2))
    # 줄기: 잎 속 (cb - 8) 부터 땅까지 곧게, 왼쪽 1px 밝게 / 밑동 한 단
    face(cv, tx, cb - 8, tw, ground - cb + 9, BARK, N_FRONT, 0.8)
    face(cv, tx, cb - 8, 1, ground - cb + 9, BARK_LIGHT, N_FRONT, 0.9)
    face(cv, tx - 1, ground, tw + 2, 1, BARK, N_FRONT, 0.8)
    face(cv, tx - 1, ground, 1, 1, BARK_LIGHT, N_FRONT, 0.9)
    # 가지 0~3개: 줄기 위쪽 절반에서, 수평 2~5px → 위로 꺾여 잎 속으로
    trunk_vis = ground - cb
    nb = [1, 2, 0, 3][var] if kind != "small" else [0, 1, 0, 1][var]
    sides = [-1, 1, -1] if var % 2 == 0 else [1, -1, 1]
    used = []
    for b in range(nb):
        sd = sides[b]
        y = cb + 1 + int(rng.integers(0, max(1, trunk_vis // 2 - 1)))
        if any(abs(y - u[0]) < 3 and u[1] == sd for u in used): y = min(cb + trunk_vis // 2, y + 3)
        used.append((y, sd))
        L = int(rng.integers(2, 6))
        bx = tx + tw if sd > 0 else tx - L
        face(cv, bx, y, L, 1, BARK, N_FRONT, 0.8)                         # 수평
        ex = bx + L - 1 if sd > 0 else bx
        face(cv, ex, cb - 4, 1, y - cb + 5, BARK, N_FRONT, 0.8)          # 위로 꺾여 잎 속으로
    # 잎 직사각형 (한 직사각형 = 한 색)
    tones = COLORS[ci]
    # 9단계: 잎은 두 톤만 — 밝음(L) → 중간(M), 맨 아래 그늘(X) → 어두움(D). 직사각형 배치·윤곽은 그대로
    TWO_TONE = [1, 1, 2, 2]
    normals = [N_TOP, N_MID, N_FRONT, N_FRONT]
    # 10단계 [7] 그림자용 높이 상자 [x(발밑 가운데 기준), 폭, 아래 높이, 위 높이, 바닥 깊이]: 줄기 + 잎 직사각형마다 하나
    shadow = [[tx - W / 2, tw, 0, ground - cb + 4, 2]]
    for (x, y, w, h, t) in rects(kind, rng, x0, y0, cw, ch, var):
        face(cv, x, y, w, h, tones[TWO_TONE[t]], N_MID, 1.6)   # 10단계: 잎 노멀은 모두 같게 — 면마다 노멀이 달라 광원 근처에서 직사각형 하나하나가 통째로 밝아지던 문제 (명암은 두 톤 색으로만)
        shadow.append([x - W / 2, w, max(0, ground - (y + h)), ground - y, max(3, round(w * 0.3))])
    return cv, shadow


def build(only=None):
    for f in glob.glob(os.path.join(OUT_ROOT, "nature", "tree_*")):        # 옛 나무 그림 지우기
        os.remove(f)
    n = 0
    shadows = {}
    for kind in KINDS:
        for var in range(4):
            for size in SIZES:
                for ci in range(len(COLORS)):
                    name = f"tree_{kind}_{var}_{size}_{ci}"
                    cv, sh = make(kind, var, size, ci)
                    save(cv, f"nature/{name}")
                    shadows[name] = sh
                    n += 1
    json.dump(shadows, open(os.path.join(OUT_ROOT, "nature", "tree_shadows.json"), "w"), separators=(",", ":"))
    return n


if __name__ == "__main__":
    print("trees:", build())

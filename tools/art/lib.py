"""그래픽 생성 공용 도구 (6단계, docs/ART_STYLE.md).

Canvas: 픽셀마다 팔레트 색·불투명·높이를 가진 캔버스. 높이로 노멀맵을 만든다.
형태 도구는 '사람이 그린 것처럼' 비대칭·계단형 가장자리를 만든다:
  rough_blob   : 반지름이 흔들리는 다각형 → 2~3px 계단으로 깎은 가장자리 + 떨어져 나온 점 + 파인 홈
  stroke       : 굵기가 바뀌는 선(줄기·가지), 계단식으로 꺾임
  shade_flat   : 왼쪽 위 빛으로 2~4단계 평평한 색면 (거친 격자에서 계산해 경계도 계단형)
그라데이션·잡음 점묘는 쓰지 않는다.
"""
import math
import os

import numpy as np
from PIL import Image

from palette import ALL, COLORS, MIX

OUT_ROOT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites")
LIGHT = np.array([-0.6, -0.75])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def col(name):
    return np.array(COLORS[name], np.uint8)


def tones(rmp):
    """램프 이름 또는 색 이름 목록 → 색 이름 목록"""
    return MIX[rmp] if isinstance(rmp, str) else list(rmp)


def rng_for(*keys):
    h = 2166136261
    for k in keys:
        for ch in str(k):
            h = (h ^ ord(ch)) * 16777619 & 0xFFFFFFFF
    return np.random.default_rng(h)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), np.uint8)
        self.alpha = np.zeros((h, w), bool)
        self.height = np.zeros((h, w), np.float32)
        self.nrm = np.zeros((h, w, 3), np.float32)      # 면 단위 노멀 (0 이면 높이에서 계산)

    def grid(self):
        yy, xx = np.mgrid[0:self.h, 0:self.w]
        return xx + 0.5, yy + 0.5

    # ---------------- 칠하기 ----------------
    def fill(self, mask, name, height=None):
        mask = mask & True
        self.rgb[mask] = col(name)
        self.alpha[mask] = True
        if height is not None:
            self.height[mask] = height if np.isscalar(height) else height[mask]

    def px(self, x, y, name, h=None):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.rgb[y, x] = col(name)
            self.alpha[y, x] = True
            if h is not None: self.height[y, x] = h

    def erase(self, mask):
        self.alpha[mask] = False

    def paste(self, other, ox, oy):
        h, w = other.h, other.w
        x0, y0 = max(0, ox), max(0, oy)
        x1, y1 = min(self.w, ox + w), min(self.h, oy + h)
        if x1 <= x0 or y1 <= y0: return
        sa = other.alpha[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
        self.rgb[y0:y1, x0:x1][sa] = other.rgb[y0 - oy:y1 - oy, x0 - ox:x1 - ox][sa]
        self.height[y0:y1, x0:x1][sa] = other.height[y0 - oy:y1 - oy, x0 - ox:x1 - ox][sa]
        self.nrm[y0:y1, x0:x1][sa] = other.nrm[y0 - oy:y1 - oy, x0 - ox:x1 - ox][sa]
        self.alpha[y0:y1, x0:x1] |= sa

    def shade_flat(self, mask, rmp, bias=0.0, step=2, base_h=1.0, bulge=6.0, top_light=0.5, rng=None, dither=0.0):
        """왼쪽 위 빛으로 평평한 2~4단계. step 격자에서 계산해 경계가 계단이 된다.
        bias + 면 위쪽일수록 밝게(top_light). 높이(노멀맵)는 가장자리에서의 거리로 볼록하게."""
        names = tones(rmp)
        n = len(names)
        d = distance(mask)
        hgt = np.minimum(d, bulge) / bulge
        gy, gx = np.gradient(blur(hgt, 1))
        lit = -(gx * LIGHT[0] + gy * LIGHT[1]) * 6.0
        ys, xs = np.nonzero(mask)
        if len(ys) == 0: return
        y0, y1 = ys.min(), ys.max() + 1
        rel = np.zeros_like(hgt)
        yy = np.mgrid[0:self.h, 0:self.w][0]
        rel = 1.0 - (yy - y0) / max(1, y1 - y0)        # 위쪽 1 → 아래 0
        v = 0.5 + 0.35 * np.clip(lit, -1, 1) + top_light * (rel - 0.5) + bias + 0.25 * (hgt - 0.5)
        if step > 1:
            v = block_mean(v, step)
        if dither and rng is not None:
            v = v + (rng.random(v.shape) - 0.5) * dither
        idx = np.clip((v * n).astype(int), 0, n - 1)
        for i, nm in enumerate(names):
            m = mask & (idx == i)
            self.rgb[m] = col(nm)
        self.alpha[mask] = True
        self.height[mask] = base_h + hgt[mask]

    def outline_bottom(self, name, mask=None):
        """외곽선 대신: 물체 아래쪽 가장자리 1px 만 한 단계 어둡게 (바닥과 구분)."""
        a = self.alpha if mask is None else mask
        below = np.zeros_like(a)
        below[:-1] = a[:-1] & ~a[1:]
        self.rgb[below] = col(name)

    # ---------------- 저장 ----------------
    def image(self):
        a = (self.alpha * 255).astype(np.uint8)
        return Image.fromarray(np.dstack([self.rgb, a]), "RGBA")

    def normal_image(self):
        h = blur(self.height * self.alpha, 1)
        gy, gx = np.gradient(h)
        nx, ny, nz = -gx * 2.0, -gy * 2.0, np.ones_like(h)
        ln = np.sqrt(nx * nx + ny * ny + nz * nz)
        nx, ny, nz = nx / ln, ny / ln, nz / ln
        # 상자 면 노멀이 있으면 그것을 쓴다 (윗면 = 위, 앞면 = 앞, 옆면 = 오른쪽)
        has = np.abs(self.nrm).sum(2) > 0
        nx = np.where(has, self.nrm[..., 0], nx); ny = np.where(has, self.nrm[..., 1], ny); nz = np.where(has, self.nrm[..., 2], nz)
        # Godot 2D 노멀: R = x, G = 위쪽(y 반전), B = z
        img = np.dstack([(nx * 0.5 + 0.5) * 255, (-ny * 0.5 + 0.5) * 255, (nz * 0.5 + 0.5) * 255, self.alpha * 255]).astype(np.uint8)
        return Image.fromarray(img, "RGBA")


# ---------------- 상자 (7단계 기본 도형) ----------------
N_TOP = (0.0, -0.55, 0.83)      # 화면 위쪽(하늘)을 향함
N_FRONT = (0.0, 0.62, 0.78)     # 보는 쪽(남쪽)
N_SIDE = (0.7, 0.1, 0.7)        # 오른쪽


def outline(cv, name="D1", hgt=0.4):
    """13단계: 8방향 1px 외곽선 (기본 짙은 남색 D1) — 캐릭터·무기를 어떤 배경에서도 또렷하게. 모서리까지 감싸 각지다."""
    a = cv.alpha
    p = np.pad(a, 1)
    g = np.zeros_like(a)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            g |= p[1 + dy:1 + dy + a.shape[0], 1 + dx:1 + dx + a.shape[1]]
    ring = g & ~a
    cv.rgb[ring] = col(name)
    cv.alpha[ring] = True
    cv.height[ring] = hgt
    cv.nrm[ring] = (0.0, 0.62, 0.78)
    return cv


def face(cv, x, y, w, h, name, n, hgt=1.0):
    """평평한 한 색 면 (직사각형) + 면 노멀."""
    x, y, w, h = int(x), int(y), int(w), int(h)
    x0, y0, x1, y1 = max(0, x), max(0, y), min(cv.w, x + w), min(cv.h, y + h)
    if x1 <= x0 or y1 <= y0: return
    cv.rgb[y0:y1, x0:x1] = col(name)
    cv.alpha[y0:y1, x0:x1] = True
    cv.height[y0:y1, x0:x1] = hgt
    cv.nrm[y0:y1, x0:x1] = n


def box(cv, x, y, w, top_h, front_h, top, front, side=None, side_w=0, hgt=1.0):
    """위에서 비스듬히 내려다본 상자 (docs/ART_STYLE.md 1-2): 밝은 윗면 + 어두운 앞면 (+ 오른쪽 옆면).
    x, y = 윗면 왼쪽 위. 면마다 한 색, 무늬 없음. 나중에 그린 상자가 앞(가림)."""
    face(cv, x, y, w, top_h, top, N_TOP, hgt + 1.0)
    face(cv, x, y + top_h, w, front_h, front, N_FRONT, hgt)
    if side and side_w > 0:
        face(cv, x + w, y + 1, side_w, top_h + front_h - 2, side, N_SIDE, hgt + 0.5)


def steps_edge(cv, x, y, w, rng, depth=2, lo=2, hi=6):
    """윗면 위 가장자리를 불규칙한 큰 계단으로 깎는다 (길이 lo~hi, 깊이 0~depth)."""
    sx = x
    for L in runs(rng, w, lo, hi):
        d = int(rng.integers(0, depth + 1))
        if d: cv.alpha[y:y + d, sx:sx + L] = False
        sx += L


# ---------------- 마스크 도구 ----------------
def block_mean(a, step):
    """step×step 블록 평균을 원래 크기로 (경계가 계단이 된다)."""
    h, w = a.shape
    hh, ww = (h + step - 1) // step, (w + step - 1) // step
    p = np.pad(a.astype(np.float32), ((0, hh * step - h), (0, ww * step - w)), mode="edge")
    b = p.reshape(hh, step, ww, step).mean(axis=(1, 3))
    return np.repeat(np.repeat(b, step, 0), step, 1)[:h, :w]


def distance(mask):
    """가장자리까지의 거리(맨해튼 근사, 빠름)."""
    big = 10 ** 6
    d = np.where(mask, big, 0).astype(np.int64)
    h, w = d.shape
    for y in range(1, h): d[y] = np.minimum(d[y], d[y - 1] + 1)
    for y in range(h - 2, -1, -1): d[y] = np.minimum(d[y], d[y + 1] + 1)
    for x in range(1, w): d[:, x] = np.minimum(d[:, x], d[:, x - 1] + 1)
    for x in range(w - 2, -1, -1): d[:, x] = np.minimum(d[:, x], d[:, x + 1] + 1)
    return d.astype(np.float32)


def blur(a, r=1):
    out = a.astype(np.float32)
    for _ in range(r):
        p = np.pad(out, 1, mode="edge")
        out = (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:] + p[1:-1, 1:-1] * 2) / 6.0
    return out


def poly_mask(w, h, pts):
    from PIL import ImageDraw
    img = Image.new("1", (w, h), 0)
    ImageDraw.Draw(img).polygon([(float(x), float(y)) for x, y in pts], fill=1)
    return np.array(img, bool)


def ellipse_mask(w, h, cx, cy, rx, ry):
    yy, xx = np.mgrid[0:h, 0:w]
    return ((xx + 0.5 - cx) / max(rx, 0.1)) ** 2 + ((yy + 0.5 - cy) / max(ry, 0.1)) ** 2 <= 1.0


def rough_blob(w, h, cx, cy, rx, ry, rng, wobble=0.22, n=None, step=2, bite=0.18, scatter=0.04, flat_bottom=0.0):
    """비대칭 덩어리: 반지름이 흔들리는 다각형 → step px 계단 가장자리 → 파인 홈 → 떨어진 점.
    flat_bottom > 0 이면 아래쪽을 납작하게 (덩어리가 땅이나 아래 덩어리에 얹힌 느낌)."""
    n = n or int(10 + (rx + ry) * 0.5)
    ph = rng.random() * math.tau
    pts = []
    for i in range(n):
        a = ph + math.tau * i / n + (rng.random() - 0.5) * (math.tau / n) * 0.6
        rr = 1.0 + (rng.random() - 0.5) * 2 * wobble
        rr *= 1.0 + 0.12 * math.sin(a * 2 + ph)               # 한쪽이 더 부풀게 (비대칭)
        sy = ry * (1.0 - flat_bottom * 0.5) if math.sin(a) > 0 else ry
        pts.append((cx + math.cos(a) * rx * rr, cy + math.sin(a) * sy * rr))
    m = poly_mask(w, h, pts)
    m = stepify(m, step, rng)
    if bite > 0:
        m = bite_edges(m, rng, bite, step)
    if scatter > 0:
        m = scatter_edge(m, rng, scatter)
    return m


def stepify(mask, step, rng):
    """가장자리를 step px 블록 단위로 깎고 붙인다 (매끈한 곡선 → 계단). 블록마다 기준을 흔들어 고르지 않게."""
    if step <= 1: return mask
    h, w = mask.shape
    hh, ww = (h + step - 1) // step, (w + step - 1) // step
    pad = np.zeros((hh * step, ww * step), bool)
    pad[:h, :w] = mask
    blk = pad.reshape(hh, step, ww, step).mean(axis=(1, 3))
    thr = 0.5 + (rng.random(blk.shape) - 0.5) * 0.5
    b = blk > thr
    up = np.repeat(np.repeat(b, step, 0), step, 1)[:h, :w]
    # 원래 모양 안쪽은 지키고 가장자리만 블록 모양으로
    core = distance(mask) > step
    return up | core


def bite_edges(mask, rng, amount, step):
    """가장자리에 몇 군데 파인 홈 (깨물린 자국)."""
    h, w = mask.shape
    d = distance(mask)
    edge = np.argwhere((d > 0) & (d <= 2))
    if len(edge) == 0: return mask
    m = mask.copy()
    for _ in range(max(1, int(len(edge) * amount / 30))):
        y, x = edge[rng.integers(0, len(edge))]
        r = rng.integers(step, step * 2 + 1)
        m &= ~ellipse_mask(w, h, x + 0.5, y + 0.5, r, r * 0.8)
    return m


def scatter_edge(mask, rng, amount):
    """가장자리 바깥에 떨어져 나온 1~2px 점, 안쪽 구멍 몇 개."""
    h, w = mask.shape
    m = mask.copy()
    out = ~mask & (blur(mask.astype(np.float32), 2) > 0.08)
    ys, xs = np.nonzero(out)
    if len(ys):
        k = rng.random(len(ys)) < amount
        m[ys[k], xs[k]] = True
    inner = mask & (distance(mask) == 1)
    ys, xs = np.nonzero(inner)
    if len(ys):
        k = rng.random(len(ys)) < amount * 0.6
        m[ys[k], xs[k]] = False
    return m


def stroke(w, h, pts, widths, step_jitter=0.0, rng=None):
    """굵기가 바뀌는 선 (점 목록과 같은 길이의 굵기 목록). 줄기·가지."""
    m = np.zeros((h, w), bool)
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        w0, w1 = widths[i], widths[i + 1]
        L = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
        for s in range(L + 1):
            t = s / L
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            r = (w0 + (w1 - w0) * t) / 2
            if r < 0.75:
                xi, yi = int(x), int(y)
                if 0 <= xi < w and 0 <= yi < h: m[yi, xi] = True
            else:
                x0i, x1i = int(math.floor(x - r)), int(math.ceil(x + r))
                y0i, y1i = int(math.floor(y - r)), int(math.ceil(y + r))
                for yy in range(max(0, y0i), min(h, y1i + 1)):
                    for xx in range(max(0, x0i), min(w, x1i + 1)):
                        if (xx + 0.5 - x) ** 2 + (yy + 0.5 - y) ** 2 <= r * r + 0.25:
                            m[yy, xx] = True
    return m


# ---------------- 저장 ----------------
def check_palette(img, name):
    arr = np.array(img)
    vis = arr[..., 3] > 0
    cols = {tuple(int(v) for v in p) for p in arr[vis][:, :3]}
    bad = cols - ALL
    if bad:
        raise ValueError(f"{name}: 팔레트 밖의 색 {list(bad)[:5]}")


def save(canvas_or_img, rel, normal=None, with_normal=True):
    path = os.path.join(OUT_ROOT, rel + ".png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if isinstance(canvas_or_img, Canvas):
        if not rel.startswith(("tiles/", "weapons_rest/")): destair(canvas_or_img)      # 14단계 [7]: 쉬는 자세 무기는 1:1 대각선 예외      # 원칙 0: 긴 1px 대각 계단 → 2px 계단
        img = canvas_or_img.image()
        nimg = canvas_or_img.normal_image() if with_normal else None
    else:
        img, nimg = canvas_or_img, normal
    check_palette(img, rel)
    img.save(path)
    npath = os.path.join(OUT_ROOT, rel + "_n.png")
    if nimg is not None:
        nimg.save(npath)
    elif os.path.exists(npath):
        os.remove(npath)
    return path


def sheet(frames_rows, fw, fh):
    """frames_rows[줄][칸] = Canvas → (그림, 노멀)"""
    rows = len(frames_rows)
    cols = max(len(r) for r in frames_rows)
    img = Image.new("RGBA", (cols * fw, rows * fh), (0, 0, 0, 0))
    nimg = Image.new("RGBA", (cols * fw, rows * fh), (0, 0, 0, 0))
    for r, row in enumerate(frames_rows):
        for ci, cv in enumerate(row):
            img.paste(cv.image(), (ci * fw, r * fh))
            nimg.paste(cv.normal_image(), (ci * fw, r * fh))
    return img, nimg


def preview(paths, out, scale=3, bg=(26, 29, 58), width=1400, label=False):
    """확인용 모음 그림 (여러 PNG 를 한 장에)."""
    ims = [Image.open(p).convert("RGBA") for p in paths]
    x = y = 6
    rowh = 0
    pos = []
    for im in ims:
        w, h = im.size[0] * scale, im.size[1] * scale
        if x + w > width:
            x = 6; y += rowh + 6; rowh = 0
        pos.append((x, y)); x += w + 6; rowh = max(rowh, h)
    sh = Image.new("RGBA", (width, y + rowh + 6), bg + (255,))
    for im, p in zip(ims, pos):
        sh.alpha_composite(im.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST), p)
    sh.save(out)
    return len(ims)


# ================================================================ 원칙 0: 직선과 직각 도구
# 모든 모양은 이 함수들로 만든다. 원·타원·베지어로 모양을 만들지 않는다.

def runs(rng, total, lo=2, hi=6):
    """total 을 길이 lo~hi 의 구간들로 나눈다 (마지막 구간은 남은 길이, 단 lo 이상이 되게 앞 구간에 붙임)."""
    out = []
    left = total
    while left > 0:
        L = int(rng.integers(lo, hi + 1))
        if left - L < lo and left - L != 0:
            L = left if left <= hi + lo else L
        L = min(L, left)
        out.append(L)
        left -= L
    return out


def profile(rng, n, base, amp, lo=2, hi=6, shape="dome", jitter=0.25):
    """길이 n 의 계단 높이 목록. 구간(run)마다 높이가 같고(수평선), 구간 사이는 수직 단.
    shape: dome(가운데 높음) / flat / slope_l / slope_r. 높이는 정수."""
    vals = []
    x = 0
    for L in runs(rng, n, lo, hi):
        t = (x + L / 2) / max(1, n)
        if shape == "dome": f = math.sin(math.pi * t) ** 0.7
        elif shape == "slope_l": f = 1.0 - t
        elif shape == "slope_r": f = t
        else: f = 1.0
        h = int(round(base + amp * f + (rng.random() - 0.5) * 2 * jitter * amp))
        vals += [h] * L
        x += L
    return vals[:n]


def ortho_blob(w, h, x0, y0, x1, y1, rng, lo=2, hi=6, top_amp=None, bot_amp=None, jitter=0.25, tips=0.0, notches=0.0, flat_bottom=0.5):
    """직각 계단 윤곽 덩어리. 사각형 (x0,y0)-(x1,y1) 안에서 열마다 위·아래 높이를 계단 함수로 정한다.
    위쪽은 둥근 지붕처럼(가운데 높게) 계단, 아래쪽은 더 평평하게. 왼·오른쪽 끝도 구간 단위라 수직 단이 된다.
    tips: 가장자리에 튀어나온 작은 직사각형 잎끝 비율, notches: 파인 직사각형 홈 비율."""
    x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
    W = max(2, x1 - x0)
    H = max(2, y1 - y0)
    top_amp = H * 0.45 if top_amp is None else top_amp
    bot_amp = H * 0.45 * (1 - flat_bottom) if bot_amp is None else bot_amp
    mid = y0 + H * 0.55
    top = profile(rng, W, 0, top_amp, lo, hi, "dome", jitter)
    bot = profile(rng, W, 0, bot_amp, lo, hi, "dome", jitter)
    m = np.zeros((h, w), bool)
    for i in range(W):
        x = x0 + i
        if not (0 <= x < w): continue
        a = int(round(mid - (H * 0.55 - top_amp) - top[i]))
        b = int(round(mid + (H * 0.45 - bot_amp) + bot[i]))
        a = max(0, min(h - 1, a)); b = max(0, min(h - 1, b))
        if b > a: m[a:b, x] = True
    if notches > 0: m = notch(m, rng, notches)
    if tips > 0: m = add_tips(m, rng, tips)
    return clean_zigzag(m)


def add_tips(mask, rng, amount):
    """가장자리에 수평·수직으로 튀어나온 작은 직사각형 (1×2, 2×1, 2×2, 1×3)."""
    h, w = mask.shape
    m = mask.copy()
    p = np.pad(mask, 1)
    edge_up = mask & ~p[:-2, 1:-1]
    edge_side = mask & (~p[1:-1, :-2] | ~p[1:-1, 2:])
    for edge, horiz in ((edge_up, False), (edge_side, True)):
        ys, xs = np.nonzero(edge)
        for j in rng.permutation(len(ys))[: int(len(ys) * amount)]:
            y, x = ys[j], xs[j]
            tw, th = [(1, 2), (2, 1), (2, 2), (1, 3), (2, 3)][rng.integers(0, 5)]
            if horiz:
                dx = -tw if (x > 0 and not mask[y, x - 1]) else 1
                m[max(0, y):min(h, y + th), max(0, x + dx):min(w, x + dx + tw)] = True
            else:
                m[max(0, y - th):y, max(0, x):min(w, x + tw)] = True
    return m


def notch(mask, rng, amount):
    """가장자리를 파는 직사각형 홈."""
    h, w = mask.shape
    m = mask.copy()
    p = np.pad(mask, 1)
    edge = mask & (~p[:-2, 1:-1] | ~p[2:, 1:-1] | ~p[1:-1, :-2] | ~p[1:-1, 2:])
    ys, xs = np.nonzero(edge)
    for j in rng.permutation(len(ys))[: max(0, int(len(ys) * amount / 6))]:
        y, x = ys[j], xs[j]
        nw, nh = int(rng.integers(2, 4)), int(rng.integers(1, 3))
        m[max(0, y - nh // 2):min(h, y + nh), max(0, x - nw // 2):min(w, x + nw)] = False
    return m


def clean_zigzag(mask, passes=2):
    """1px 짜리 계단 대각선(가로 1 → 세로 1 반복)과 외톨이 점을 없앤다.
    대각으로만 이어진 픽셀(가로·세로 이웃이 없는 칸)을 지우고, 한 칸짜리 구멍·톱니를 메운다."""
    m = mask.copy()
    for _ in range(passes):
        p = np.pad(m, 1)
        n4 = p[:-2, 1:-1].astype(int) + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]
        m = m & (n4 >= 1)                       # 외톨이 점
        p = np.pad(m, 1)
        n4 = p[:-2, 1:-1].astype(int) + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]
        m = m | (~m & (n4 >= 3))                # 한 칸짜리 홈 메우기
    return m


def destair(cv, min_run=2, passes=4):
    """원칙 0 마무리 (save 가 자동으로 부름): 1px 대각 계단이 min_run 번 넘게 이어진 곳에서
    안쪽 모서리(2×2 창에 3칸 찬 곳)를 한 칸 걸러 채워 2px 계단으로 바꾼다. 채운 칸 색·높이는 가로·세로 이웃에서 가져온다."""
    for _ in range(passes):
        a = cv.alpha.astype(np.int8)
        s = a[:-1, :-1] + a[1:, :-1] + a[:-1, 1:] + a[1:, 1:]
        c = (s == 1) | (s == 3)
        h, w = c.shape
        changed = False
        for dirx in (1, -1):
            run = np.zeros((h, w), np.int32)
            xs = range(w) if dirx == 1 else range(w - 1, -1, -1)
            for y in range(h):
                for x in xs:
                    if not c[y, x]: continue
                    px = x - dirx
                    run[y, x] = run[y - 1, px] + 1 if (y > 0 and 0 <= px < w) else 1
            # 막대 끝이 1px 씩 차례로 낮아지는 계단: 바깥 모서리(1칸만 찬 창)의 끝 픽셀을 한 칸 걸러 지운다
            ty, tx = np.nonzero((run >= min_run) & (run % 2 == 0) & (s == 1))
            for y, x in zip(ty, tx):
                win = cv.alpha[y:y + 2, x:x + 2]
                on = np.argwhere(win)
                if len(on) != 1: continue
                py_, px_ = y + on[0][0], x + on[0][1]
                n4 = sum(1 for (dy, dx) in ((0, 1), (0, -1), (1, 0), (-1, 0))
                         if 0 <= py_ + dy < cv.h and 0 <= px_ + dx < cv.w and cv.alpha[py_ + dy, px_ + dx])
                if n4 == 1: cv.alpha[py_, px_] = False; changed = True
            ys, xs2 = np.nonzero((run >= min_run) & (run % 2 == 1) & (s == 3))
            for y, x in zip(ys, xs2):
                win = cv.alpha[y:y + 2, x:x + 2]
                hole = np.argwhere(~win)
                if len(hole) != 1: continue
                hy, hx = y + hole[0][0], x + hole[0][1]
                for (dy, dx) in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                    ny, nx = hy + dy, hx + dx
                    if 0 <= ny < cv.h and 0 <= nx < cv.w and cv.alpha[ny, nx]:
                        cv.rgb[hy, hx] = cv.rgb[ny, nx]; cv.height[hy, hx] = cv.height[ny, nx]; cv.nrm[hy, hx] = cv.nrm[ny, nx]
                        cv.alpha[hy, hx] = True; changed = True
                        break
        if not changed: break
    return cv


def zigzag_score(mask):
    """1px 지그재그(대각선처럼 보이는 윤곽) 정도: 가장자리 중 '대각 계단 모서리'의 비율 (자동 점검용).
    2×2 칸에서 대각 두 칸만 같은 상태(체커)이거나, 한 칸 가로·한 칸 세로로 꺾이는 모서리가 연속되면 센다."""
    a = mask.astype(np.int8)
    # 가장자리 모서리 수 (2×2 창에서 상태가 섞인 곳)
    s = a[:-1, :-1] + a[1:, :-1] + a[:-1, 1:] + a[1:, 1:]
    corner = (s == 1) | (s == 3)
    # 연속 계단: 모서리가 대각으로 이어짐 (x+1, y+1) 또는 (x+1, y-1)
    c = corner.astype(np.int8)
    diag = (c[:-1, :-1] & c[1:, 1:]) | (c[1:, :-1] & c[:-1, 1:])
    edges = max(1, int(corner.sum()))
    return float(diag.sum()) / edges


def ortho_path(points, rng, first_horizontal=None):
    """점들을 ㄱ·ㄴ 자로 잇는 수평·수직 구간 목록 [(x0,y0,x1,y1), ...]."""
    segs = []
    for i in range(len(points) - 1):
        (ax, ay), (bx, by) = points[i], points[i + 1]
        ax, ay, bx, by = int(round(ax)), int(round(ay)), int(round(bx)), int(round(by))
        hfirst = (rng.random() < 0.5) if first_horizontal is None else first_horizontal
        if hfirst:
            segs += [(ax, ay, bx, ay), (bx, ay, bx, by)]
        else:
            segs += [(ax, ay, ax, by), (ax, by, bx, by)]
    return [s for s in segs if (s[0], s[1]) != (s[2], s[3])]


def rect_stroke(w, h, segs, width):
    """수평·수직 구간들을 굵기 width 의 직사각형으로 칠한 마스크. width 는 정수 또는 구간별 목록."""
    m = np.zeros((h, w), bool)
    for i, (x0, y0, x1, y1) in enumerate(segs):
        ww = int(width[i] if hasattr(width, "__len__") else width)
        ww = max(1, ww)
        lo = -(ww // 2)
        hi = lo + ww
        if y0 == y1:
            xa, xb = min(x0, x1), max(x0, x1)
            m[max(0, y0 + lo):min(h, y0 + hi), max(0, xa + lo):min(w, xb + hi)] = True
        else:
            ya, yb = min(y0, y1), max(y0, y1)
            m[max(0, ya + lo):min(h, yb + hi), max(0, x0 + lo):min(w, x0 + hi)] = True
    return m


def band_tones(mask, n, rng, lo=3, hi=8, top_frac=0.3, bot_frac=0.3, jitter=1.5):
    """덩어리 안을 수평 경계로 나눈 명암 인덱스 (0 = 가장 어두움 … n-1 = 가장 밝음).
    경계 높이는 열 구간마다 정수로 달라 계단이 되고, 구간 길이는 lo~hi 로 불규칙."""
    h, w = mask.shape
    idx = np.zeros((h, w), np.int8)
    ys, xs = np.nonzero(mask)
    if len(ys) == 0: return idx
    x0, x1 = xs.min(), xs.max() + 1
    # 열마다 덩어리의 위·아래
    tops = np.full(w, h, int); bots = np.full(w, -1, int)
    for x in range(x0, x1):
        col_ = np.nonzero(mask[:, x])[0]
        if len(col_): tops[x], bots[x] = col_.min(), col_.max()
    # 경계 (n-1 개): 위에서 아래로 갈수록 어두움
    cuts = []
    for k in range(n - 1):
        frac = top_frac + (1 - top_frac - bot_frac) * k / max(1, n - 2) if n > 2 else 0.45
        cut = np.zeros(w, int)
        x = x0
        for L in runs(rng, x1 - x0, lo, hi):
            off = int(round((rng.random() - 0.5) * 2 * jitter))
            for xx in range(x, x + L):
                hgt = bots[xx] - tops[xx]
                cut[xx] = tops[xx] + int(round(hgt * frac)) + off
            x += L
        cuts.append(cut)
    yy = np.mgrid[0:h, 0:w][0]
    lvl = np.full((h, w), n - 1, np.int8)
    for k, cut in enumerate(cuts):
        lvl[yy > cut[None, :]] = n - 2 - k
    idx[mask] = lvl[mask]
    return idx


def paint_index(cv, mask, idx, names, height=None):
    for i, nm in enumerate(names):
        m = mask & (idx == i)
        cv.rgb[m] = col(nm)
    cv.alpha[mask] = True
    if height is not None:
        cv.height[mask] = height if np.isscalar(height) else height[mask]

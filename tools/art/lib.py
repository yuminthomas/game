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
        # Godot 2D 노멀: R = x, G = 위쪽(y 반전), B = z
        img = np.dstack([(nx * 0.5 + 0.5) * 255, (-ny * 0.5 + 0.5) * 255, (nz * 0.5 + 0.5) * 255, self.alpha * 255]).astype(np.uint8)
        return Image.fromarray(img, "RGBA")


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

"""도트 생성 공용 도구.

Sprite: 팔레트 색과 법선(노멀)을 픽셀마다 같이 들고 있는 캔버스.
blob(mask, ramp): 마스크 모양을 '가장자리에서의 거리'로 높이를 만들고, 그 법선과 왼쪽 위 빛의 내적으로
램프 색을 고른다. 그래서 가운데만 밝은 필로 셰이딩이 아니라 왼쪽 위가 밝고 오른쪽 아래가 어둡다.
같은 법선으로 노멀맵도 만든다.
"""
import math
import os
import random

import numpy as np
from PIL import Image

from palette import ALL, COLORS, OUTLINE, ramp

LIGHT = np.array([-0.55, -0.7, 0.62])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
OUT_ROOT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites")


def c(name):
    return COLORS[name]


class Sprite:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), np.uint8)
        self.alpha = np.zeros((h, w), bool)
        self.n = np.zeros((h, w, 3), np.float32)
        self.n[..., 2] = 1.0

    # ---------- 마스크 도형 ----------
    def grid(self):
        yy, xx = np.mgrid[0:self.h, 0:self.w]
        return xx + 0.5, yy + 0.5

    def ellipse(self, cx, cy, rx, ry):
        x, y = self.grid()
        return ((x - cx) / max(rx, 0.1)) ** 2 + ((y - cy) / max(ry, 0.1)) ** 2 <= 1.0

    def rect(self, x0, y0, w, h):
        m = np.zeros((self.h, self.w), bool)
        x0, y0 = int(round(x0)), int(round(y0))
        m[max(0, y0):max(0, y0 + int(h)), max(0, x0):max(0, x0 + int(w))] = True
        return m

    def poly(self, pts):
        from PIL import ImageDraw
        im = Image.new("1", (self.w, self.h), 0)
        ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=1)
        return np.array(im, bool)

    def line_mask(self, pts, width=1):
        from PIL import ImageDraw
        im = Image.new("1", (self.w, self.h), 0)
        ImageDraw.Draw(im).line([tuple(p) for p in pts], fill=1, width=width)
        return np.array(im, bool)

    # ---------- 칠하기 ----------
    def flat(self, mask, color, normal=(0.0, 0.0, 1.0)):
        col = color if isinstance(color, tuple) else c(color)
        self.rgb[mask] = col
        self.alpha[mask] = True
        self.n[mask] = normal

    def blob(self, mask, rmp, bias=0.0, height=1.0, levels=None, noise=0.0, seed=0, flat_top=False):
        """마스크를 입체로 셰이딩. bias 가 클수록 전체가 밝다. noise 는 잎·돌 질감용 (색 단계 흔들림)."""
        if not mask.any():
            return
        cols = ramp(rmp) if isinstance(rmp, str) else [COLORS[x] if isinstance(x, str) else x for x in rmp]
        d = distance(mask)
        hmap = np.sqrt(np.clip(d, 0, None)) * height
        hmap = blur(blur(hmap)) * mask + hmap * 0.0
        if flat_top:
            hmap = np.minimum(hmap, 1.5 * height)
        gy, gx = np.gradient(hmap)
        nx, ny = -gx, -gy
        nz = np.ones_like(nx) * 0.9
        ln = np.sqrt(nx * nx + ny * ny + nz * nz)
        nx, ny, nz = nx / ln, ny / ln, nz / ln
        lit = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
        if noise > 0:
            rng = np.random.default_rng(seed)
            lit = lit + rng.normal(0, noise, lit.shape)
        k = len(cols) if levels is None else levels
        t = np.clip((lit + 0.05 + bias), 0, 1)
        idx = np.clip((t * k).astype(int), 0, len(cols) - 1)
        for i, col in enumerate(cols):
            m = mask & (idx == i)
            self.rgb[m] = col
        self.alpha[mask] = True
        self.n[mask, 0] = nx[mask]
        self.n[mask, 1] = ny[mask]
        self.n[mask, 2] = nz[mask]

    def outline(self, color=None, inner_bottom=False):
        """바깥쪽 외곽선 (순수 검정이 아닌 어두운 색)."""
        col = OUTLINE if color is None else (color if isinstance(color, tuple) else c(color))
        a = self.alpha
        nb = np.zeros_like(a)
        nb[1:, :] |= a[:-1, :]
        nb[:-1, :] |= a[1:, :]
        nb[:, 1:] |= a[:, :-1]
        nb[:, :-1] |= a[:, 1:]
        edge = nb & ~a
        self.rgb[edge] = col
        self.alpha[edge] = True
        self.n[edge] = (0, 0, 1)

    def paste(self, other, ox, oy, flip=False):
        src_rgb, src_a, src_n = other.rgb, other.alpha, other.n.copy()
        if flip:
            src_rgb, src_a, src_n = src_rgb[:, ::-1], src_a[:, ::-1], src_n[:, ::-1].copy()
            src_n[..., 0] *= -1
        h, w = src_a.shape
        x0, y0 = max(0, ox), max(0, oy)
        x1, y1 = min(self.w, ox + w), min(self.h, oy + h)
        if x1 <= x0 or y1 <= y0:
            return
        sx, sy = x0 - ox, y0 - oy
        m = src_a[sy:sy + y1 - y0, sx:sx + x1 - x0]
        region = (slice(y0, y1), slice(x0, x1))
        self.rgb[region][m] = src_rgb[sy:sy + y1 - y0, sx:sx + x1 - x0][m]
        self.n[region][m] = src_n[sy:sy + y1 - y0, sx:sx + x1 - x0][m]
        self.alpha[region] |= m

    def pixel(self, x, y, color):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.rgb[y, x] = c(color) if isinstance(color, str) else color
            self.alpha[y, x] = True

    def erase(self, mask):
        self.alpha[mask] = False

    # ---------- 저장 ----------
    def image(self):
        a = (self.alpha * 255).astype(np.uint8)
        return Image.fromarray(np.dstack([self.rgb, a]), "RGBA")

    def normal_image(self):
        n = self.n
        r = ((n[..., 0] * 0.5 + 0.5) * 255).astype(np.uint8)
        g = ((-n[..., 1] * 0.5 + 0.5) * 255).astype(np.uint8)   # Godot: 초록 = 위쪽
        b = ((n[..., 2] * 0.5 + 0.5) * 255).astype(np.uint8)
        a = (self.alpha * 255).astype(np.uint8)
        return Image.fromarray(np.dstack([r, g, b, a]), "RGBA")


def check_palette(img, name):
    arr = np.array(img)
    vis = arr[..., 3] > 0
    cols = {tuple(p) for p in arr[vis][:, :3]}
    bad = cols - ALL
    if bad:
        raise ValueError(f"{name}: 팔레트 밖의 색 {list(bad)[:5]}")


def save(sprite_or_img, rel, normal=None, with_normal=True):
    """assets/sprites/<rel>.png 과 _n.png 저장. 팔레트 검사. with_normal=False 면 노멀맵 없음 (UI 아이콘: 광원을 받지 않음)."""
    path = os.path.join(OUT_ROOT, rel + ".png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if isinstance(sprite_or_img, Sprite):
        img, nimg = sprite_or_img.image(), (sprite_or_img.normal_image() if with_normal else None)
    else:
        img, nimg = sprite_or_img, normal
    check_palette(img, rel)
    img.save(path)
    if nimg is not None:
        nimg.save(os.path.join(OUT_ROOT, rel + "_n.png"))
    return path


def sheet(frames_rows, fw, fh):
    """frames_rows[row][col] = Sprite → (이미지, 노멀) 한 장."""
    rows = len(frames_rows)
    cols = max(len(r) for r in frames_rows)
    img = Image.new("RGBA", (cols * fw, rows * fh), (0, 0, 0, 0))
    nimg = Image.new("RGBA", (cols * fw, rows * fh), (0, 0, 0, 0))
    for r, row in enumerate(frames_rows):
        for ci, sp in enumerate(row):
            img.paste(sp.image(), (ci * fw, r * fh))
            nimg.paste(sp.normal_image(), (ci * fw, r * fh))
    return img, nimg


def blur(a):
    """3×3 상자 흐림 (침식 거리의 계단 무늬를 없애 셰이딩 줄무늬를 막는다)."""
    p = np.pad(a, 1, mode="edge")
    return (p[:-2, :-2] + p[:-2, 1:-1] + p[:-2, 2:] + p[1:-1, :-2] + p[1:-1, 1:-1] + p[1:-1, 2:] + p[2:, :-2] + p[2:, 1:-1] + p[2:, 2:]) / 9.0


def distance(mask):
    """마스크 안쪽 픽셀의 '가장자리까지 거리' (침식 반복, 벡터 연산)."""
    d = np.zeros(mask.shape, np.float32)
    cur = mask.copy()
    step = 0
    while cur.any() and step < 40:
        step += 1
        d[cur] = step
        e = cur.copy()
        e[1:, :] &= cur[:-1, :]
        e[:-1, :] &= cur[1:, :]
        e[:, 1:] &= cur[:, :-1]
        e[:, :-1] &= cur[:, 1:]
        e[0, :] = False; e[-1, :] = False; e[:, 0] = False; e[:, -1] = False
        cur = e
    return d


def jag(mask, rng, amount=0.35):
    """가장자리를 톱니처럼 들쭉날쭉하게 (바깥 픽셀 일부를 깎거나 붙임)."""
    a = mask
    nb = np.zeros_like(a)
    nb[1:, :] |= a[:-1, :]; nb[:-1, :] |= a[1:, :]; nb[:, 1:] |= a[:, :-1]; nb[:, :-1] |= a[:, 1:]
    edge_out = nb & ~a
    inner = a.copy()
    inner[1:, :] &= a[:-1, :]; inner[:-1, :] &= a[1:, :]; inner[:, 1:] &= a[:, :-1]; inner[:, :-1] &= a[:, 1:]
    edge_in = a & ~inner
    r = rng.random(a.shape)
    out = a.copy()
    out[edge_in & (r < amount)] = False
    out[edge_out & (r < amount * 0.6)] = True
    return out


def seeded(*keys):
    s = 0
    for k in keys:
        for ch in str(k):
            s = (s * 131 + ord(ch)) % (2 ** 32)
    return np.random.default_rng(s), random.Random(s)

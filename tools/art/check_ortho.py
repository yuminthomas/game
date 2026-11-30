"""원칙 0 자동 점검: 모든 스프라이트의 윤곽에서 1px 지그재그(대각선)·곡선 같은 계단을 찾는다.
python3 tools/art/check_ortho.py [--md docs/ORTHO_CHECK.md]

두 가지 수치 (알파 마스크 기준, 노멀맵 제외):
  score : lib.zigzag_score — 가장자리 모서리 중 대각으로 이어진 모서리 비율 (타원 ≈0.30, 직교 덩어리 ≈0.08)
  run   : 가장 긴 '1px 계단' 길이 — 한 칸 가로·한 칸 세로로 꺾이는 모서리가 대각으로 몇 번 이어지는가
걸림 기준 (decided): run ≥ 4 (4번 이상 이어진 1px 대각 계단) 또는 (score ≥ 0.25 이고 그림 면적 ≥ 600px).
작은 그림(아이콘·무기·꽃)은 1px 홈 하나도 모서리 비율을 크게 올려 score 가 뜻이 없어 run 만 본다.
"""
import glob
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from lib import zigzag_score  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
RUN_MAX = 4
SCORE_MAX = 0.25
AREA_MIN = 600


def longest_run(mask):
    a = mask.astype(np.int8)
    s = a[:-1, :-1] + a[1:, :-1] + a[:-1, 1:] + a[1:, 1:]
    c = (s == 1) | (s == 3)
    h, w = c.shape
    best = 0
    for dirx in (1, -1):
        run = np.zeros_like(c, dtype=np.int32)
        xs = range(w) if dirx == 1 else range(w - 1, -1, -1)
        for y in range(h):
            for x in xs:
                if not c[y, x]: continue
                px, py = x - dirx, y - 1
                run[y, x] = (run[py, px] + 1) if (0 <= px < w and py >= 0) else 1
        best = max(best, int(run.max()) if run.size else 0)
    return best


def frames(path, im):
    """시트는 프레임별로 (player 48, enemies 32), 나머지는 통째로."""
    a = np.array(im.convert("RGBA"))[..., 3] > 0
    rel = os.path.relpath(path, os.path.join(ROOT, "assets", "sprites"))
    fw = 48 if rel.startswith("player") else (32 if rel.startswith("enemies") else 0)
    if fw == 0 or a.shape[1] <= fw: return [a]
    out = []
    for y in range(0, a.shape[0], fw):
        for x in range(0, a.shape[1], fw):
            f = a[y:y + fw, x:x + fw]
            if f.any(): out.append(f)
    return out


def check(dirs=("nature", "props", "player", "enemies", "weapons", "icons", "skills", "ui", "tiles")):
    hits, total = [], 0
    for d in dirs:
        for p in sorted(glob.glob(os.path.join(ROOT, "assets", "sprites", d, "*.png"))):
            if p.endswith("_n.png"): continue
            total += 1
            im = Image.open(p)
            worst_run, worst_score = 0, 0.0
            for m in frames(p, im):
                if m.sum() < 12: continue
                worst_run = max(worst_run, longest_run(m))
                if m.sum() >= AREA_MIN: worst_score = max(worst_score, zigzag_score(m))
            if worst_run >= RUN_MAX or worst_score >= SCORE_MAX:
                hits.append((os.path.relpath(p, ROOT), worst_run, round(worst_score, 3)))
    return total, hits


if __name__ == "__main__":
    total, hits = check()
    print(f"검사 {total}장, 걸림 {len(hits)}장 (run ≥ {RUN_MAX} 또는 면적 {AREA_MIN}px 이상에서 score ≥ {SCORE_MAX})")
    groups = {}
    for (p, r, s) in hits:
        k = os.path.basename(p).split("_")[0]
        groups.setdefault(os.path.dirname(p).split("/")[-1] + "/" + k, []).append((p, r, s))
    for k, v in sorted(groups.items(), key=lambda kv: -len(kv[1])):
        print(f"  {k}: {len(v)}장, 최대 run {max(x[1] for x in v)}, 최대 score {max(x[2] for x in v)}  예: {v[0][0]}")
    if "--md" in sys.argv:
        out = sys.argv[sys.argv.index("--md") + 1]
        with open(os.path.join(ROOT, out), "w", encoding="utf-8") as f:
            f.write(f"# 원칙 0 자동 점검 결과\n\n`python3 tools/art/check_ortho.py` — 검사 {total}장, 걸림 {len(hits)}장 (run ≥ {RUN_MAX} 또는 면적 {AREA_MIN}px 이상에서 score ≥ {SCORE_MAX})\n\n")
            f.write("| 파일 | 최장 1px 계단 | 지그재그 비율 |\n|---|---|---|\n")
            for (p, r, s) in hits: f.write(f"| `{p}` | {r} | {s} |\n")

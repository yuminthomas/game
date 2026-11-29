"""효과음·환경음 층 합성 (외부 음원 없이, 프로젝트 자체 제작 = CC0 로 취급): python3 tools/audio/make_sfx.py
환경음 층(반복): 새소리(낮), 귀뚜라미(밤), 비, 바람, 시냇물, 풍차 삐걱임, 크로놀리스 울림, 불 타닥임
발소리(한 번): 흙·풀·돌·물 × 3 변형
UI: 마우스 올림, 누름, 창 열기·닫기, 쿨타임 끝 반짝, 레벨업, 아이템 획득
22050Hz 모노 16비트, 반복음은 끝을 시작에 섞어 이음매가 없다. 시드 고정."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from make_audio import SR, loopify, place, write  # noqa: E402

rng = np.random.default_rng(11)


def lp(x, cutoff):
    """1차 저역 통과 (벡터화: 블록 단위 재귀 대신 지수 이동 평균을 FFT 로 근사)."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    h = 1 / np.sqrt(1 + (f / cutoff) ** 2)
    return np.fft.irfft(np.fft.rfft(x) * h, n)


def hp(x, cutoff):
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    h = (f / cutoff) / np.sqrt(1 + (f / cutoff) ** 2)
    return np.fft.irfft(np.fft.rfft(x) * h, n)


def bp(x, lo, hi):
    return lp(hp(x, lo), hi)


def env(n, a=0.005, d=0.1):
    t = np.arange(n) / SR
    return (1 - np.exp(-t / max(a, 1e-4))) * np.exp(-t / d)


def t_(dur):
    return np.arange(int(dur * SR)) / SR


# ---------------------------------------------------------------- 환경음 층
def birds(dur):
    buf = np.zeros(int(dur * SR))
    for i in range(int(dur * 0.7)):
        start = rng.random() * (dur - 2)
        f0 = 2600 + rng.random() * 1800
        for k in range(rng.integers(2, 6)):
            ln = 0.06 + rng.random() * 0.12
            t = t_(ln)
            sweep = f0 * (1 + 0.25 * np.sin(np.pi * t / ln) * (1 if k % 2 else -1))
            ph = 2 * np.pi * np.cumsum(sweep) / SR
            place(buf, start + k * (ln + 0.04), np.sin(ph) * np.sin(np.pi * t / ln) ** 2 * 0.05)
    return buf


def crickets(dur):
    buf = np.zeros(int(dur * SR))
    for c in range(4):
        f = 4300 + c * 260 + rng.random() * 100
        period = 0.9 + rng.random() * 0.6
        k = rng.random() * period
        while k < dur - 0.5:
            t = t_(0.28)
            pulse = (np.sin(2 * np.pi * 32 * t) > 0.1).astype(float)
            place(buf, k, np.sin(2 * np.pi * f * t) * pulse * np.sin(np.pi * t / 0.28) * 0.02)
            k += period * (0.8 + 0.4 * rng.random())
    return buf


def rain(dur):
    n = int(dur * SR)
    x = bp(rng.normal(0, 1, n), 400, 6000) * 0.12
    drops = np.zeros(n)
    for i in range(int(dur * 60)):
        t = t_(0.03)
        place(drops, rng.random() * dur, rng.normal(0, 1, len(t)) * np.exp(-t * 160) * (0.05 + 0.08 * rng.random()))
    return x + bp(drops, 1500, 8000)


def wind_layer(dur):
    n = int(dur * SR)
    x = lp(rng.normal(0, 1, n), 500)
    s = np.linspace(0, 1, n)
    lfo = 0.4 + 0.6 * (0.5 + 0.5 * np.sin(2 * np.pi * 2 * s + 1.0)) * (0.5 + 0.5 * np.sin(2 * np.pi * 3 * s))
    whistle = np.sin(2 * np.pi * np.cumsum(600 + 120 * np.sin(2 * np.pi * 1 * s)) / SR) * 0.015 * lfo
    return x * lfo * 0.5 + whistle


def stream(dur):
    n = int(dur * SR)
    x = bp(rng.normal(0, 1, n), 300, 3500) * 0.2
    s = np.linspace(0, 1, n)
    x *= 0.8 + 0.2 * np.sin(2 * np.pi * 7 * s)
    bub = np.zeros(n)
    for i in range(int(dur * 14)):
        f = 500 + rng.random() * 900
        t = t_(0.05)
        place(bub, rng.random() * dur, np.sin(2 * np.pi * f * (1 + t * 6) * t) * np.exp(-t * 70) * 0.06)
    return x + bub


def windmill(dur):
    buf = np.zeros(int(dur * SR))
    k = 0.3
    while k < dur - 1:
        t = t_(0.7)
        f = 160 + 40 * np.sin(np.pi * t / 0.7)
        s = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.sin(np.pi * t / 0.7) ** 2 * 0.03
        place(buf, k, lp(s, 900))
        k += 2.6
    return buf + lp(rng.normal(0, 1, len(buf)), 200) * 0.05


def hum(dur):
    t = t_(dur)
    x = sum(np.sin(2 * np.pi * f * t + p) * a for f, p, a in [(110, 0, 0.05), (165.3, 1, 0.03), (220.7, 2, 0.02), (440.2, 0.5, 0.008)])
    shimmer = np.sin(2 * np.pi * 1320 * t) * 0.006 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.25 * t))
    return x * (0.75 + 0.25 * np.sin(2 * np.pi * 0.1 * t)) + shimmer


def fire(dur):
    n = int(dur * SR)
    x = lp(rng.normal(0, 1, n), 700) * 0.12
    for i in range(int(dur * 9)):
        t = t_(0.015)
        place(x, rng.random() * dur, rng.normal(0, 1, len(t)) * np.exp(-t * 400) * (0.1 + 0.2 * rng.random()))
    return x


# ---------------------------------------------------------------- 발소리
def step(kind, v):
    r = np.random.default_rng(100 + v + hash(kind) % 50)
    n = int(0.16 * SR)
    noise = r.normal(0, 1, n)
    t = np.arange(n) / SR
    if kind == "dirt":
        x = lp(noise, 900) * np.exp(-t * 45) * 0.5
    elif kind == "grass":
        x = bp(noise, 1500, 6000) * np.exp(-t * 30) * 0.25 + lp(noise, 400) * np.exp(-t * 60) * 0.2
    elif kind == "stone":
        x = bp(noise, 800, 4000) * np.exp(-t * 70) * 0.45 + np.sin(2 * np.pi * (180 + 30 * v) * t) * np.exp(-t * 60) * 0.12
    else:  # water
        x = bp(noise, 600, 5000) * np.exp(-t * 18) * 0.3
        for k in range(3):
            f = 700 + r.random() * 800
            place(x, 0.02 + k * 0.03, np.sin(2 * np.pi * f * (1 + t[:800] * 8) * t[:800]) * np.exp(-t[:800] * 80) * 0.1)
    return x


# ---------------------------------------------------------------- UI
def tone(f, dur, decay, vel, harm=((1, 1),)):
    t = t_(dur)
    return sum(np.sin(2 * np.pi * f * h * t) * a for h, a in harm) * np.exp(-t * decay) * (1 - np.exp(-t * 900)) * vel


def ui_sounds():
    out = {}
    out["ui_hover"] = tone(2093, 0.06, 70, 0.08, ((1, 1), (2, 0.2)))
    out["ui_click"] = tone(1318, 0.1, 45, 0.14, ((1, 1), (3, 0.15))) + lp(rng.normal(0, 1, int(0.1 * SR)), 3000) * env(int(0.1 * SR), 0.001, 0.01) * 0.1
    o = np.zeros(int(0.5 * SR))
    for i, f in enumerate([784, 1046, 1318]):
        place(o, i * 0.05, tone(f, 0.4, 9, 0.07, ((1, 1), (2, 0.3))))
    out["ui_open"] = o
    c = np.zeros(int(0.4 * SR))
    for i, f in enumerate([1046, 784]):
        place(c, i * 0.05, tone(f, 0.3, 12, 0.06, ((1, 1), (2, 0.3))))
    out["ui_close"] = c
    r = tone(2637, 0.5, 8, 0.06, ((1, 1), (2.76, 0.3)))
    place(r, 0.0, tone(3520, 0.4, 10, 0.03))
    out["ui_ready"] = r
    lv = np.zeros(int(1.6 * SR))
    for i, f in enumerate([523, 659, 784, 1046, 1318]):
        place(lv, i * 0.09, tone(f, 1.2, 3.5, 0.08, ((1, 1), (2, 0.4), (3, 0.1))))
    out["ui_levelup"] = lv
    p = np.zeros(int(0.5 * SR))
    for i, f in enumerate([1568, 2093]):
        place(p, i * 0.06, tone(f, 0.35, 12, 0.06, ((1, 1), (2.76, 0.25))))
    out["ui_pickup"] = p
    return out


if __name__ == "__main__":
    d = 20.0
    for name, fn in [("lyr_birds", birds), ("lyr_crickets", crickets), ("lyr_rain", rain), ("lyr_wind", wind_layer),
                     ("src_stream", stream), ("src_windmill", windmill), ("src_hum", hum), ("src_fire", fire)]:
        write(name, loopify(fn(d + 1), 1.0) * 0.9)
    for kind in ("dirt", "grass", "stone", "water"):
        for v in range(3):
            write(f"step_{kind}_{v}", step(kind, v))
    for k, x in ui_sounds().items():
        write(k, x)

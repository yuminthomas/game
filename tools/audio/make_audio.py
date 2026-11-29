"""환경음·배경음 합성 (외부 음원 없이): python3 tools/audio/make_audio.py
22050Hz 모노 16비트 WAV, 반복 재생해도 이음매가 없게 끝을 시작에 섞는다. 시드 고정."""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
rng = np.random.default_rng(7)


def write(name, x):
    x = np.clip(x, -1, 1)
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32000).astype(np.int16).tobytes())
    print(name, "%.1fs" % (len(x) / SR))


def loopify(x, fade=1.0):
    n = int(fade * SR)
    head, tail = x[:n].copy(), x[-n:]
    k = np.linspace(0, 1, n)
    x = x[:-n].copy()
    x[:n] = head * k + tail * (1 - k)
    return x


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def note(freq, dur, kind="piano", vel=0.3):
    t = np.arange(int(dur * SR)) / SR
    if kind == "piano":
        env = np.exp(-t * 2.2) * (1 - np.exp(-t * 300))
        s = sum(np.sin(2 * np.pi * freq * h * t) * a for h, a in [(1, 1), (2, 0.45), (3, 0.18), (4, 0.08)])
    elif kind == "pad":
        env = np.minimum(1, t / 1.2) * np.minimum(1, (dur - t) / 1.2)
        s = sum(np.sin(2 * np.pi * freq * d * t + p) for d, p in [(1, 0), (1.003, 1.0), (0.997, 2.0), (2.0, 0.5)]) * 0.3
    elif kind == "bell":
        env = np.exp(-t * 1.4) * (1 - np.exp(-t * 400))
        s = np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(2 * np.pi * freq * 2.76 * t)
    return s * env * vel


def mtof(m):
    return 440 * 2 ** ((m - 69) / 12)


def place(buf, start, x):
    i = int(start * SR)
    j = min(len(buf), i + len(x))
    buf[i:j] += x[:j - i]


def bgm(name, chords, bpm, melody, pad_vel=0.08, piano_vel=0.22, sparse=False):
    beat = 60 / bpm
    bars = len(chords)
    total = bars * 4 * beat + 2
    buf = np.zeros(int(total * SR))
    for b, ch in enumerate(chords):
        t0 = b * 4 * beat
        for m in ch:
            place(buf, t0, note(mtof(m - 12), 4 * beat + 0.8, "pad", pad_vel))
        arp = ch + [ch[1] + 12]
        steps = [0, 2] if sparse else [0, 1, 2, 3]
        for i, s in enumerate(steps):
            place(buf, t0 + s * beat, note(mtof(arp[i % len(arp)]), 2.5, "piano", piano_vel * (0.8 + 0.2 * rng.random())))
    for (bar, beatpos, m, ln) in melody:
        place(buf, (bar * 4 + beatpos) * beat, note(mtof(m), ln * beat + 1.0, "bell" if sparse else "piano", 0.2))
    buf = lowpass(buf, 3200)
    return loopify(buf[: int(bars * 4 * beat * SR) + int(SR)], 1.0) * 0.8


def percussion(bars, bpm):
    beat = 60 / bpm
    buf = np.zeros(int((bars * 4 * beat + 1) * SR))
    t = np.arange(int(0.4 * SR)) / SR
    thump = np.sin(2 * np.pi * (70 + 40 * np.exp(-t * 30)) * t) * np.exp(-t * 9) * 0.6
    tick_t = np.arange(int(0.06 * SR)) / SR
    for b in range(bars):
        for s in range(8):
            tt = (b * 4 + s * 0.5) * beat
            if s in (0, 3, 4, 6) and not (s == 6 and b % 2):
                place(buf, tt, thump * (1.0 if s in (0, 4) else 0.6))
            noise = rng.normal(0, 1, len(tick_t)) * np.exp(-tick_t * 70) * 0.12
            place(buf, tt, noise)
    buf = lowpass(buf, 5000)
    return loopify(buf[: int(bars * 4 * beat * SR) + int(SR)], 1.0)


def wind(dur, strength=0.25):
    n = int(dur * SR)
    x = rng.normal(0, 1, n)
    x = lowpass(x, 400)
    lfo = 0.55 + 0.45 * np.sin(np.linspace(0, 2 * np.pi * 3, n) + rng.random()) * np.sin(np.linspace(0, 2 * np.pi * 1.3, n))
    return x * lfo * strength * 3


def insects(dur):
    buf = np.zeros(int(dur * SR))
    for i in range(int(dur * 1.5)):
        f = 4200 + rng.random() * 1500
        ln = 0.4 + rng.random() * 0.8
        t = np.arange(int(ln * SR)) / SR
        chirp = np.sin(2 * np.pi * f * t) * (np.sin(2 * np.pi * 28 * t) > 0.2) * np.sin(np.pi * t / ln) * 0.025
        place(buf, rng.random() * (dur - ln), chirp)
    return buf


def creak(dur):
    """그네 사슬 삐걱임: 주기적으로 짧은 금속성 마찰음."""
    buf = np.zeros(int(dur * SR))
    period = 3.7
    k = 0
    while k * period / 2 < dur - 1:
        t = np.arange(int(0.45 * SR)) / SR
        f = 900 + 250 * np.sin(np.pi * t / 0.45) + (k % 2) * 120
        sig = np.sign(np.sin(2 * np.pi * f * t + 3 * np.sin(2 * np.pi * 13 * t))) * np.sin(np.pi * t / 0.45) ** 2 * 0.035
        place(buf, k * period / 2 + 0.3, lowpass(sig, 2500))
        k += 1
    return buf


if __name__ == "__main__":
    # 조용한 피아노와 현 (GDD 10-10). 70 BPM, C - Am - F - G 흐름.
    C, Am, F, G, Em, Dm = [60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59], [50, 53, 57]
    prog = [C, Am, F, G, C, Em, F, G, Am, F, C, G, Dm, Am, F, G]
    mel = [(0, 0, 76, 2), (0, 2, 74, 2), (1, 0, 72, 3), (2, 0, 69, 2), (2, 2, 72, 2), (3, 0, 74, 4), (4, 0, 76, 2), (4, 2, 79, 2),
           (5, 0, 76, 3), (6, 0, 72, 2), (6, 2, 74, 2), (7, 0, 71, 4), (8, 0, 72, 2), (8, 2, 76, 2), (9, 0, 77, 3), (10, 0, 76, 2),
           (10, 2, 72, 2), (11, 0, 74, 4), (12, 0, 74, 2), (12, 2, 72, 2), (13, 0, 69, 3), (14, 0, 72, 2), (14, 2, 74, 1), (15, 0, 72, 4)]
    write("bgm_calm", bgm("bgm_calm", prog, 70, mel))
    write("bgm_calm_perc", percussion(len(prog), 70) * 0.7)
    vil = [Am, F, C, G, Am, F, Em, Em]
    write("bgm_village", bgm("bgm_village", vil, 52, [(0, 0, 76, 4), (2, 2, 72, 2), (4, 0, 69, 4), (6, 0, 71, 6)], pad_vel=0.05, piano_vel=0.12, sparse=True) * 0.7)
    d = 24.0
    write("amb_meadow", loopify(wind(d + 1, 0.18) + insects(d + 1), 1.0))
    write("amb_village", loopify(wind(d + 1, 0.22) + creak(d + 1), 1.0))

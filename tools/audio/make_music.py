"""배경음악 합성 (외부 음원 없이, 프로젝트 자체 제작): python3 tools/audio/make_music.py
잔잔하고 느리게: 58~72 BPM, 피아노·하프·부드러운 현·패드, 여백이 많고 쓸쓸하지만 따뜻하게. 빠른 리듬·강한 드럼 없음.
구역 × 시간대 곡과, 같은 길이의 전투 층(낮은 북 + 현악 저음 반복, 템포 그대로)을 만든다.
잔향은 감쇠하는 잡음 임펄스로 FFT 합성곱. 끝의 잔향 꼬리를 시작에 접어 넣어 반복 이음매가 없다."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from make_audio import SR, place, write  # noqa: E402

rng = np.random.default_rng(23)


def mtof(m):
    return 440 * 2 ** ((m - 69) / 12)


def t_(d):
    return np.arange(int(d * SR)) / SR


def lp(x, cutoff):
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / cutoff) ** 4), n)


def piano(f, dur, vel):
    t = t_(dur)
    env = np.exp(-t * (1.6 + f / 900)) * (1 - np.exp(-t * 250))
    s = sum(np.sin(2 * np.pi * f * h * t * (1 + 0.0004 * h * h)) * a * np.exp(-t * h * 0.6)
            for h, a in [(1, 1), (2, 0.5), (3, 0.22), (4, 0.1), (5, 0.05)])
    return s * env * vel


def harp(f, dur, vel):
    t = t_(dur)
    env = np.exp(-t * 2.4) * (1 - np.exp(-t * 900))
    s = sum(np.sin(2 * np.pi * f * h * t) * a * np.exp(-t * h * 1.4) for h, a in [(1, 1), (2, 0.35), (3, 0.15), (4, 0.06)])
    return s * env * vel


def strings(f, dur, vel, att=1.4):
    t = t_(dur)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.0 * t) * np.minimum(1, t / 1.5)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    saw = sum(np.sin(ph * k) / k for k in range(1, 9)) + sum(np.sin(ph * 1.004 * k) / k for k in range(1, 9))
    env = np.minimum(1, t / att) * np.minimum(1, (dur - t) / 1.2)
    return lp(saw * env * vel * 0.25, 1400 + f)


def pad(f, dur, vel):
    t = t_(dur)
    s = sum(np.sin(2 * np.pi * f * d * t + p) for d, p in [(1, 0), (1.003, 1.0), (0.997, 2.0), (2.0, 0.5), (0.5, 1.7)])
    env = np.minimum(1, t / 2.5) * np.minimum(1, (dur - t) / 2.5)
    return s * env * vel * 0.18


def thump(vel):
    t = t_(0.9)
    return np.sin(2 * np.pi * (55 + 25 * np.exp(-t * 18)) * t) * np.exp(-t * 5) * vel


def reverb(x, secs=2.6, wet=0.32):
    n = int(secs * SR)
    ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / SR * 3.2)
    ir = lp(ir, 3500)
    ir /= np.sqrt(np.sum(ir ** 2))
    m = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    return np.concatenate([x, np.zeros(n)]) * (1 - wet) + y * wet * 1.2


def fold(x, loop_len):
    """잔향 꼬리를 앞으로 접어 반복 이음매를 없앤다."""
    y = x[:loop_len].copy()
    tail = x[loop_len:]
    y[:len(tail)] += tail[:loop_len]
    return y


def song(prog, bpm, melody, voices, bars_per_chord=2, mel_inst="piano"):
    beat = 60 / bpm
    total_beats = len(prog) * bars_per_chord * 4
    loop_len = int(total_beats * beat * SR)
    buf = np.zeros(loop_len + int(4 * SR))
    for i, ch in enumerate(prog):
        t0 = i * bars_per_chord * 4 * beat
        cd = bars_per_chord * 4 * beat
        if "pad" in voices:
            for m in ch: place(buf, t0, pad(mtof(m - 12), cd + 2.0, voices["pad"]))
        if "strings" in voices:
            place(buf, t0, strings(mtof(ch[0] - 12), cd + 1.0, voices["strings"]))
            place(buf, t0 + beat * 0.5, strings(mtof(ch[2]), cd + 0.5, voices["strings"] * 0.6, 2.0))
        if "harp" in voices:
            arp = [ch[0], ch[1], ch[2], ch[1] + 12, ch[2] + 12, ch[1] + 12]
            for b in range(bars_per_chord):
                for k in range(0, 8, voices.get("harp_step", 2)):
                    m = arp[(k // voices.get("harp_step", 2) + b * 3) % len(arp)]
                    place(buf, t0 + (b * 4 + k * 0.5) * beat, harp(mtof(m), 2.2, voices["harp"] * (0.75 + 0.25 * rng.random())))
        if "piano_chord" in voices:
            for k, m in enumerate(ch):
                place(buf, t0 + k * 0.08, piano(mtof(m), 4.0, voices["piano_chord"]))
    for (bar, bp, m, ln) in melody:
        inst = piano if mel_inst == "piano" else harp
        place(buf, (bar * 4 + bp) * beat, inst(mtof(m), ln * beat + 1.6, voices.get("melody", 0.2)))
    y = reverb(buf, 2.8, 0.34)
    y = fold(y, loop_len)
    return y / (np.max(np.abs(y)) + 1e-6) * 0.6, loop_len


def combat_layer(prog, bpm, loop_len, bars_per_chord=2):
    """전투 층: 템포는 그대로, 낮은 북(1·3박, 약하게) + 현악 저음 8분음 반복."""
    beat = 60 / bpm
    buf = np.zeros(loop_len + int(4 * SR))
    for i, ch in enumerate(prog):
        t0 = i * bars_per_chord * 4 * beat
        for b in range(bars_per_chord):
            for k in (0, 2):
                place(buf, t0 + (b * 4 + k) * beat, thump(0.5 if k == 0 else 0.32))
            for k in range(8):
                place(buf, t0 + (b * 4 + k * 0.5) * beat, strings(mtof(ch[0] - 24), beat * 0.45 + 0.2, 0.22 if k % 2 == 0 else 0.14, 0.03))
    y = reverb(buf, 1.8, 0.25)
    y = fold(y, loop_len)
    return y / (np.max(np.abs(y)) + 1e-6) * 0.5


def mel(seq):
    """(마디, 박, 음, 길이) 목록. 여백을 크게 둔다."""
    return seq


if __name__ == "__main__":
    D, Bm, G, A, Em, Fsm = [62, 66, 69], [59, 62, 66], [55, 59, 62], [57, 61, 64], [52, 55, 59], [54, 57, 61]
    C, Am, F, Gm, Dm, E = [60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 58, 62], [50, 53, 57], [52, 56, 59]
    tracks = {
        # 초원 낮: 72 BPM, D 장조, 하프 아르페지오 + 피아노 선율 + 부드러운 현
        "bgm_meadow_day": ([D, Bm, G, A, D, Fsm, G, A], 72,
                           [(0, 0, 78, 3), (2, 0, 76, 2), (2, 2, 74, 2), (4, 0, 74, 4), (6, 2, 73, 2), (8, 0, 78, 2), (8, 2, 81, 2),
                            (10, 0, 79, 4), (12, 0, 76, 3), (14, 0, 74, 2), (14, 2, 73, 6)],
                           {"pad": 0.6, "strings": 0.5, "harp": 0.16, "melody": 0.2}),
        # 초원 밤: 60 BPM, 성긴 피아노 + 패드, 하프 반으로
        "bgm_meadow_night": ([Bm, G, D, A, Em, G, Bm, A], 60,
                             [(0, 0, 74, 4), (3, 0, 73, 3), (6, 0, 71, 6), (10, 0, 69, 3), (12, 2, 71, 2), (14, 0, 66, 6)],
                             {"pad": 0.55, "strings": 0.3, "harp": 0.09, "harp_step": 4, "melody": 0.17}),
        # 마을 낮: 66 BPM, A 단조 – 쓸쓸하지만 따뜻하게, 피아노 화음 + 하프
        "bgm_village_day": ([Am, F, C, G, Am, F, E, E], 66,
                            [(0, 0, 76, 3), (2, 0, 72, 2), (2, 2, 74, 2), (4, 0, 76, 4), (6, 0, 71, 4), (8, 0, 72, 2), (8, 2, 76, 2),
                             (10, 0, 77, 4), (12, 0, 76, 2), (12, 2, 72, 2), (14, 0, 71, 6)],
                            {"pad": 0.5, "strings": 0.4, "harp": 0.12, "harp_step": 4, "piano_chord": 0.07, "melody": 0.18}),
        # 마을 밤: 58 BPM, 아주 성긴 피아노와 현
        "bgm_village_night": ([Am, Dm, F, E, Am, F, Dm, E], 58,
                              [(0, 0, 72, 4), (4, 0, 69, 4), (8, 2, 71, 3), (12, 0, 64, 6)],
                              {"pad": 0.45, "strings": 0.35, "piano_chord": 0.05, "melody": 0.16}),
    }
    for name, (prog, bpm, melody, voices) in tracks.items():
        y, loop_len = song(prog, bpm, melody, voices)
        write(name, y)
        write(name + "_combat", combat_layer(prog, bpm, loop_len))

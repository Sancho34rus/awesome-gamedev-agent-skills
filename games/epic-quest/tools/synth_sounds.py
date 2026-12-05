#!/usr/bin/env python3
"""Procedural sound effects and music loops for Epic Quest (CC0, generated).

Writes 16-bit mono WAV files into assets/sounds/. Run from the project root:
    python3 tools/synth_sounds.py
Everything is synthesised from noise and oscillators, so there are no licence
concerns; replace any file with a recorded sound of the same name later.
"""
import os
import wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
rng = np.random.default_rng(7)


def t(d):
    return np.linspace(0, d, int(SR * d), endpoint=False)


def env(n, a=0.005, r=0.2, d=None):
    """attack / exponential release envelope over n samples"""
    x = np.arange(n) / SR
    att = np.clip(x / max(a, 1e-4), 0, 1)
    rel = np.exp(-x / max(r, 1e-4))
    return att * rel


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def lowpass(x, cutoff):
    """one-pole low-pass; cutoff may be an array (sweep)"""
    cutoff = np.broadcast_to(cutoff, x.shape)
    y = np.zeros_like(x)
    acc = 0.0
    k = 1 - np.exp(-2 * np.pi * cutoff / SR)
    for i in range(len(x)):
        acc += k[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def sine(f, d, phase=0.0):
    tt = t(d)
    if np.ndim(f):
        ph = 2 * np.pi * np.cumsum(f) / SR
        return np.sin(ph + phase)
    return np.sin(2 * np.pi * f * tt + phase)


def tri(f, d):
    ph = (np.cumsum(np.broadcast_to(f, t(d).shape)) / SR) % 1.0
    return 4 * np.abs(ph - 0.5) - 1


def saw(f, d):
    ph = (np.cumsum(np.broadcast_to(f, t(d).shape)) / SR) % 1.0
    return 2 * ph - 1


def echo(x, delay=0.12, fb=0.35, n=4):
    out = np.concatenate([x, np.zeros(int(SR * delay * n))])
    for i in range(1, n + 1):
        s = int(SR * delay * i)
        out[s:s + len(x)] += x * (fb ** i)
    return out


def norm(x, peak=0.85):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def write(name, x, peak=0.85):
    x = norm(x, peak)
    fade = min(len(x), int(SR * 0.01))
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x * 32767).astype(np.int16)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def whoosh(d, f0, f1, amp_curve=1.5):
    n = noise(d)
    sweep = np.geomspace(f0, f1, len(n))
    x = lowpass(n, sweep) - lowpass(n, sweep * 0.25)
    e = np.sin(np.linspace(0, np.pi, len(n))) ** amp_curve
    return x * e


def thud(d, f, noise_amt=0.4):
    tt = t(d)
    pitch = f * (1 + 2 * np.exp(-tt * 30))
    x = sine(pitch, d) * env(len(tt), 0.001, d * 0.25)
    x += lowpass(noise(d), 1200) * env(len(tt), 0.001, 0.04) * noise_amt * 3
    return x


def chime(freqs, d, decay=0.5):
    tt = t(d)
    x = np.zeros_like(tt)
    for i, f in enumerate(freqs):
        start = int(i * SR * 0.07)
        seg = np.zeros_like(tt)
        n = len(tt) - start
        seg[start:] = (np.sin(2 * np.pi * f * tt[:n]) + 0.3 * np.sin(2 * np.pi * f * 2.01 * tt[:n])) * env(n, 0.003, decay)
        x += seg
    return x


def sfx():
    write("swing", whoosh(0.28, 400, 3500))
    write("swing_heavy", whoosh(0.42, 200, 1800, 1.2) + 0.3 * whoosh(0.42, 120, 700))
    write("throw", whoosh(0.18, 800, 5000))
    write("dash", whoosh(0.35, 300, 4000, 0.8))
    write("hit_flesh", thud(0.25, 90, 0.6))
    write("hit_heavy", thud(0.45, 60, 0.8) + 0.5 * thud(0.45, 40, 0.2))
    tt = t(0.3)
    squelch = sine(260 * (1 + 0.6 * np.sin(tt * 60)) * np.exp(-tt * 4), 0.3) * env(len(tt), 0.002, 0.08)
    write("hit_slime", squelch + 0.4 * lowpass(noise(0.3), 900) * env(len(tt), 0.001, 0.05))
    clack = highpass(noise(0.15), 1800) * env(int(SR * 0.15), 0.0005, 0.02)
    write("hit_bone", clack + 0.5 * sine(900, 0.15) * env(int(SR * 0.15), 0.0005, 0.03))
    # magic
    tt = t(0.35)
    zap = sine(np.geomspace(1400, 300, len(tt)), 0.35) * env(len(tt), 0.002, 0.12)
    zap += 0.3 * highpass(noise(0.35), 3000) * env(len(tt), 0.001, 0.06)
    write("cast", zap)
    tt = t(0.7)
    orb = sine(np.geomspace(200, 900, len(tt)), 0.7) * np.sin(np.linspace(0, np.pi, len(tt)))
    orb += 0.4 * sine(np.geomspace(300, 1350, len(tt)), 0.7) * np.sin(np.linspace(0, np.pi, len(tt)))
    write("cast_heavy", echo(orb, 0.09, 0.3, 3))
    tt = t(0.9)
    fire = lowpass(noise(0.9), np.geomspace(3000, 400, len(tt))) * env(len(tt), 0.01, 0.35)
    fire += 0.6 * thud(0.9, 55, 0.1)
    write("fire", fire)
    write("ice", echo(chime([1568, 2093, 2637, 3136], 0.8, 0.25), 0.07, 0.35, 3))
    tt = t(1.2)
    crack = highpass(noise(1.2), 600) * env(len(tt), 0.0005, 0.08)
    rumble = lowpass(noise(1.2), 160) * env(len(tt), 0.05, 0.5) * 3
    write("thunder", crack + rumble)
    tt = t(0.35)
    twang = (tri(np.full(len(tt), 180.0), 0.35) * 0.5 + sine(360, 0.35) * 0.4) * env(len(tt), 0.001, 0.09)
    write("bow", twang + 0.5 * whoosh(0.35, 1500, 6000))
    write("bow_heavy", twang * 1.2 + 0.7 * whoosh(0.35, 600, 4000) + 0.3 * thud(0.35, 120, 0.2))
    tt = t(0.4)
    blink = sine(np.geomspace(300, 2400, len(tt)), 0.4) * np.sin(np.linspace(0, np.pi, len(tt))) ** 2
    write("blink", echo(blink, 0.05, 0.4, 3))
    write("slam", thud(0.8, 45, 1.2) + 0.6 * lowpass(noise(0.8), 500) * env(int(SR * 0.8), 0.001, 0.25))
    tt = t(1.1)
    growl = lowpass(saw(90 + 12 * np.sin(tt * 30) + rng.normal(0, 4, len(tt)), 1.1), 900)
    write("roar", growl * np.sin(np.linspace(0, np.pi, len(tt))) ** 0.6)
    tt = t(2.0)
    dragon = lowpass(saw(np.geomspace(140, 70, len(tt)) + 10 * np.sin(tt * 25), 2.0), 1200)
    dragon += 0.5 * lowpass(noise(2.0), 700)
    write("dragon_roar", dragon * np.sin(np.linspace(0, np.pi, len(tt))) ** 0.5)
    write("buff", echo(chime([523, 659, 784, 1047], 0.9, 0.35), 0.1, 0.3, 3))
    write("heal", echo(chime([659, 784, 988, 1319], 1.0, 0.45), 0.12, 0.35, 3))
    write("smoke", lowpass(noise(0.8), 900) * env(int(SR * 0.8), 0.02, 0.3))
    write("level_up", echo(chime([523, 659, 784, 1047, 1319, 1568], 1.6, 0.6), 0.14, 0.35, 4))
    write("quest", chime([784, 1175], 0.8, 0.4))
    write("quest_done", echo(chime([523, 784, 659, 1047], 1.2, 0.5), 0.12, 0.3, 3))
    write("loot_rare", echo(chime([1047, 1319, 1568], 0.7, 0.3), 0.08, 0.3, 3))
    write("loot_legendary", echo(chime([784, 988, 1175, 1568, 1976, 2349], 1.6, 0.6), 0.1, 0.45, 5))
    tt = t(0.5)
    bub = np.zeros_like(tt)
    for k in range(6):
        s = int(k * SR * 0.06)
        n = len(tt) - s
        bub[s:] += sine(np.geomspace(500 + k * 90, 1200 + k * 90, n), n / SR) * env(n, 0.002, 0.03)
    write("potion", bub)
    tt = t(0.7)
    death = lowpass(saw(np.geomspace(320, 60, len(tt)), 0.7), 1500) * env(len(tt), 0.005, 0.3)
    write("enemy_death", death + 0.5 * thud(0.7, 70, 0.4))
    tt = t(0.3)
    write("player_hurt", lowpass(saw(np.geomspace(260, 140, len(tt)), 0.3), 1200) * env(len(tt), 0.003, 0.1) + 0.5 * thud(0.3, 100, 0.3))
    write("ui_click", sine(1200, 0.06) * env(int(SR * 0.06), 0.001, 0.015))


# ---------------------------------------------------------------- music
NOTE = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}


def hz(name, octave):
    return 440.0 * 2 ** ((NOTE[name] + 12 * (octave - 4) - 9) / 12)


def pluck(f, d, bright=0.5):
    tt = t(d)
    x = np.sin(2 * np.pi * f * tt) + bright * 0.5 * np.sin(4 * np.pi * f * tt) + bright * 0.25 * np.sin(6 * np.pi * f * tt)
    return x * env(len(tt), 0.004, d * 0.35)


def pad(freqs, d):
    tt = t(d)
    x = np.zeros_like(tt)
    for f in freqs:
        x += np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 1.003 * tt) + 0.15 * np.sin(4 * np.pi * f * tt)
    a = np.clip(tt / 0.4, 0, 1) * np.clip((d - tt) / 0.4, 0, 1)
    return x * a


def place(buf, x, at):
    s = int(at * SR)
    e = min(len(buf), s + len(x))
    buf[s:e] += x[:e - s]


def music_track(name, bpm, chords, melody_pat, bars_per_chord=1, bass=True, drums=False, dark=False, length_bars=16):
    beat = 60.0 / bpm
    bar = beat * 4
    total = bar * length_bars
    buf = np.zeros(int(SR * total) + SR)
    for b in range(length_bars):
        ch = chords[(b // bars_per_chord) % len(chords)]
        freqs = [hz(n, o) for n, o in ch]
        place(buf, pad(freqs, bar) * (0.16 if not dark else 0.2), b * bar)
        if bass:
            root = freqs[0] / 2
            for q in range(4 if not dark else 8):
                step = beat if not dark else beat / 2
                place(buf, pluck(root, step * 0.95, 0.2) * 0.35, b * bar + q * step)
        # arpeggio / melody
        pat = melody_pat[b % len(melody_pat)]
        step = beat / 2
        for i, idx in enumerate(pat):
            if idx is None:
                continue
            f = freqs[idx % len(freqs)] * (2 if idx >= len(freqs) else 1) * 2
            place(buf, pluck(f, step * 1.8, 0.6 if not dark else 0.9) * 0.22, b * bar + i * step)
        if drums:
            for q in range(4):
                place(buf, thud(0.25, 55, 0.3) * 0.5, b * bar + q * beat)
                place(buf, highpass(noise(0.08), 4000) * env(int(SR * 0.08), 0.001, 0.02) * 0.25, b * bar + q * beat + beat / 2)
            place(buf, highpass(noise(0.2), 1500) * env(int(SR * 0.2), 0.001, 0.06) * 0.35, b * bar + 2 * beat)
    buf = buf[:int(SR * total)]
    # soft room echo wrapped for seamless looping
    wet = np.zeros_like(buf)
    for i, g in enumerate([0.3, 0.18, 0.1]):
        s = int(SR * 0.23 * (i + 1))
        wet += np.roll(buf, s) * g
    write(name, buf + wet, 0.6)


def music():
    meadow = [[("G", 3), ("B", 3), ("D", 4)], [("E", 3), ("G", 3), ("B", 3)], [("C", 3), ("E", 3), ("G", 3)], [("D", 3), ("F#", 3), ("A", 3)]]
    pat = [[0, 1, 2, 3, 2, 1, 0, None], [0, None, 2, 3, 4, 3, 2, 1], [2, 1, 0, 1, 2, 3, 2, None], [0, 2, 1, 3, 2, 4, 3, 2]]
    music_track("music_meadow", 92, meadow, pat, 1, True, False, False, 16)
    menu = [[("D", 3), ("F", 3), ("A", 3)], [("A#", 2), ("D", 3), ("F", 3)], [("F", 3), ("A", 3), ("C", 4)], [("C", 3), ("E", 3), ("G", 3)]]
    mpat = [[0, None, 1, None, 2, None, 3, None], [2, None, 1, None, 0, None, 1, 2]]
    music_track("music_menu", 72, menu, mpat, 1, True, False, False, 8)
    boss = [[("A", 2), ("C", 3), ("E", 3)], [("F", 2), ("A", 2), ("C", 3)], [("G", 2), ("B", 2), ("D", 3)], [("E", 2), ("G#", 2), ("B", 2)]]
    bpat = [[0, 0, 2, 0, 3, 0, 2, 1], [0, 3, 2, 3, 4, 3, 2, 3]]
    music_track("music_boss", 138, boss, bpat, 1, True, True, True, 16)
    music_forest()


def music_forest():
    # mysterious E dorian for the Enchanted Forest: slow pads, sparse bell-like arpeggios
    forest = [[("E", 3), ("G", 3), ("B", 3)], [("C#", 3), ("E", 3), ("A", 3)], [("D", 3), ("F#", 3), ("A", 3)], [("B", 2), ("D", 3), ("F#", 3)]]
    fpat = [[0, None, 2, None, 4, None, 3, None], [None, 1, None, 3, None, 2, None, None], [4, None, 3, None, 2, 1, None, 0], [0, None, None, 2, None, 4, 5, None]]
    music_track("music_forest", 76, forest, fpat, 1, True, False, False, 16)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sfx()
    music()
    print("sounds written to", os.path.abspath(OUT))

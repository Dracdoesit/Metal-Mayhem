# Synthesizes the game's sound effects and music loops (original, CC0 by construction).
import numpy as np, wave, sys, os
SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(7)

def write(name, x, sr=SR):
    x = np.asarray(x, dtype=np.float64)
    if x.ndim == 1:
        x = np.stack([x, x], 1)
    peak = np.max(np.abs(x)) or 1
    x = x / peak * 0.92
    d = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(out, name + ".wav"), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(sr); w.writeframes(d.tobytes())

def t(dur): return np.arange(int(SR * dur)) / SR
def noise(dur): return rng.uniform(-1, 1, int(SR * dur))
def lp(x, a):  # one-pole lowpass, a in (0,1]
    y = np.empty_like(x); s = 0.0
    for i in range(len(x)):
        s += a * (x[i] - s); y[i] = s
    return y
def lp_var(x, a_arr):
    y = np.empty_like(x); s = 0.0
    for i in range(len(x)):
        s += a_arr[i] * (x[i] - s); y[i] = s
    return y
def env(dur, att, dec_pow=2.0):
    tt = t(dur); e = np.minimum(tt / max(att, 1e-4), 1.0) * (1 - tt / dur) ** dec_pow
    return e
def sat(x, k=2.0): return np.tanh(x * k)

# machine gun shot
d = 0.16
x = noise(d) * env(d, 0.001, 6) * 1.0 + np.sin(2 * np.pi * 95 * t(d)) * env(d, 0.001, 4) * 1.4
x = sat(lp(x, 0.35), 2.5)
write("mg", x)

# explosion big
d = 2.6
n = noise(d)
a = 0.02 + 0.25 * np.exp(-t(d) * 3)
x = lp_var(n, a) * env(d, 0.004, 2.2) * 3
sub = np.sin(2 * np.pi * (60 * np.exp(-t(d) * 1.5) + 28) * t(d)) * env(d, 0.002, 3) * 1.6
crack = noise(d) * np.exp(-t(d) * 30) * 0.8
write("explode_big", sat(x + sub + crack, 1.6))
# explosion small
d = 1.1
x = lp_var(noise(d), 0.05 + 0.4 * np.exp(-t(d) * 6)) * env(d, 0.002, 2.5) * 2.5
sub = np.sin(2 * np.pi * (90 * np.exp(-t(d) * 3) + 40) * t(d)) * env(d, 0.002, 3)
write("explode_small", sat(x + sub, 1.6))

# missile launch whoosh
d = 1.2
f = 0.04 + 0.3 * np.clip(t(d) / 0.15, 0, 1) * np.exp(-t(d) * 1.5)
x = lp_var(noise(d), f) * env(d, 0.01, 1.5) * 2 + noise(d) * env(d, 0.002, 8) * 0.6
write("missile", sat(x, 1.4))

# metal crunch
d = 0.7
x = np.zeros(int(SR * d))
for k in range(7):
    s = int(rng.uniform(0, 0.25) * SR); L = int(SR * 0.3)
    fr = rng.uniform(180, 900)
    seg = (np.sin(2 * np.pi * fr * t(0.3)) * np.sin(2 * np.pi * fr * 1.41 * t(0.3)) + noise(0.3) * 0.6) * np.exp(-t(0.3) * rng.uniform(10, 30))
    x[s:s + L] += seg[:len(x[s:s + L])]
x += lp(noise(d), 0.15) * env(d, 0.001, 3) * 1.5
x += np.sin(2 * np.pi * 70 * t(d)) * env(d, 0.001, 5)
write("crunch", sat(x, 1.5))

# pickup chime
d = 0.5
x = sum(np.sin(2 * np.pi * f0 * t(d)) * np.exp(-t(d) * 6) * (t(d) > dl) for f0, dl in [(660, 0), (880, 0.07), (1320, 0.14)])
write("pickup", x)

# electric zap
d = 0.7
car = np.sign(np.sin(2 * np.pi * (120 + 60 * rng.standard_normal(int(SR * d)).cumsum() / SR * 0.0) * t(d)))
x = (noise(d) * (rng.uniform(0, 1, int(SR * d)) > 0.7) + car * 0.4) * env(d, 0.002, 2)
write("zap", lp(x, 0.6))

# freeze
d = 1.2
x = sum(np.sin(2 * np.pi * f0 * t(d) + 3 * np.sin(2 * np.pi * 7 * t(d))) for f0 in [1200, 1800, 2700]) * env(d, 0.01, 2) * 0.4
x += lp(noise(d), 0.5) * env(d, 0.005, 3) * 0.6
write("freeze", x)

# flame burst (loopable-ish)
d = 0.6
x = lp(noise(d), 0.12) * (0.7 + 0.3 * np.sin(2 * np.pi * 13 * t(d))) * np.minimum(1, np.minimum(t(d) / 0.05, (d - t(d)) / 0.05))
write("flame", sat(x * 2, 1.2))

# shield
d = 1.0
x = np.sin(2 * np.pi * (200 + 600 * t(d)) * t(d)) * env(d, 0.05, 1.5) + np.sin(2 * np.pi * (300 + 900 * t(d)) * t(d)) * env(d, 0.05, 1.5) * 0.5
write("shield", x)

# heavy thump (landing / slam)
d = 0.8
x = np.sin(2 * np.pi * (70 * np.exp(-t(d) * 4) + 30) * t(d)) * env(d, 0.001, 3) * 2 + lp(noise(d), 0.1) * env(d, 0.001, 6)
write("thump", sat(x, 1.5))

# mine clink / beep
d = 0.25
x = np.sin(2 * np.pi * 2200 * t(d)) * np.exp(-t(d) * 25) + np.sin(2 * np.pi * 3400 * t(d)) * np.exp(-t(d) * 30) * 0.5
write("clink", x)

# ui click
d = 0.08
write("click", np.sin(2 * np.pi * 900 * t(d)) * np.exp(-t(d) * 60) + noise(d) * np.exp(-t(d) * 120) * 0.3)
# ui select (heavier)
d = 0.35
write("select", sat(np.sin(2 * np.pi * 110 * t(d)) * env(d, 0.002, 2) * 2 + lp(noise(d), 0.3) * np.exp(-t(d) * 30), 1.8))

# boss horn
d = 2.5
x = sum(np.sign(np.sin(2 * np.pi * f0 * t(d))) * 0.3 for f0 in [55, 55.6, 82.5, 110.4])
x = lp(x, 0.05) * np.minimum(1, t(d) / 0.3) * np.minimum(1, (d - t(d)) / 0.6)
write("horn", sat(x * 2, 1.4))

# bullet impact ricochet
d = 0.3
x = np.sin(2 * np.pi * (3000 * np.exp(-t(d) * 6) + 600) * t(d)) * np.exp(-t(d) * 14) * 0.5 + noise(d) * np.exp(-t(d) * 50)
write("ricochet", x)

# ---------- music: industrial loops ----------
def drum_kit(bpm, bars, pattern_k, pattern_s, pattern_h, bass_notes, lead=None, seed=1):
    beat = 60 / bpm; step = beat / 4
    n_steps = bars * 16
    L = int(SR * step * n_steps)
    mix = np.zeros((L, 2))
    def add(sig, pos, pan=0.0, gain=1.0):
        s = int(pos * SR); e = min(L, s + len(sig))
        g = sig[:e - s] * gain
        mix[s:e, 0] += g * (1 - max(pan, 0)); mix[s:e, 1] += g * (1 + min(pan, 0))
    kd = 0.45
    kick = np.sin(2 * np.pi * (45 + 120 * np.exp(-t(kd) * 25)) * t(kd)) * np.exp(-t(kd) * 7)
    kick = sat(kick * 2.5, 1.2)
    sd = 0.3
    snare = (lp(noise(sd), 0.5) * np.exp(-t(sd) * 14) + np.sin(2 * np.pi * 190 * t(sd)) * np.exp(-t(sd) * 20) * 0.6)
    snare = sat(snare * 1.5)
    hd = 0.06
    hat = (noise(hd) - lp(noise(hd), 0.3)) * np.exp(-t(hd) * 60)
    metal_d = 0.5
    clang = sum(np.sin(2 * np.pi * f * t(metal_d)) for f in [523, 761, 1187, 1659]) * np.exp(-t(metal_d) * 9) * 0.25
    for i in range(n_steps):
        p = i * step
        if pattern_k[i % len(pattern_k)] == "x": add(kick, p, 0, 1.0)
        if pattern_s[i % len(pattern_s)] == "x": add(snare, p, 0.1, 0.7)
        if pattern_s[i % len(pattern_s)] == "c": add(clang, p, -0.3, 0.6)
        if pattern_h[i % len(pattern_h)] == "x": add(hat, p, -0.4, 0.25)
    # bass: saw through lowpass, one note per beat
    for b in range(bars * 4):
        f0 = bass_notes[b % len(bass_notes)]
        bd = beat * 0.95
        ph = (f0 * t(bd)) % 1.0
        saw = 2 * ph - 1 + (2 * ((f0 * 1.005 * t(bd)) % 1.0) - 1)
        bs = lp(saw, 0.08) * np.exp(-t(bd) * 2.5)
        add(sat(bs * 1.5, 1.3), b * beat, 0, 0.55)
    if lead:
        for b in range(bars * 2):
            f0 = lead[b % len(lead)]
            if f0 <= 0: continue
            ld = beat * 1.9
            sq = np.sign(np.sin(2 * np.pi * f0 * t(ld))) * 0.5 + np.sign(np.sin(2 * np.pi * f0 * 1.003 * t(ld))) * 0.5
            ls = lp(sq, 0.06) * np.minimum(1, t(ld) / 0.03) * np.exp(-t(ld) * 1.2)
            add(ls, b * beat * 2, 0.25 * (1 if b % 2 else -1), 0.18)
    # tail wrap for seamless loop
    return mix

E1, G1, A1, D2, C2, B1 = 41.2, 49.0, 55.0, 73.4, 65.4, 61.7
battle = drum_kit(132, 8,
                  "x..x..x.x...x...", "....x.......x..c", "x.x.x.x.x.x.x.xx",
                  [E1, E1, G1, E1, A1, E1, D2, C2],
                  [329.6, 0, 392, 349.2, 329.6, 0, 293.7, 246.9], 1)
write("music_battle", battle)
boss = drum_kit(140, 8,
                "x.x...x.x.x...x.", "....x..c....x.xc", "xxxxxxxxxxxxxxxx",
                [E1, E1, E1, G1, E1, E1, B1, A1],
                [164.8, 174.6, 164.8, 0, 246.9, 233.1, 220, 0], 2)
write("music_boss", boss)
menu = drum_kit(96, 8,
                "x.......x.......", "........c.......", "..x...x...x...x.",
                [E1, E1, C2 / 2 * 2, B1, E1, E1, A1, G1],
                [0, 329.6, 0, 311.1, 0, 293.7, 0, 246.9], 3)
write("music_menu", menu)
print("audio ok")

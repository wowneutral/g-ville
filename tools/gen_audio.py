"""Synthesises all game audio (engine/tyre/siren loops, SFX, 4 radio stations) to OGG."""
import numpy as np, subprocess, os, sys
SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else 'assets/snd'
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(4)

def save(name, x, stereo=False):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * 0.89
    raw = (x * 32767).astype('<i2').tobytes()
    ch = 2 if stereo else 1
    p = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', str(ch), '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', f'{OUT}/{name}.ogg'], input=raw)
    print(name, len(x) / SR / ch)

def t(sec): return np.arange(int(SR * sec)) / SR
def lp(x, a):  # one-pole lowpass, a in (0,1)
    y = np.empty_like(x); s = 0.0
    for i in range(len(x)): s += a * (x[i] - s); y[i] = s
    return y
def lp_fast(x, cutoff):
    # FFT brickwall-ish smooth lowpass
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 / (1 + (f / cutoff) ** 4); return np.fft.irfft(X, len(x))
def bp_fast(x, lo, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= (1 / (1 + (lo / np.maximum(f, 1)) ** 4)) * (1 / (1 + (f / hi) ** 4)); return np.fft.irfft(X, len(x))
def env(n, a, d, curve=4.0):
    e = np.ones(n); ai = int(a * SR); e[:ai] = np.linspace(0, 1, ai) if ai else 1
    e[ai:] = np.exp(-np.arange(n - ai) / SR / max(d, 1e-4) * curve / 4); return e

# ---------------- engine loop: exactly 1s, base 40 Hz (V8 burble) -----------------
tt = t(1.0); f0 = 40.0
x = np.zeros_like(tt)
for h in range(1, 40):
    amp = 1.0 / (h ** 0.9) * (1.6 if h % 4 == 0 else 1.0) * (1.25 if h % 2 == 0 else 0.8)
    x += amp * np.sin(2 * np.pi * f0 * h * tt + rng.random() * 6.28)
fire = (np.sin(2 * np.pi * f0 * 2 * tt) > 0.6).astype(float)
noise = rng.standard_normal(len(tt)); noise = np.roll(noise, 0)
x += lp_fast(noise, 2500) * (0.4 + 0.8 * fire) * 0.5
x = np.tanh(x * 1.3)
save('engine', x)
# ---------------- tyre squeal loop 2s (seamless via circular FFT filtering) -----------------
n = rng.standard_normal(SR * 2)
sq = bp_fast(n, 900, 2600) * 1.2 + bp_fast(n, 2600, 3400) * 0.5
sq *= 1 + 0.35 * np.sin(2 * np.pi * 3 * t(2.0))
save('skid', sq)
# ---------------- wind loop 3s -----------------
save('wind', bp_fast(rng.standard_normal(SR * 3), 150, 900))
# ---------------- city ambience 8s -----------------
a = lp_fast(rng.standard_normal(SR * 8), 300) * 1.0 + bp_fast(rng.standard_normal(SR * 8), 1800, 5000) * 0.05
tt = t(8.0)
for k in range(5):
    c = rng.uniform(0.5, 7.5); a += np.exp(-((tt - c) / 0.6) ** 2) * bp_fast(rng.standard_normal(len(tt)), 200, 700) * 0.5
save('city', a)
# ---------------- siren 4s wail -----------------
tt = t(4.0); fr = 950 + 420 * np.sin(2 * np.pi * tt / 4.0 - np.pi / 2)
ph = 2 * np.pi * np.cumsum(fr) / SR
s = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph)
save('siren', np.tanh(s * 1.4))
# ---------------- horn -----------------
tt = t(0.7); h = np.sign(np.sin(2 * np.pi * 349 * tt)) * 0.5 + np.sign(np.sin(2 * np.pi * 440 * tt)) * 0.5
h = lp_fast(h, 2200) * env(len(tt), 0.01, 0.65, 0.5)
save('horn', h)
# ---------------- crash / punch / explosion / door / pickup -----------------
tt = t(1.2); n = rng.standard_normal(len(tt))
cr = bp_fast(n, 300, 6000) * env(len(tt), 0.002, 0.35)
for f in [420, 730, 1290, 2210]: cr += np.sin(2 * np.pi * f * tt) * env(len(tt), 0.001, 0.25) * 0.25
cr += lp_fast(n, 180) * env(len(tt), 0.002, 0.5) * 2
save('crash', cr)
tt = t(0.35); pn = lp_fast(rng.standard_normal(len(tt)), 900) * env(len(tt), 0.001, 0.08) * 2 + np.sin(2 * np.pi * 90 * tt) * env(len(tt), 0.001, 0.12)
save('punch', pn)
tt = t(3.5); n = rng.standard_normal(len(tt))
ex = lp_fast(n, 220) * env(len(tt), 0.003, 1.8) * 3 + bp_fast(n, 600, 4000) * env(len(tt), 0.001, 0.4) + np.sin(2 * np.pi * 38 * tt) * env(len(tt), 0.002, 0.9) * 1.5
save('explosion', np.tanh(ex))
tt = t(0.4); save('door', lp_fast(rng.standard_normal(len(tt)), 1400) * env(len(tt), 0.001, 0.07) + np.sin(2 * np.pi * 120 * tt) * env(len(tt), 0.001, 0.1))
tt = t(0.5); save('pickup', np.sin(2 * np.pi * (880 + 880 * tt) * tt) * env(len(tt), 0.005, 0.25))
tt = t(1.4); save('whoosh', bp_fast(rng.standard_normal(len(tt)), 200, 2500) * np.sin(np.pi * tt / 1.4) ** 2)
tt = t(0.6); n = rng.standard_normal(len(tt))
save('gun_pistol', bp_fast(n, 200, 9000) * env(len(tt), 0.0005, 0.09) * 1.5 + lp_fast(n, 300) * env(len(tt), 0.001, 0.25) * 3 + np.sin(2*np.pi*95*tt) * env(len(tt), 0.001, 0.12))
tt = t(0.5); n = rng.standard_normal(len(tt))
save('gun_rifle', bp_fast(n, 400, 12000) * env(len(tt), 0.0004, 0.06) * 1.5 + lp_fast(n, 500) * env(len(tt), 0.001, 0.18) * 2.5 + np.sin(2*np.pi*140*tt) * env(len(tt), 0.001, 0.08))
tt = t(2.5)
pas = sum(np.sin(2 * np.pi * f * tt) * env(len(tt), 0.01, 1.2) for f in [523.25, 659.25, 783.99, 1046.5])
save('passed', pas)

# ---------------- radio stations ----------------
def kick(dur=0.45, f1=150, f2=42):
    tt = t(dur); f = f2 + (f1 - f2) * np.exp(-tt * 28); return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(tt), 0.001, dur * 0.7)
def snare(dur=0.25, tone=190):
    tt = t(dur); return (bp_fast(rng.standard_normal(len(tt)), 1200, 8000) * 0.8 + np.sin(2 * np.pi * tone * tt) * 0.5) * env(len(tt), 0.001, dur * 0.5)
def hat(dur=0.06):
    tt = t(dur); return bp_fast(rng.standard_normal(len(tt)), 7000, 15000) * env(len(tt), 0.0005, dur * 0.6)
def clap():
    tt = t(0.22); n = bp_fast(rng.standard_normal(len(tt)), 900, 5000); e = np.zeros(len(tt))
    for o in [0, 0.012, 0.024]: e[int(o * SR):] += np.exp(-np.arange(len(tt) - int(o * SR)) / SR / 0.05)
    return n * e
def b808(dur, f, slide_to=None, dist=2.5):
    tt = t(dur); fr = np.full(len(tt), f) if slide_to is None else f + (slide_to - f) * np.clip(tt / 0.12, 0, 1)
    x = np.sin(2 * np.pi * np.cumsum(fr) / SR) * env(len(tt), 0.003, dur * 0.9, 2.5)
    return np.tanh(x * dist)
def cowbell(dur, f):
    tt = t(dur); x = (np.sign(np.sin(2 * np.pi * f * tt)) + np.sign(np.sin(2 * np.pi * f * 1.48 * tt))) * 0.5
    return bp_fast(x, 400, 5000) * env(len(tt), 0.001, dur * 0.4)
def saw(dur, f, det=0.0):
    tt = t(dur); x = 2 * ((f * tt) % 1) - 1
    if det: x = 0.5 * x + 0.5 * (2 * ((f * (1 + det) * tt) % 1) - 1)
    return x
def ep(dur, f):  # electric piano-ish
    tt = t(dur); return (np.sin(2 * np.pi * f * tt + 1.5 * np.sin(2 * np.pi * f * 2 * tt) * np.exp(-tt * 3)) * env(len(tt), 0.004, dur * 0.8, 3))
def place(buf, x, at, gain=1.0):
    i = int(at * SR); j = min(len(buf), i + len(x));
    if i < len(buf): buf[i:j] += x[:j - i] * gain
def midi(n): return 440 * 2 ** ((n - 69) / 12)

def phonk():
    bpm = 132; b = 60 / bpm; bars = 24; L = bars * 4 * b; buf = np.zeros(int(L * SR))
    mel = [72, 72, 75, 72, 70, 72, 67, 70, 72, 72, 75, 77, 75, 72, 70, 67]
    bassn = [36, 36, 39, 34]
    for bar in range(bars):
        t0 = bar * 4 * b
        for k in [0, 1.5, 2.5, 3.25]: place(buf, kick(), t0 + k * b, 1.0)
        for k in [1, 3]: place(buf, clap(), t0 + k * b, 0.7); place(buf, snare(), t0 + k * b, 0.5)
        for k in range(16): place(buf, hat(0.04 if k % 2 else 0.07), t0 + k * b / 4, 0.25 if k % 2 else 0.4)
        bn = midi(bassn[bar % 4])
        place(buf, b808(b * 1.5, bn, dist=3.5), t0, 0.9); place(buf, b808(b * 1.0, bn, dist=3.5), t0 + 1.5 * b, 0.9); place(buf, b808(b * 1.5, bn * 1.5, bn, 3.5), t0 + 2.5 * b, 0.8)
        if bar >= 4:
            for i in range(16): place(buf, cowbell(b / 4 * 1.2, midi(mel[(i + bar * 3) % 16])), t0 + i * b / 4, 0.32)
    return buf
def synthwave():
    bpm = 100; b = 60 / bpm; bars = 20; L = bars * 4 * b; buf = np.zeros(int(L * SR))
    chords = [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]]
    for bar in range(bars):
        t0 = bar * 4 * b; ch = chords[(bar // 2) % 4]
        for k in range(4): place(buf, kick(0.4, 120, 45), t0 + k * b, 0.9)
        for k in [1, 3]: place(buf, snare(0.5, 180), t0 + k * b, 0.6)
        for k in range(8): place(buf, hat(0.05), t0 + k * b / 2 + b / 4, 0.25)
        pad = sum(lp_fast(saw(4 * b, midi(n), 0.006), 1800) for n in ch) * env(int(4 * b * SR), 0.4, 6, 1)
        place(buf, pad, t0, 0.18)
        for i in range(16):
            n = ch[i % 3] + 12 * (1 + (i // 3) % 2); place(buf, lp_fast(saw(b / 4, midi(n)), 3500) * env(int(b / 4 * SR), 0.002, b / 5), t0 + i * b / 4, 0.12)
        for k in range(8): place(buf, lp_fast(saw(b / 2, midi(ch[0] - 24)), 600) * env(int(b / 2 * SR), 0.002, b / 2), t0 + k * b / 2, 0.35)
    return buf
def trap():
    bpm = 142; b = 60 / bpm; bars = 24; L = bars * 4 * b; buf = np.zeros(int(L * SR))
    notes = [38, 38, 41, 36]
    for bar in range(bars):
        t0 = bar * 4 * b
        for k in [0, 2.75]: place(buf, kick(0.5, 160, 40), t0 + k * b, 1.0)
        place(buf, clap(), t0 + 2 * b, 0.8)
        for k in range(16):
            place(buf, hat(), t0 + k * b / 4, 0.35)
            if bar % 2 == 1 and k >= 12:
                for r in range(3): place(buf, hat(0.03), t0 + k * b / 4 + r * b / 12, 0.25)
        n = midi(notes[bar % 4])
        place(buf, b808(b * 2.5, n, dist=1.8), t0, 1.0); place(buf, b808(b * 1.2, n * 1.335, n, 1.8), t0 + 2.75 * b, 0.9)
        if bar >= 2:
            bell = [74, 77, 81, 79, 77, 74, 72, 74]
            for i, m in enumerate(bell): place(buf, ep(b / 2, midi(m)) * 0.6, t0 + i * b / 2, 0.22)
    return buf
def lofi():
    bpm = 78; b = 60 / bpm; bars = 16; L = bars * 4 * b; buf = np.zeros(int(L * SR))
    chords = [[62, 65, 69, 72], [60, 64, 67, 71], [57, 60, 64, 67], [59, 62, 65, 69]]
    for bar in range(bars):
        t0 = bar * 4 * b; ch = chords[bar % 4]
        for k in [0, 2.5]: place(buf, kick(0.4, 110, 45), t0 + k * b + 0.02, 0.8)
        for k in [1, 3]: place(buf, snare(0.18, 220) * 0.7, t0 + k * b + 0.03, 0.5)
        for k in range(8): place(buf, hat(0.03), t0 + k * b / 2 + (0.04 if k % 2 else 0), 0.18)
        for i, n in enumerate(ch): place(buf, ep(3.5 * b, midi(n)), t0 + i * 0.03, 0.16)
        place(buf, lp_fast(np.sin(2 * np.pi * midi(ch[0] - 24) * t(4 * b)), 300) * env(int(4 * b * SR), 0.01, 4 * b, 2), t0, 0.5)
    crackle = (rng.random(len(buf)) > 0.9993) * rng.standard_normal(len(buf)) * 0.6 + lp_fast(rng.standard_normal(len(buf)), 3000) * 0.015
    return lp_fast(buf, 5000) + crackle
for nm, fn in [('radio_phonk', phonk), ('radio_wave', synthwave), ('radio_trap', trap), ('radio_lofi', lofi)]:
    x = fn(); x = np.tanh(x * 0.9)
    st = np.stack([x, np.roll(x, 90)], 1).reshape(-1)
    save(nm, st, stereo=True)

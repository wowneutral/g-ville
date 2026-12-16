"""Extra synthesized audio for the Pizzaplex free-roam game (all procedural, no samples)."""
import numpy as np, subprocess, os, sys
SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else 'assets/snd'
rng = np.random.default_rng(11)

def save(name, x):
    x = np.asarray(x, dtype=np.float64); x = x / (np.max(np.abs(x)) or 1) * 0.89
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', f'{OUT}/{name}.ogg'], input=(x * 32767).astype('<i2').tobytes())
    print(name, round(len(x) / SR, 2))
def t(s): return np.arange(int(SR * s)) / SR
def lpf(x, c):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR); X *= 1 / (1 + (f / c) ** 4); return np.fft.irfft(X, len(x))
def bpf(x, lo, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR); X *= (1 / (1 + (lo / np.maximum(f, 1)) ** 4)) / (1 + (f / hi) ** 4); return np.fft.irfft(X, len(x))
def ex(n, d): return np.exp(-np.arange(n) / SR / d)
def reverb(x, rt=1.2, mix=0.35):
    n = int(SR * rt); ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR / (rt / 5)); ir = lpf(ir, 5000)
    y = np.convolve(x, ir)[:len(x) + n] * 0.03; y[:len(x)] += x * (1 - mix) / 0.03 * 0.03; return y

# footstep on tile (player)
tt = t(0.25); n = len(tt)
x = bpf(rng.standard_normal(n), 200, 3500) * ex(n, 0.03) + np.sin(2 * np.pi * 85 * tt) * ex(n, 0.04) * 0.8
save('step', reverb(x, 0.6, 0.3))
# heavy animatronic step: thud + metal clank
tt = t(0.6); n = len(tt)
clank = sum(np.sin(2 * np.pi * f * tt + rng.random() * 6) * ex(n, 0.08 + 0.05 * rng.random()) for f in [620, 913, 1480, 2210]) * 0.25
x = np.sin(2 * np.pi * 55 * tt) * ex(n, 0.09) * 1.5 + bpf(rng.standard_normal(n), 80, 900) * ex(n, 0.05) + clank
save('astep', reverb(x, 1.4, 0.45))
# servo whirr (loopable 1 s)
tt = t(1.0); n = len(tt)
f = 180 + 40 * np.sin(2 * np.pi * 3 * tt)
ph = np.cumsum(2 * np.pi * f / SR)
x = (np.sign(np.sin(ph)) * 0.3 + np.sin(ph * 2) * 0.4 + np.sin(ph * 3.01) * 0.2) * (0.6 + 0.4 * np.sin(2 * np.pi * 4 * tt))
x = bpf(x + rng.standard_normal(n) * 0.1, 120, 4000)
save('servo', x)
# heartbeat loop (~72 bpm, 0.83 s)
tt = t(0.83); n = len(tt); x = np.zeros(n)
for off, a in [(0.0, 1.0), (0.22, 0.7)]:
    i = int(off * SR); m = n - i; k = np.arange(m) / SR
    x[i:] += np.sin(2 * np.pi * (48 + 20 * np.exp(-k * 30)) * k) * np.exp(-k / 0.07) * a
save('heart', lpf(x, 200))
# breathing (ragged, scared) 2.6 s
tt = t(2.6); n = len(tt)
envb = np.clip(np.sin(2 * np.pi * tt / 1.3), 0, None) ** 1.5 * (0.6 + 0.4 * (np.sin(2 * np.pi * tt / 2.6) > 0))
x = bpf(rng.standard_normal(n), 400, 2500) * envb
save('breath', x)
# breaker lever clunk + electrical buzz
tt = t(1.2); n = len(tt)
x = np.sin(2 * np.pi * 70 * tt) * ex(n, 0.05) * 1.2 + bpf(rng.standard_normal(n), 1500, 7000) * ex(n, 0.02)
buzz = np.sign(np.sin(2 * np.pi * 120 * tt)) * 0.25 * (tt > 0.1) * ex(n, 0.6)
save('breaker', reverb(x + buzz, 1.0, 0.4))
# generator hum loop
tt = t(2.0); n = len(tt)
x = sum(np.sin(2 * np.pi * 60 * h * tt) / h for h in range(1, 9)) + bpf(rng.standard_normal(n), 200, 1200) * 0.3
save('generator', x * (0.8 + 0.2 * np.sin(2 * np.pi * 7 * tt)))
# music box: Toreador March (Bizet, 1875 - public domain) - the classic animatronic tune
notes = [('C5', .5), ('D5', .25), ('C5', .25), ('A4', .5), ('A4', .5), ('A4', .25), ('G4', .25), ('A4', .25), ('A#4', .25), ('A4', 1.0),
         ('A#4', .5), ('G4', .25), ('C5', .25), ('A4', 1.0), ('F4', .5), ('D4', .25), ('G4', .25), ('C4', 1.0),
         ('C5', .5), ('D5', .25), ('C5', .25), ('A4', .5), ('A4', .5), ('A4', .25), ('G4', .25), ('A4', .25), ('A#4', .25), ('A4', 1.0), ('E5', 1.0), ('F5', 1.5)]
N = {'C': -9, 'C#': -8, 'D': -7, 'D#': -6, 'E': -5, 'F': -4, 'F#': -3, 'G': -2, 'G#': -1, 'A': 0, 'A#': 1, 'B': 2}
def hz(nm): return 440 * 2 ** ((N[nm[:-1]] + (int(nm[-1]) - 4) * 12) / 12)
beat = 0.42; total = sum(d for _, d in notes) * beat + 2.0
y = np.zeros(int(total * SR)); pos = 0.0
for nm, d in notes:
    f = hz(nm) * 2; i = int(pos * SR); m = int(1.8 * SR); k = np.arange(m) / SR
    tone = (np.sin(2 * np.pi * f * k) + 0.5 * np.sin(2 * np.pi * f * 2.76 * k) * np.exp(-k * 9) + 0.25 * np.sin(2 * np.pi * f * 5.4 * k) * np.exp(-k * 14)) * np.exp(-k * 2.6)
    tone *= 1 + 0.003 * np.sin(2 * np.pi * 5 * k)
    y[i:i + m] += tone[:len(y) - i]; pos += d * beat
save('musicbox', reverb(y, 2.2, 0.5))
# pizzaplex ambience: HVAC drone + distant ride hum + rare clanks (8 s loop)
tt = t(8.0); n = len(tt)
x = lpf(rng.standard_normal(n), 160) * 2.0 + np.sin(2 * np.pi * 49 * tt) * 0.25 + np.sin(2 * np.pi * 98.3 * tt) * 0.12
for c in [1.7, 5.3]:
    i = int(c * SR); m = int(0.9 * SR); k = np.arange(m) / SR
    x[i:i + m] += sum(np.sin(2 * np.pi * f * k) * np.exp(-k * 4) for f in [410, 733, 1180]) * 0.12
save('pz_amb', x)
# jumpscare: distorted animatronic scream (layered saw sweep + noise)
tt = t(1.6); n = len(tt)
f = 260 + 900 * np.exp(-tt * 3) + 60 * np.sin(2 * np.pi * 31 * tt)
ph = np.cumsum(2 * np.pi * f / SR)
x = (2 * (ph / (2 * np.pi) % 1) - 1) + 0.6 * np.sign(np.sin(ph * 1.5)) + rng.standard_normal(n) * 0.8
x = np.tanh(x * 3) * np.minimum(1, tt * 40) * np.exp(-np.maximum(0, tt - 1.0) * 6)
save('ascream', bpf(x, 150, 9000))
# locker creak
tt = t(0.8); n = len(tt)
f = 300 + 200 * np.sin(2 * np.pi * 1.3 * tt) + rng.standard_normal(n).cumsum() * 0.5
ph = np.cumsum(2 * np.pi * f / SR)
x = bpf(np.sign(np.sin(ph)) * (rng.random(n) > 0.6), 600, 4000) * np.sin(np.pi * tt / 0.8) + np.sin(2 * np.pi * 90 * tt) * ex(n, 0.06) * (tt > 0.7)
save('locker', x)
# 6 AM chime
tt = t(4.0); n = len(tt); y = np.zeros(n)
for i, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
    s = int(i * 0.45 * SR); k = np.arange(n - s) / SR
    y[s:] += (np.sin(2 * np.pi * f * k) + 0.3 * np.sin(2 * np.pi * f * 2.01 * k)) * np.exp(-k * 1.2)
save('chime', reverb(y, 2.0, 0.4))

# ---------------------------------------------------------------- v2 horror pass
def load_ogg(n):
    raw = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', f'{OUT}/{n}.ogg', '-f', 's16le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True).stdout
    return np.frombuffer(raw, dtype='<i2').astype(np.float64) / 32768.0
def fit(x, n): y = np.zeros(n); y[:min(n, len(x))] = x[:n]; return y
def resample(x, f):
    idx = np.arange(0, len(x) - 1, f); i0 = idx.astype(int); fr = idx - i0
    return x[i0] * (1 - fr) + x[np.minimum(i0 + 1, len(x) - 1)] * fr
# JUMPSCARE: sub hit + metal shriek sweep + distorted animatronic roar + human screams + static burst
L = 2.2; n = int(SR * L); tt = t(L)
sub = np.sin(2 * np.pi * (70 * np.exp(-tt * 4) + 28) * tt) * np.exp(-tt * 2.5) * 1.6
f = 1800 + 2600 * np.sin(np.pi * np.minimum(tt / 0.9, 1.0)) + 300 * np.sin(2 * np.pi * 23 * tt)
ph = np.cumsum(2 * np.pi * f / SR)
shriek = (np.sin(ph) + 0.6 * np.sin(ph * 1.51) + 0.4 * np.sin(ph * 2.37)) * np.exp(-np.maximum(0, tt - 1.2) * 4) * 0.7
roar_f = 110 + 60 * np.sin(2 * np.pi * 17 * tt) + 40 * rng.standard_normal(n).cumsum() / np.sqrt(np.arange(1, n + 1))
rph = np.cumsum(2 * np.pi * roar_f / SR)
roar = np.tanh((2 * (rph / (2 * np.pi) % 1) - 1) * 4 + rng.standard_normal(n) * 0.9) * np.exp(-np.maximum(0, tt - 1.4) * 5)
scr = fit(load_ogg('scream1'), n) * 0.9 + fit(resample(load_ogg('scream2'), 0.85), n) * 0.7 + fit(load_ogg('ascream'), n) * 0.8
static_ = bpf(rng.standard_normal(n), 800, 10000) * (np.exp(-tt * 10) + 0.4 * (np.sin(2 * np.pi * 9 * tt) > 0.3) * np.exp(-tt * 1.5))
x = sub + shriek + roar * 0.8 + scr + static_ * 0.6
x = np.tanh(x * 2.2) * np.minimum(1, tt * 200)
x = (np.round(x * 24) / 24) * 0.5 + x * 0.5     # bit-crush grit
save('jumpscare', x)
# STING: when an animatronic spots you - dissonant string cluster + metal scrape
L = 2.5; n = int(SR * L); tt = t(L); x = np.zeros(n)
for f0 in [311.1, 329.6, 349.2, 466.2, 493.9, 622.3]:
    vib = 1 + 0.006 * np.sin(2 * np.pi * (5 + rng.random()) * tt)
    phs = np.cumsum(2 * np.pi * f0 * vib / SR)
    saw = sum(np.sin(phs * h) / h for h in range(1, 12))
    x += saw * np.minimum(1, tt * 30) * np.exp(-tt * 1.1)
x += bpf(rng.standard_normal(n), 2000, 7000) * np.exp(-tt * 3) * 0.8
save('sting', reverb(np.tanh(x * 0.6), 1.6, 0.4))
# CHASE loop (4 s): pounding low drum + heartbeat + ticking metal + rising drone
L = 4.0; n = int(SR * L); tt = t(L); x = np.zeros(n)
for k in range(8):
    i = int(k * 0.5 * SR); m = int(0.35 * SR); kk = np.arange(m) / SR
    x[i:i + m] += np.sin(2 * np.pi * (60 * np.exp(-kk * 20) + 40) * kk) * np.exp(-kk * 9) * 1.4
for k in range(16):
    i = int(k * 0.25 * SR + 0.125 * SR); m = int(0.05 * SR)
    if i + m < n: x[i:i + m] += bpf(rng.standard_normal(m), 3000, 9000) * np.exp(-np.arange(m) / SR * 80) * 0.5
drone = sum(np.sin(2 * np.pi * f * tt + rng.random()) for f in [55, 55.7, 82.4, 110.3]) * 0.25
x += drone * (0.6 + 0.4 * np.sin(2 * np.pi * tt / 4.0))
save('chase', x)
# WHISPER / breathing behind you (Backrooms + Pizzaplex ambience)
L = 3.0; n = int(SR * L); tt = t(L)
x = bpf(rng.standard_normal(n), 1500, 6000) * (0.5 + 0.5 * np.sin(2 * np.pi * 3.1 * tt) * np.sin(2 * np.pi * 0.7 * tt)) * np.sin(np.pi * tt / L)
save('whisper', reverb(x, 1.2, 0.4))

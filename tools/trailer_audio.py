"""Mixes the trailer soundtrack: narrator + character VO, intro pad, phonk drop, synced SFX."""
import numpy as np, subprocess, tempfile, os
SR = 44100
SND = '/home/claude/g-ville/assets/snd'
OUT = '/tmp/claude-0/-home-claude/2ab8cafc-6f9d-5af2-b9c6-12af3aaef620/scratchpad/trailer_audio.wav'
L = 72.6
mix = np.zeros((int(L * SR), 2))

def load(path):
    raw = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', path, '-f', 's16le', '-ac', '2', '-ar', str(SR), '-'], capture_output=True).stdout
    return np.frombuffer(raw, dtype='<i2').reshape(-1, 2).astype(np.float64) / 32768.0

from kokoro_onnx import Kokoro
import soundfile as sf
_K = Kokoro('/opt/kokoro/kokoro-v1.0.onnx', '/opt/kokoro/voices-v1.0.bin')
def tts(v, text):
    voice, speed, filt = v
    audio, sr = _K.create(text, voice=voice, speed=speed, lang='en-gb' if voice.startswith('b') else 'en-us')
    with tempfile.NamedTemporaryFile(suffix='.wav') as a_, tempfile.NamedTemporaryFile(suffix='.wav') as b_:
        sf.write(a_.name, audio, sr)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', a_.name, '-af', filt + ',loudnorm=I=-14', '-ar', str(SR), '-ac', '2', b_.name])
        return load(b_.name)

def place(x, at, gain=1.0, fade_out=0.0):
    i = int(at * SR); j = min(len(mix), i + len(x))
    if i >= len(mix): return
    seg = x[:j - i].copy() * gain
    if fade_out > 0:
        n = min(len(seg), int(fade_out * SR)); seg[-n:] *= np.linspace(1, 0, n)[:, None]
    mix[i:j] += seg

def pitch(x, f):
    idx = np.arange(0, len(x) - 1, f); i0 = idx.astype(int); fr = (idx - i0)[:, None]
    return x[i0] * (1 - fr) + x[np.minimum(i0 + 1, len(x) - 1)] * fr

def loop(x, sec):
    n = int(sec * SR); reps = n // len(x) + 1; return np.tile(x, (reps, 1))[:n]

NAR = ('bm_george', 0.82, 'asetrate=24000*0.9,aresample=44100,bass=g=6,aecho=0.8:0.7:60:0.16')
GL = ('am_michael', 1.0, 'equalizer=f=180:t=q:w=1:g=2')
LA = ('am_puck', 1.08, 'equalizer=f=3000:t=q:w=1:g=2')
PH = ('am_echo', 1.0, 'highpass=f=300,lowpass=f=3400,acrusher=bits=10:mix=0.25,aecho=0.6:0.4:30:0.2')
LB = ('am_puck', 0.95, 'asetrate=24000*0.86,aresample=44100,acrusher=bits=8:mix=0.35,aecho=0.8:0.7:45:0.3')
# --- intro pad (from the synthwave station, slowed + lowpassed) ---
wave = load(f'{SND}/radio_wave.ogg')
pad = pitch(wave[:int(30 * SR)], 0.75)[:int(21 * SR)]
X = np.fft.rfft(pad, axis=0); fq = np.fft.rfftfreq(len(pad), 1 / SR); X *= (1 / (1 + (fq / 900) ** 4))[:, None]; pad = np.fft.irfft(X, len(pad), axis=0)
env = np.minimum(1, np.arange(len(pad)) / SR / 3.0)[:, None]; pad *= env
place(pad, 0.0, 0.55, fade_out=0.8)
# riser into the drop
tt = np.arange(int(2.5 * SR)) / SR
rs = np.random.default_rng(1).standard_normal(len(tt)) * (tt / 2.5) ** 2
place(np.stack([rs, rs], 1), 18.0, 0.18)
# --- voices ---
for at, v, text, gain in [(1.4, NAR, 'Gainesville, Florida.', 1.0), (5.6, NAR, 'Home of the Gators.', 1.0), (9.3, NAR, 'And two guys who should not be left unsupervised.', 1.0),
                         (13.2, GL, "Yo Laith, I'm finally back in the Ville.", 1.1), (17.2, LA, 'Bro, you drive like my grandma.', 1.1),
                         (46.6, NAR, 'Fall through the floor.', 1.1), (53.6, PH, 'Hello, hello? Uh, welcome to your first night at the Pizza-plex.', 1.0),
                         (60.9, LB, 'PHONK. MODE. ACTIVATED.', 1.2), (65.0, NAR, 'G-Vill.', 1.25), (69.6, NAR, 'Out now.', 1.2)]:
    place(tts(v, text), at, gain)
# --- the drop: phonk ---
ph = load(f'{SND}/radio_phonk.ogg')
ph = loop(ph, 30.5)
place(ph[:int(25.5 * SR)], 20.5, 0.8, fade_out=0.3)
place(loop(ph, 3.0), 60.6, 0.85, fade_out=0.6)
# --- sfx ---
eng = load(f'{SND}/engine.ogg'); boom = load(f'{SND}/explosion.ogg'); skid = load(f'{SND}/skid.ogg'); siren = load(f'{SND}/siren.ogg')
gun = load(f'{SND}/gun_pistol.ogg'); whoosh = load(f'{SND}/whoosh.ogg'); crash = load(f'{SND}/crash.ogg')
rev = np.concatenate([pitch(loop(eng, 0.4), 0.7 + k * 0.05) for k in range(14)])
place(rev, 20.5, 0.45, fade_out=1.0)
place(whoosh, 20.3, 0.6)
place(loop(skid, 1.8), 26.9, 0.5, fade_out=0.4)
place(loop(siren, 5.0), 30.0, 0.35, fade_out=0.6); place(pitch(loop(siren, 6.0), 1.03), 30.2, 0.25, fade_out=0.6)
place(pitch(boom, 1.5), 36.0, 0.9); place(whoosh, 35.8, 0.5)
place(boom, 38.8, 1.0); place(crash, 38.85, 0.5)
for k in range(10): place(gun, 42.1 + k * 0.33, 0.55)
stat = load(f'{SND}/static.ogg'); hum = load(f'{SND}/hum.ogg'); laugh = load(f'{SND}/laugh.ogg'); growl = load(f'{SND}/growl.ogg')
place(stat[:int(0.5 * SR)], 45.9, 0.6); place(loop(hum, 6.8), 46.0, 0.5, fade_out=0.5)
for at in [48.6, 50.0, 51.4]: place(stat[:int(0.25 * SR)], at, 0.5); place(whoosh, at - 0.1, 0.4)
place(load(f'{SND}/wind.ogg')[:int(1.4 * SR)], 48.6, 0.5, fade_out=0.3)
mb = load(f'{SND}/musicbox.ogg'); place(mb[:int(6.2 * SR)], 53.0, 0.55, fade_out=0.6)
place(load(f'{SND}/pz_amb.ogg')[:int(6.0 * SR)], 53.0, 0.5)
ch = load(f'{SND}/chase.ogg'); place(ch[:int(2.8 * SR)], 56.5, 0.7)
ast = load(f'{SND}/astep.ogg')
for k in range(5): place(ast, 57.1 + k * 0.45, 0.55 + k * 0.08)
place(load(f'{SND}/sting.ogg'), 56.6, 0.45)
place(load(f'{SND}/jumpscare.ogg'), 59.3, 1.3)
place(pitch(growl, 0.8), 60.7, 0.8); place(pitch(laugh, 0.85), 61.6, 0.6)
for k in range(14): place(load(f'{SND}/gun_rifle.ogg'), 61.0 + k * 0.12, 0.35)
place(pitch(boom, 0.7), 63.4, 1.0); place(crash, 63.4, 0.4)
outro = pitch(wave[:int(14 * SR)], 0.75)[:int(9 * SR)]
place(outro * np.minimum(1, np.arange(len(outro)) / SR / 1.5)[:, None], 63.6, 0.5, fade_out=2.0)
# master: soft clip + normalise
mix = np.tanh(mix * 1.1)
mix /= max(1e-6, np.max(np.abs(mix))) / 0.92
raw = (mix * 32767).astype('<i2').tobytes()
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', '-', OUT], input=raw)
print('wrote', OUT)

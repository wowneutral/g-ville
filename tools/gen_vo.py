"""Voices every spoken line in the game with Kokoro-82M (Apache-2.0, ONNX; runs locally on CPU).
Files are assets/vo/<md5(text)>.ogg, which audio.gd's voice() looks up.
Cast: Glenn = am_michael, Laith = am_puck, Narrator = bm_george, Phone guy = am_echo, Laith-Bot = am_puck (Laith, pitched down + bit-crushed)."""
import re, hashlib, subprocess, os, sys, glob
import soundfile as sf
from kokoro_onnx import Kokoro
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
out = os.path.join(ROOT, 'assets/vo'); os.makedirs(out, exist_ok=True)
force = '--force' in sys.argv
lines = []
for f in glob.glob(os.path.join(ROOT, 'scripts/*.gd')):
    src = open(f).read()
    lines += re.findall(r'\["(Glenn|Laith)", "((?:[^"\\]|\\.)*)"\]', src)
    lines += re.findall(r'say\("(Glenn|Laith|Laith-Bot|Phone|Narrator)", "((?:[^"\\]|\\.)*)"\)', src)
pz = open(os.path.join(ROOT, 'scripts/pizzaplex.gd')).read()
block = pz[pz.index('const PHONE'):pz.index('func _phone')]
lines += [('Phone', t) for t in re.findall(r'"((?:[^"\\]|\\.)+)"', block)]
VO = {'Glenn': ('am_michael', 1.0, 'equalizer=f=180:t=q:w=1:g=2'), 'Laith': ('am_puck', 1.08, 'equalizer=f=3000:t=q:w=1:g=2'),
      'Narrator': ('bm_george', 0.88, 'asetrate=24000*0.92,aresample=44100,bass=g=5'), 'Phone': ('am_echo', 1.0, 'highpass=f=300,lowpass=f=3400,acrusher=bits=10:mix=0.25,aecho=0.6:0.4:30:0.2'),
      'Laith-Bot': ('am_puck', 0.95, 'asetrate=24000*0.86,aresample=44100,acrusher=bits=8:mix=0.35,aecho=0.8:0.7:45:0.3')}
k = Kokoro('/opt/kokoro/kokoro-v1.0.onnx', '/opt/kokoro/voices-v1.0.bin')
n = 0; seen = set()
for who, text in lines:
    text = text.replace("\\'", "'")
    key = hashlib.md5(text.encode()).hexdigest()
    if key in seen: continue
    seen.add(key)
    dst = f'{out}/{key}.ogg'
    if os.path.exists(dst) and not force: continue
    spoken = re.sub(r'\(.*?\)', '', text).strip()
    if not spoken or text.startswith('(text)'): continue
    voice, speed, filt = VO[who]
    audio, sr = k.create(spoken.replace('Pizzaplex', 'Pizza-plex').replace('Ville', 'Vill'), voice=voice, speed=speed, lang='en-gb' if voice.startswith('b') else 'en-us')
    tmp = '/tmp/_vo.wav'; sf.write(tmp, audio, sr)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-af', filt + ',loudnorm=I=-16', '-ar', '44100', '-c:a', 'libvorbis', '-q:a', '5', dst])
    n += 1
print('voiced', n, 'unique lines', len(seen))

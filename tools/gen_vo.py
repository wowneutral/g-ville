import re, hashlib, subprocess, os, sys, tempfile
src = open('/home/claude/gville/scripts/missions.gd').read()
lines = re.findall(r'\["(Glenn|Laith)", "((?:[^"\\]|\\.)*)"\]', src)
extra = [l.split('|', 1) for l in sys.argv[1:]]
VO = {'Glenn': ('/opt/voices/en-us-ryan-high.onnx', '1.0', 'equalizer=f=200:t=q:w=1:g=2'),
      'Laith': ('/opt/voices/en-us-danny-low.onnx', '0.88', 'asetrate=16000*1.06,aresample=44100,equalizer=f=3000:t=q:w=1:g=3'),
      'Narrator': ('/opt/voices/en-gb-alan-low.onnx', '1.15', 'asetrate=16000*0.9,aresample=44100,bass=g=6,aecho=0.8:0.6:40:0.15')}
out = '/home/claude/gville/assets/vo'
n = 0
for who, text in lines + [tuple(e) for e in extra]:
    text = text.replace("\\'", "'")
    key = hashlib.md5(text.encode()).hexdigest()
    dst = f'{out}/{key}.ogg'
    if os.path.exists(dst): continue
    spoken = re.sub(r'\(.*?\)', '', text).strip()
    if not spoken or text.startswith('(text)'): continue
    model, ls, filt = VO[who]
    with tempfile.NamedTemporaryFile(suffix='.wav') as tf:
        subprocess.run(['python3', '-m', 'piper', '-m', model, '-f', tf.name, '--length-scale', ls], input=spoken.encode(), capture_output=True)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tf.name, '-af', filt + ',loudnorm=I=-16', '-ar', '44100', '-c:a', 'libvorbis', '-q:a', '5', dst])
    n += 1
print('voiced', n, 'of', len(lines) + len(extra))

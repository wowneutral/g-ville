"""Fetch CC0 textures (ambientCG) + models (Poly Haven) used by the game."""
import os, subprocess, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
ACG = open(os.path.join(root, 'tools', 'acg_list.txt')).read().split()
PH = open(os.path.join(root, 'tools', 'ph_list.txt')).read().split()
for a in ACG:
    d = os.path.join(root, 'tex', 'pbr', a)
    if os.path.exists(os.path.join(d, 'albedo.jpg')): continue
    os.makedirs(d, exist_ok=True); z = f'/tmp/{a}.zip'
    subprocess.run(['curl', '-sL', '-o', z, f'https://ambientcg.com/get?file={a}_1K-JPG.zip']); subprocess.run(['unzip', '-oq', z, '-d', f'/tmp/x_{a}'])
    for f in os.listdir(f'/tmp/x_{a}'):
        for suf, name in [('Color.jpg', 'albedo.jpg'), ('NormalGL.jpg', 'normal.jpg'), ('Roughness.jpg', 'rough.jpg'), ('AmbientOcclusion.jpg', 'ao.jpg')]:
            if f.endswith(suf): os.replace(f'/tmp/x_{a}/{f}', os.path.join(d, name))
subprocess.run([sys.executable, os.path.join(root, 'tools', 'fetch_ph.py')] + PH)

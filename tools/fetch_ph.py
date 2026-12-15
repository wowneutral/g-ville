import json, os, sys, urllib.request
op = urllib.request.build_opener(); op.addheaders = [('User-Agent', 'Mozilla/5.0 gville-asset-fetch')]; urllib.request.install_opener(op)
ids = sys.argv[1:]
base = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'ph')
for i in ids:
    d = f'{base}/{i}'
    if os.path.exists(d + '/done'): continue
    try:
        f = json.load(urllib.request.urlopen(f'https://api.polyhaven.com/files/{i}'))
        g = f['gltf']['1k']['gltf']
        os.makedirs(d, exist_ok=True)
        urllib.request.urlretrieve(g['url'], f'{d}/{i}.gltf')
        for rel, info in g.get('include', {}).items():
            p = os.path.join(d, rel); os.makedirs(os.path.dirname(p), exist_ok=True)
            urllib.request.urlretrieve(info['url'], p)
        open(d + '/done', 'w').write('ok')
        print('ok', i, sum(os.path.getsize(os.path.join(r, x)) for r, _, fs in os.walk(d) for x in fs) // 1024, 'KB')
    except Exception as e: print('FAIL', i, e)

"""Split a TRELLIS animatronic GLB into rig parts (head, torso, arms, legs) with pivots at the joints."""
import trimesh, numpy as np, json, sys
name = sys.argv[1]; H = float(sys.argv[2]) if len(sys.argv) > 2 else 2.2
s = trimesh.load(name + '.glb'); m = list(s.geometry.values())[0]
if s.graph.nodes_geometry:
    T = s.graph.get(s.graph.nodes_geometry[0])[0]; m.apply_transform(T)
V = m.vertices.copy()
# normalise: feet at y=0, height H, centred in x/z
V[:, 1] -= V[:, 1].min(); sc = H / V[:, 1].max(); V *= sc
V[:, 0] -= (V[:, 0].max() + V[:, 0].min()) / 2; V[:, 2] -= np.median(V[:, 2])
def band(y0, y1): return V[(V[:, 1] >= y0) & (V[:, 1] < y1)]
# neck = narrowest cross-section between 55% and 85% of height
best = None
for f in np.linspace(0.55, 0.8, 26):
    b = band(f * H - 0.02, f * H + 0.02)
    if len(b) < 20: continue
    w = np.percentile(b[:, 0], 95) - np.percentile(b[:, 0], 5)
    if best is None or w < best[0]: best = (w, f * H)
neck_y = best[1]
OVR = {'laith': 0.69, 'gator': 0.7}
if name in OVR: neck_y = OVR[name] * H
# front: the head's far side in z (snout) -> make it +z
hv = V[V[:, 1] > neck_y]; hz = np.median(hv[:, 2])
flip = (hv[:, 2].max() - hz) < (hz - hv[:, 2].min())
print('flip', flip)
# TRELLIS output already faces +Z
hip_y = 0.42 * H
tb = band(hip_y, neck_y - 0.05); torso_half = np.percentile(np.abs(tb[:, 0]), 70)
F = m.faces; C = V[F].mean(axis=1)
part = np.full(len(F), 'torso', dtype=object)
part[C[:, 1] > neck_y] = 'head'
arm = (C[:, 1] > 0.18 * H) & (C[:, 1] <= neck_y) & (np.abs(C[:, 0]) > torso_half * 1.05)
part[arm & (C[:, 0] < 0)] = 'armL'; part[arm & (C[:, 0] >= 0)] = 'armR'
leg = (C[:, 1] <= hip_y) & ~arm
part[leg & (C[:, 0] < 0)] = 'legL'; part[leg & (C[:, 0] >= 0)] = 'legR'
piv = {}
def pivot(p):
    sel = V[np.unique(F[part == p])]
    if p == 'head': return np.array([0, neck_y, np.median(sel[:, 2])])
    if p.startswith('arm'): top = sel[sel[:, 1] > np.percentile(sel[:, 1], 92)]; return top.mean(axis=0)
    if p.startswith('leg'): top = sel[sel[:, 1] > np.percentile(sel[:, 1], 90)]; return top.mean(axis=0)
    return np.array([0, hip_y, 0])
scene = trimesh.Scene()
info = {"neck": neck_y, "hip": hip_y, "parts": {}}
for p in ['torso', 'head', 'armL', 'armR', 'legL', 'legR']:
    fi = np.where(part == p)[0]
    if len(fi) == 0: continue
    sub = m.submesh([fi], append=True)
    vv = V[np.unique(F[fi])]
    pv = pivot(p)
    # submesh re-indexes vertices; rebuild positions from the normalised array
    sub.vertices = V[np.unique(F[fi])] if False else None or sub.vertices
    idx = np.unique(F[fi]); remap = {o: i for i, o in enumerate(idx)}
    sub = trimesh.Trimesh(vertices=V[idx] - pv, faces=np.vectorize(remap.get)(F[fi]), visual=m.visual.copy() if hasattr(m.visual, 'uv') else None, process=False)
    if hasattr(m.visual, 'uv') and m.visual.uv is not None:
        sub.visual = trimesh.visual.TextureVisuals(uv=m.visual.uv[idx], material=m.visual.material)
    scene.add_geometry(sub, node_name=p, geom_name=p, transform=trimesh.transformations.translation_matrix(pv))
    info["parts"][p] = pv.round(4).tolist()
scene.export(f'out/{name}_rig.glb')
json.dump(info, open(f'out/{name}_rig.json', 'w'), indent=1)
print(name, 'neck', round(neck_y, 3), 'torso_half', round(torso_half, 3), {k: int((part == k).sum()) for k in set(part)})

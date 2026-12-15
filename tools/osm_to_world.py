#!/usr/bin/env python3
"""Convert OpenStreetMap extracts of Gainesville, FL into assets/world.json (+ assets/map.png).

Data (fetched with Overpass, © OpenStreetMap contributors, ODbL):
  roads.json  way[highway]           bbox 29.615,-82.42,29.665,-82.315
  bld.json    way[building]
  land.json   water / parks / woods / parking
  sig.json    node[highway=traffic_signals]

Projection: local tangent plane centred on Century Tower, x = east, z = south, metres.
West of SW 34th St (lon < -82.372) the x axis is compressed 3:1 so Oaks Mall, Butler Plaza
and I-75 fit in the playable map while every road keeps its real topology.
"""
import json, math, random, sys, os
from collections import defaultdict
from shapely.geometry import Polygon, LineString, Point, box
from shapely.ops import unary_union
from shapely.strtree import STRtree

SRC = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/osm"
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "assets")
LAT0, LON0 = 29.6488, -82.3433
KX = 111320.0 * math.cos(math.radians(LAT0)); KZ = 110950.0
LONW = -82.372; CW = 3.0
LAT_MIN, LAT_MAX, LON_MIN, LON_MAX = 29.618, 29.6645, -82.4165, -82.3165
random.seed(352)

def P(lat, lon):
    x = (lon - LON0) * KX
    xw = (LONW - LON0) * KX
    if x < xw: x = xw + (x - xw) / CW
    return (round(x, 2), round(-(lat - LAT0) * KZ, 2))

def inside(lat, lon): return LAT_MIN <= lat <= LAT_MAX and LON_MIN <= lon <= LON_MAX
def west(lon): return lon < LONW

X0, Z0 = P(LAT_MAX, LON_MIN); X1, Z1 = P(LAT_MIN, LON_MAX)
print("bounds", X0, Z0, X1, Z1)

def load(n): return json.load(open(os.path.join(SRC, n)))["elements"]

# ------------------------------------------------------------------ roads
HW = {  # type: (kind, lanes_per_dir, width, speed)
    "motorway": ("hwy", 3, 13.0, 34), "motorway_link": ("hwy", 1, 7.4, 22), "trunk": ("major", 2, 16.6, 21), "trunk_link": ("hwy", 1, 7.4, 18),
    "primary": ("major", 2, 16.6, 19), "primary_link": ("hwy", 1, 7.4, 16), "secondary": ("major", 1, 11.4, 17), "secondary_link": ("local", 1, 8.6, 14),
    "tertiary": ("major", 1, 10.4, 16), "tertiary_link": ("local", 1, 8.6, 13), "residential": ("local", 1, 8.6, 12),
    "unclassified": ("local", 1, 8.6, 12), "living_street": ("local", 1, 7.6, 8)}
WEST_OK = {"motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link", "secondary", "secondary_link"}

ways = []
for e in load("roads.json"):
    t = e.get("tags", {}); h = t.get("highway")
    if h not in HW or "geometry" not in e: continue
    if t.get("area") == "yes" or t.get("access") in ("private", "no"): continue
    geo = e["geometry"]; ids = e["nodes"]
    pts = []
    for nid, g in zip(ids, geo):
        ok = inside(g["lat"], g["lon"]) and (not west(g["lon"]) or h in WEST_OK)
        pts.append((nid, g["lat"], g["lon"], ok))
    # split into runs of kept points
    run = []
    for p in pts + [(None, 0, 0, False)]:
        if p[3]: run.append(p)
        else:
            if len(run) >= 2: ways.append((h, t, run))
            run = []
print("road ways", len(ways))

use = defaultdict(int)
for h, t, run in ways:
    for i, p in enumerate(run): use[p[0]] += 2 if i in (0, len(run) - 1) else 1

def rdp(pts, eps):
    if len(pts) < 3: return pts
    a = pts[0][1]; b = pts[-1][1]
    ax, az = a; bx, bz = b; L = math.hypot(bx - ax, bz - az) or 1e-9
    dmax, idx = 0, 0
    for i in range(1, len(pts) - 1):
        px, pz = pts[i][1]
        d = abs((bx - ax) * (az - pz) - (ax - px) * (bz - az)) / L
        if d > dmax: dmax, idx = d, i
    if dmax > eps: return rdp(pts[:idx + 1], eps)[:-1] + rdp(pts[idx:], eps)
    return [pts[0], pts[-1]]

nodes = []; nidx = {}; edges = []; roads = []; ridx = {}
def node_for(key, xz):
    if key in nidx: return nidx[key]
    nidx[key] = len(nodes); nodes.append({"x": xz[0], "z": xz[1], "e": [], "w": 0.0, "light": False, "off": round(random.uniform(0, 22), 2)}); return nidx[key]

def road_for(h, t):
    kind, lanes, w, sp = HW[h]
    try:
        tl = int(str(t.get("lanes", "")).split(";")[0])
        if t.get("oneway") == "yes": lanes = max(1, min(3, (tl + 1) // 2)) if h.startswith("motorway") is False else lanes
        else: lanes = max(1, min(3, tl // 2))
        if kind != "hwy": w = lanes * 7.2 + 2.2
    except Exception: pass
    name = t.get("name") or t.get("ref") or {"residential": "Residential St", "service": "Service Rd"}.get(h, h.replace("_", " ").title())
    if t.get("ref") and t.get("name"): name = t["name"]
    key = (name, kind, lanes)
    if key not in ridx: ridx[key] = len(roads); roads.append({"name": name, "pts": [], "lanes": lanes, "kind": kind, "w": round(w, 1), "speed": sp})
    return ridx[key]

seen_seg = set()
for h, t, run in ways:
    ri = road_for(h, t); R = roads[ri]
    seg = [(run[0][0], P(run[0][1], run[0][2]))]
    for p in run[1:]:
        seg.append((p[0], P(p[1], p[2])))
        if use[p[0]] >= 2 or p is run[-1]:
            simp = rdp(seg, 2.2)
            for a, b in zip(simp[:-1], simp[1:]):
                if a[0] == b[0]: continue
                k = (min(a[0], b[0]), max(a[0], b[0]))
                if k in seen_seg: continue
                seen_seg.add(k)
                ia = node_for(a[0], a[1]); ib = node_for(b[0], b[1])
                A = nodes[ia]; B = nodes[ib]; dx = B["x"] - A["x"]; dz = B["z"] - A["z"]; L = math.hypot(dx, dz)
                if L < 0.8: continue
                edges.append({"a": ia, "b": ib, "len": round(L, 2), "road": ri, "w": R["w"], "dx": round(dx / L, 5), "dz": round(dz / L, 5)})
                A["e"].append(len(edges) - 1); B["e"].append(len(edges) - 1)
            seg = [seg[-1]]

# node widths: intersections + bends get a pad
for i, n in enumerate(nodes):
    es = [edges[j] for j in n["e"]]
    if len(es) >= 3: n["w"] = round(max(e["w"] for e in es) + 1.0, 1)
    elif len(es) == 2:
        def d_out(e):
            s = 1 if e["a"] == i else -1; return (e["dx"] * s, e["dz"] * s)
        a, b = d_out(es[0]), d_out(es[1])
        cosang = -(a[0] * b[0] + a[1] * b[1])
        if cosang < 0.985: n["w"] = round(max(e["w"] for e in es), 1); n["bend"] = True
print("nodes", len(nodes), "edges", len(edges), "roads", len(roads))

# traffic signals (real OSM nodes)
sigpts = []
try:
    for e in load("sig.json"):
        if e["type"] == "node" and inside(e["lat"], e["lon"]): sigpts.append(P(e["lat"], e["lon"]))
except Exception: pass
inter = [i for i, n in enumerate(nodes) if len(n["e"]) >= 3]
for sp in sigpts:
    best, bd = -1, 30.0
    for i in inter:
        d = math.hypot(nodes[i]["x"] - sp[0], nodes[i]["z"] - sp[1])
        if d < bd: best, bd = i, d
    if best >= 0: nodes[best]["light"] = True
if not sigpts:
    for i in inter:
        rs = {edges[j]["road"] for j in nodes[i]["e"] if roads[edges[j]["road"]]["kind"] == "major"}
        if len(rs) >= 2: nodes[i]["light"] = True
sigs = []
for i, n in enumerate(nodes):
    if not n["light"]: continue
    for j in n["e"]:
        e = edges[j]; s = 1 if e["a"] == i else -1; d = (e["dx"] * s, e["dz"] * s)
        side = (-d[1], d[0]); r = n["w"] * 0.5 + 1.0; o = e["w"] * 0.5 + 1.2
        x = n["x"] + d[0] * r + side[0] * o; z = n["z"] + d[1] * r + side[1] * o
        axis = 0 if abs(d[0]) > abs(d[1]) else 1
        sigs.append([round(x, 2), round(z, 2), i, axis, round(math.atan2(-d[0], -d[1]), 3)])
print("signals", sum(1 for n in nodes if n["light"]), "poles", len(sigs))

# road polygons (for tree / map masking)
road_lines = []
for e in edges:
    A = nodes[e["a"]]; B = nodes[e["b"]]
    road_lines.append(LineString([(A["x"], A["z"]), (B["x"], B["z"])]).buffer(e["w"] * 0.5 + (0 if roads[e["road"]]["kind"] == "hwy" else 3.4), cap_style=2))
roads_union = unary_union(road_lines)

# ------------------------------------------------------------------ landmarks (real coordinates)
SPOT_LL = {
    "tower": (29.6488, -82.3433), "swamp": (29.6500, -82.3486), "lakeAlice": (29.6437, -82.3615), "depot": (29.6447, -82.3205),
    "plaza": (29.6518, -82.3245), "hippo": (29.6505, -82.3237), "mall": (29.6566, -82.4086), "butler": (29.6226, -82.3820),
    "overlook": (29.6215, -82.3295), "glennHome": (29.6563, -82.3350), "wings": (29.6524, -82.3377), "hospital": (29.6402, -82.3440),
    "police": (29.6594, -82.3315), "hideout": (29.6433, -82.3182), "duck": (29.6563, -82.3197), "uf": (29.6505, -82.3420),
    "reitz": (29.6464, -82.3478), "marston": (29.6480, -82.3439), "midtown": (29.6523, -82.3405), "archer": (29.6290, -82.3700),
}
spot = {k: list(P(*v)) for k, v in SPOT_LL.items()}
spot["garage"] = None
stadium_poly = Point(*spot["swamp"]).buffer(1).buffer(0)
stadium_box = Polygon([(spot["swamp"][0] - 78, spot["swamp"][1] - 98), (spot["swamp"][0] + 78, spot["swamp"][1] - 98), (spot["swamp"][0] + 78, spot["swamp"][1] + 98), (spot["swamp"][0] - 78, spot["swamp"][1] + 98)])
tower_box = Point(*spot["tower"]).buffer(14)
plaza_box = Point(*spot["plaza"]).buffer(22)

# ------------------------------------------------------------------ buildings
STYLE_BY = {"house": "house", "detached": "house", "residential": "house", "bungalow": "house", "semidetached_house": "house", "terrace": "apt",
            "apartments": "apt", "dormitory": "brick", "university": "brick", "college": "brick", "school": "brick", "church": "brick",
            "commercial": "store", "retail": "store", "supermarket": "store", "office": "glass2", "hospital": "stucco", "hotel": "glass",
            "industrial": "stucco2", "warehouse": "stucco2", "garage": "stucco2", "garages": "stucco2", "parking": "stucco2", "civic": "brick2", "government": "brick2"}
bldp = []; bpolys = []
campus_box = box(*P(29.6525, -82.3725), *P(29.6362, -82.3375)) if False else None
def in_campus(x, z):
    cx0, cz0 = P(29.6525, -82.3725); cx1, cz1 = P(29.6362, -82.3375)
    return cx0 <= x <= cx1 and cz0 <= z <= cz1
nb_skip = 0
for e in load("bld.json"):
    if e.get("type") != "way" or "geometry" not in e: continue
    t = e.get("tags", {}); g = e["geometry"]
    if not all(inside(p["lat"], p["lon"]) for p in g): continue
    is_w = any(west(p["lon"]) for p in g)
    pts = [P(p["lat"], p["lon"]) for p in g]
    if len(pts) < 4: continue
    poly = Polygon(pts)
    if not poly.is_valid: poly = poly.buffer(0)
    if poly.geom_type != "Polygon" or poly.area < 18: continue
    real_area = poly.area * (CW if is_w else 1.0)
    if is_w and real_area < 900: nb_skip += 1; continue
    if poly.intersects(stadium_box) or poly.intersects(tower_box) or poly.intersects(plaza_box): continue
    if t.get("building") in ("roof", "carport", "shed", "construction", "ruins", "hut"): continue
    poly = poly.simplify(0.5, preserve_topology=True)
    bt = t.get("building", "yes")
    lv = None
    try: lv = float(str(t.get("building:levels", "")).split(";")[0])
    except Exception: pass
    hgt = None
    try: hgt = float(str(t.get("height", "")).replace("m", "").strip())
    except Exception: pass
    c = poly.centroid
    style = STYLE_BY.get(bt)
    if style is None:
        if in_campus(c.x, c.y): style = "brick"
        elif real_area < 260: style = "house"
        elif real_area < 900: style = random.choice(["stucco", "store", "brick2"])
        else: style = random.choice(["store", "stucco", "glass2", "apt"])
    if hgt is None:
        if lv: hgt = lv * 3.3 + (0.8 if lv > 1 else 0.5)
        elif style == "house": hgt = random.uniform(4.2, 5.6) if real_area < 220 else random.uniform(5.5, 7.5)
        elif style == "brick": hgt = random.choice([10.5, 13.8, 17.1, 13.8])
        elif style == "apt": hgt = random.choice([10.4, 13.7, 17.0])
        elif style in ("glass", "glass2"): hgt = random.uniform(12, 24)
        else: hgt = random.uniform(5.5, 9.5) if real_area < 3000 else random.uniform(8, 12)
        if is_w and real_area > 8000: hgt = random.uniform(11, 14)
    hgt = max(3.2, min(hgt, 90.0))
    if style == "house" and hgt > 9: style = "apt"
    if hgt > 30 and style not in ("brick",): style = "glass"
    roof = "hip" if style == "house" and poly.area < 400 else "flat"
    ext = list(poly.exterior.coords)[:-1]
    if Polygon(ext).exterior.is_ccw: ext = ext[::-1]   # clockwise in x/z (= CCW seen from above in Godot)
    r = poly.minimum_rotated_rectangle; rc = list(r.exterior.coords)
    e1 = (rc[1][0] - rc[0][0], rc[1][1] - rc[0][1]); e2 = (rc[2][0] - rc[1][0], rc[2][1] - rc[1][1])
    w = math.hypot(*e1); d = math.hypot(*e2); rot = math.atan2(e1[0], e1[1])
    name = t.get("name", "")
    bldp.append({"p": [round(v, 1) for xz in ext for v in xz], "h": round(hgt, 1), "s": style, "r": roof,
                 "o": [round(r.centroid.x, 1), round(r.centroid.y, 1), round(d, 1), round(w, 1), round(rot, 3)], "n": name if len(name) < 40 else ""})
    bpolys.append(poly)
print("buildings", len(bldp), "skipped west small", nb_skip)
bunion = unary_union([p.buffer(2.5) for p in bpolys])

# ------------------------------------------------------------------ land: water, parks, woods, parking
waters = []; greens = []; parking = []; woods = []
for e in load("land.json"):
    t = e.get("tags", {})
    if e.get("type") == "relation":
        for m in e.get("members", []):
            if m.get("role") == "outer" and "geometry" in m and t.get("natural") == "water":
                g = m["geometry"]; e2 = {"geometry": g, "tags": t, "type": "way"}; e = e2; break
        else: continue
    if "geometry" not in e: continue
    g = [p for p in e["geometry"] if p]
    if len(g) < 4 or not any(inside(p["lat"], p["lon"]) for p in g): continue
    pts = [P(min(max(p["lat"], LAT_MIN), LAT_MAX), min(max(p["lon"], LON_MIN), LON_MAX)) for p in g]
    poly = Polygon(pts)
    if not poly.is_valid: poly = poly.buffer(0)
    if poly.geom_type == "MultiPolygon": poly = max(poly.geoms, key=lambda q: q.area)
    if poly.geom_type != "Polygon" or poly.area < 30: continue
    if t.get("natural") == "water":
        if poly.area < 300: continue
        poly = poly.simplify(1.5)
        b = poly.bounds; c = poly.centroid
        ext = list(poly.exterior.coords)[:-1]
        waters.append({"x": round(c.x, 1), "z": round(c.y, 1), "rx": round((b[2] - b[0]) / 2, 1), "rz": round((b[3] - b[1]) / 2, 1), "pts": [round(v, 1) for xz in ext for v in xz], "n": t.get("name", "")})
    elif t.get("amenity") == "parking":
        if poly.area < 200: continue
        r = poly.minimum_rotated_rectangle; rc = list(r.exterior.coords)
        e1 = (rc[1][0] - rc[0][0], rc[1][1] - rc[0][1]); e2 = (rc[2][0] - rc[1][0], rc[2][1] - rc[1][1])
        parking.append(poly)
    elif t.get("landuse") == "forest" or t.get("natural") in ("wood", "wetland"): woods.append(poly)
    else: greens.append(poly)
water_union = unary_union([Polygon([(w["pts"][i], w["pts"][i + 1]) for i in range(0, len(w["pts"]), 2)]).buffer(3) for w in waters]) if waters else Polygon()
park_lots = []
for poly in parking:
    ext = list(poly.simplify(1.0).exterior.coords)[:-1]
    if Polygon(ext).exterior.is_ccw: ext = ext[::-1]
    park_lots.append([round(v, 1) for xz in ext for v in xz])
print("waters", len(waters), "parking", len(parking), "greens", len(greens), "woods", len(woods))
lot_union = unary_union(parking) if parking else Polygon()
wood_union = unary_union(woods) if woods else Polygon()
green_union = unary_union(greens) if greens else Polygon()

# ------------------------------------------------------------------ trees (Gainesville = live oak canopy)
blocked = unary_union([roads_union, bunion, water_union, lot_union.buffer(1)])
trees = []
from shapely.prepared import prep
pb = prep(blocked); pw = prep(wood_union); pg = prep(green_union)
step = 10.0
x = X0
while x < X1:
    z = Z0
    while z < Z1:
        px = x + random.uniform(-4.5, 4.5); pz = z + random.uniform(-4.5, 4.5)
        pt = Point(px, pz)
        wz = px < P(29.64, LONW)[0]
        prob = 0.1 if wz else 0.24
        if pw.contains(pt): prob = 0.7
        elif pg.contains(pt): prob = 0.25
        if random.random() < prob and not pb.contains(pt):
            r = random.random()
            ty = "oak" if r < 0.68 else ("pine" if r < 0.9 else "palm")
            trees.append([round(px, 1), round(pz, 1), ty, round(random.uniform(0.75, 1.25), 2), round(random.uniform(0, 6.28), 2)])
        z += step
    x += step
print("trees", len(trees))

# ------------------------------------------------------------------ street lamps along major roads
lamps = []
for e in edges:
    R = roads[e["road"]]
    if R["kind"] == "local" and random.random() < 0.6: continue
    A = nodes[e["a"]]; d = (e["dx"], e["dz"]); side = (-d[1], d[0])
    t = 18.0; s = 1
    while t < e["len"] - 12:
        o = e["w"] * 0.5 + (1.0 if R["kind"] != "hwy" else 2.0)
        x = A["x"] + d[0] * t + side[0] * s * o; z = A["z"] + d[1] * t + side[1] * s * o
        if not pb.contains(Point(x, z)) or True:
            lamps.append([round(x, 2), round(z, 2), round(math.atan2(-s * side[1], s * side[0]), 3)])
        t += 38.0 if R["kind"] != "local" else 55.0; s = -s if R["kind"] != "hwy" else s

# ------------------------------------------------------------------ districts
def rect(name, kind, lat0, lon0, lat1, lon1):
    a = P(lat1, lon0); b = P(lat0, lon1)
    return {"n": name, "x0": a[0], "x1": b[0], "z0": a[1], "z1": b[1], "kind": kind}
dist = [
    rect("OAKS MALL", "mall", 29.6500, -82.4165, 29.6640, -82.4000),
    rect("BUTLER PLAZA", "retail", 29.6180, -82.3920, 29.6280, -82.3720),
    rect("WEST GAINESVILLE", "houses", 29.6180, -82.4165, 29.6645, -82.3720),
    rect("MIDTOWN", "midtown", 29.6519, -82.3440, 29.6565, -82.3300),
    rect("UF CAMPUS", "campus", 29.6362, -82.3720, 29.6519, -82.3375),
    rect("DOWNTOWN", "downtown", 29.6440, -82.3300, 29.6565, -82.3190),
    rect("DUCKPOND", "houses", 29.6519, -82.3220, 29.6645, -82.3165),
    rect("ARCHER RD", "retail", 29.6180, -82.3720, 29.6362, -82.3420),
    rect("SW GAINESVILLE", "houses", 29.6180, -82.3420, 29.6440, -82.3300),
    rect("SPRINGHILL", "houses", 29.6180, -82.3300, 29.6440, -82.3165),
    rect("NW GAINESVILLE", "houses", 29.6519, -82.3720, 29.6645, -82.3165),
]

# ------------------------------------------------------------------ gameplay points
def nearest_free(p, r=60):
    for rr in range(0, r, 3):
        for a in range(0, 360, 30):
            q = (p[0] + rr * math.cos(math.radians(a)), p[1] + rr * math.sin(math.radians(a)))
            if not pb.contains(Point(*q)): return [round(q[0], 1), round(q[1], 1)]
    return p
for k in ("depot", "mall", "butler", "overlook", "glennHome", "wings", "hospital", "police", "hideout", "duck", "uf", "reitz", "midtown", "archer"):
    spot[k] = nearest_free(spot[k])
tags = [nearest_free(list(P(*ll))) for ll in [(29.6450, -82.3600), (29.6492, -82.3428), (29.6520, -82.3247), (29.6430, -82.3195), (29.6575, -82.4060),
                                              (29.6240, -82.3810), (29.6220, -82.3300), (29.6600, -82.3300), (29.6550, -82.3190), (29.6330, -82.3600)]]
def road_pt(name_sub, lat, lon):
    p = P(lat, lon); best, bd = None, 1e9
    for n in nodes:
        d = math.hypot(n["x"] - p[0], n["z"] - p[1])
        if d < bd: bd, best = d, [n["x"], n["z"]]
    return best
races = [
    {"id": "r1", "name": "Archer Sprint", "at": road_pt("", 29.6230, -82.3760), "pts": [road_pt("", *ll) for ll in [(29.6245, -82.3700), (29.6290, -82.3600), (29.6340, -82.3500), (29.6380, -82.3420), (29.6430, -82.3390), (29.6490, -82.3386), (29.6519, -82.3386), (29.6519, -82.3300), (29.6519, -82.3248)]], "pay": 1200},
    {"id": "r2", "name": "University Ave Run", "at": road_pt("", 29.6519, -82.3700), "pts": [road_pt("", *ll) for ll in [(29.6519, -82.3600), (29.6519, -82.3500), (29.6519, -82.3420), (29.6519, -82.3330), (29.6519, -82.3248), (29.6450, -82.3248), (29.6447, -82.3205)]], "pay": 1500},
]
jumps = []
for ll, a in [((29.6460, -82.3330), 0.0), ((29.6380, -82.3550), math.pi / 2), ((29.6580, -82.3400), math.pi), ((29.6300, -82.3800), 0.0), ((29.6600, -82.3250), math.pi / 2)]:
    p = road_pt("", *ll); jumps.append({"x": p[0], "z": p[1], "a": a, "h": 2.4})

world = {"roads": roads, "nodes": nodes, "edges": edges, "bld": [], "houses": [], "bldp": bldp, "lots": park_lots, "parks": [], "trees": trees, "waters": waters,
         "lamps": lamps, "sigs": sigs, "spot": spot, "dist": dist, "tags": tags, "jumps": jumps, "races": races, "cols": 0,
         "bounds": [X0, Z0, X1, Z1], "osm": True, "proj": [LAT0, LON0, KX, KZ, LONW, CW], "attrib": "Map data © OpenStreetMap contributors (ODbL)"}
json.dump(world, open(os.path.join(OUT, "world.json"), "w"), separators=(",", ":"))
print("wrote world.json", os.path.getsize(os.path.join(OUT, "world.json")) // 1024, "KB")

# ------------------------------------------------------------------ map image (2 m/px)
from PIL import Image, ImageDraw
S = 2.0; W_ = int((X1 - X0) / S) + 1; H_ = int((Z1 - Z0) / S) + 1
im = Image.new("RGB", (W_, H_), (40, 52, 38)); dr = ImageDraw.Draw(im)
def px(x, z): return ((x - X0) / S, (z - Z0) / S)
for d in dist:
    col = {"campus": (46, 58, 42), "downtown": (50, 50, 54), "midtown": (48, 50, 50), "retail": (50, 50, 48), "mall": (50, 50, 48)}.get(d["kind"], (42, 54, 40))
for poly in woods: dr.polygon([px(*c) for c in poly.exterior.coords], fill=(30, 46, 30))
for poly in greens: dr.polygon([px(*c) for c in poly.exterior.coords], fill=(48, 66, 44))
for poly in parking: dr.polygon([px(*c) for c in poly.exterior.coords], fill=(62, 62, 64))
for w in waters: dr.polygon([px(w["pts"][i], w["pts"][i + 1]) for i in range(0, len(w["pts"]), 2)], fill=(52, 92, 135))
for b in bldp: dr.polygon([px(b["p"][i], b["p"][i + 1]) for i in range(0, len(b["p"]), 2)], fill=(86, 86, 92))
for kind, col in (("local", (190, 190, 186)), ("major", (226, 222, 210)), ("hwy", (240, 190, 90))):
    for e in edges:
        if roads[e["road"]]["kind"] != kind: continue
        A = nodes[e["a"]]; B = nodes[e["b"]]
        dr.line([px(A["x"], A["z"]), px(B["x"], B["z"])], fill=col, width=max(2, int(e["w"] / S)))
im.save(os.path.join(OUT, "map.png"), optimize=True)
print("map", W_, H_)

# ------------------------------------------------------------------ occupancy grid (2 m cells) -> assets/grid.bin (zlib)
import zlib
gi = Image.new("L", (W_, H_), 0); gd = ImageDraw.Draw(gi)
for poly in parking: gd.polygon([px(*c) for c in poly.exterior.coords], fill=5)
for w in waters: gd.polygon([px(w["pts"][i], w["pts"][i + 1]) for i in range(0, len(w["pts"]), 2)], fill=4)
for e in edges:
    A = nodes[e["a"]]; B = nodes[e["b"]]; extra = 0 if roads[e["road"]]["kind"] == "hwy" else 7.2
    gd.line([px(A["x"], A["z"]), px(B["x"], B["z"])], fill=1, width=max(2, int((e["w"] + extra) / S) + 1))
for n in nodes:
    if n["w"] > 0:
        c = px(n["x"], n["z"]); r = (n["w"] * 0.5 + 4) / S; gd.rectangle([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=1)
for b in bpolys: gd.polygon([px(*c) for c in b.buffer(1.5).exterior.coords], fill=3)
raw = gi.tobytes()
open(os.path.join(OUT, "grid.bin"), "wb").write(zlib.compress(raw, 9))
world["grid"] = [W_, H_, S, len(raw)]
json.dump(world, open(os.path.join(OUT, "world.json"), "w"), separators=(",", ":"))
print("grid", W_, H_, os.path.getsize(os.path.join(OUT, "grid.bin")) // 1024, "KB")

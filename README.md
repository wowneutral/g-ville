# G-VILLE: Glenn & Laith

An open-world crime game set in a real-map Gainesville, Florida, built in **Godot 4.4** (Forward+).

## What's in it
- **Real Gainesville.** Roads, 6.8k building footprints, lakes, parking and parks come from OpenStreetMap. The map covers UF campus with Century Tower and the Swamp, University Ave, Midtown, downtown with Bo Diddley Plaza and Depot Park, the Duckpond, Archer Rd and Butler Plaza, plus I-75 and Oaks Mall to the west. West of SW 34th St, east–west distances are squeezed 3:1 so the mall is in reach.
- **Driving and combat.** Cars use raycast suspension, traffic AI runs on the real street graph with signals, and there are pedestrians and police with wanted levels. Fighting has punch combos and kicks, plus a pistol and a rifle.
- **Story and activities.** Glenn and Laith are both playable (switch with Q). There are 6 story missions and 3 races, including the Grand Tour of Gainesville. Side jobs include pizza delivery and Gator Rides rideshare. You also get the Glenngram feed and 4 radio stations.
- **The Backrooms (press N), Levels 0–30.**
  - Chunks stream in from a seed, so levels feel endless.
  - Lore follows backrooms-wiki.wikidot.com.
  - Entities stalk you, then hunt you.
  - Almond water has a drinking animation.
  - You can swim, and Level 30 is the way out.
- **Glenn's Mega Pizzaplex.** The entrance is at Oaks Mall. It's a 5-night survival-horror game:
  - Nights 1, 2 and 4 are free-roam: lockers and holding your breath, a flashlight, stamina, and breaker / Faz-Token / fuse objectives.
  - Night 3 is a classic security office night.
  - Night 5 is the Laith-Bot phonk boss fight.
  - The animatronics are Glenn (bear), Gator, Laith (wolf) and Shadow Glenn. Each one has its own AI rule.

## Run
Open `project.godot` in Godot 4.4.1, or download a build.
Large CC0 assets (ambientCG textures, Poly Haven models) aren't stored in git. Run `tools/fetch_assets.sh` first.

## Pipelines (tools/)
- `osm_to_world.py`: turns Overpass/OSM extracts into `assets/world.json`, `map.png` and `grid.bin`.
- `gen_vo.py`: voices every spoken line with Kokoro-82M.
- `gen_audio.py` and `gen_pz_audio.py`: procedural SFX and music.
- `gen3d/`: FLUX.1-schnell concept, then a TRELLIS textured mesh, then `segment.py`, which splits it into head/torso/arms/legs rig parts.
- `trailer_audio.py` and `render_trailer.sh`: the trailer (Godot Movie Maker).

## Credits
- Map data © OpenStreetMap contributors (ODbL).
- Sky3D (Tokisan Games, MIT).
- ambientCG and Poly Haven (CC0).
- People and animations: Quaternius "Universal Base Characters", "Universal Animation Library" 1 & 2 and hair parts (CC0), via quaternius.com.
- Godot demo projects (MIT).
- Ferrari 458 model by vicent091036 (CC-BY).
- Tree leaves by Ricardo Sanchez (CC-BY).
- Kokoro-82M TTS (Apache-2.0).
- FLUX.1-schnell (Apache-2.0).
- TRELLIS (MIT).
- Backrooms lore: backrooms-wiki.wikidot.com (CC BY-SA 3.0).

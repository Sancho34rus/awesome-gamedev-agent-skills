# Preview renders (Blender, Cycles CPU)

- `render_glb.py <glb|blend> <out_prefix> "Clip@frame:view,..."` — one rigged GLB, views face/front/threeq/side/back/lthreeq;
  env RES, SAMPLES, TX/TY/TZ (camera target), DIST.
- `render_pair.py <glb_a> <glb_b> <out_prefix> "Clip@frame:view,..."` — two rigged GLBs side by side in ONE scene
  (same clip + frame, same camera and lights); env RES, SAMPLES, SEP (half distance), DIST, TZ.
- `compose_pairs.py` — builds the comparison cards in `previews/pairs/` (Seraphine | Lisa, same pose and camera);
  input folders are set at the top of the file.

Run with `LD_LIBRARY_PATH=/home/user/tools/xstubs python3 …` (bpy as a Python module).

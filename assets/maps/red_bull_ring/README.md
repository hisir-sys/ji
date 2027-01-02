# Red Bull Ring map
- godot/  : .glb files Godot 4 can import (no Draco compression)
- threejs/: compressed .glb files, sky.hdr and load_track.js
- source/ : Blender file and the Python scripts that build and export the map
- track_manifest.json : centreline, racing line, pit boxes and a confidence level for each kind of data

Not surveyed / estimated: track widths, banking, kerb and barrier placement, building heights.
No collision shapes are set up yet. The .glb files have not been tested in a game.

Map data (c) OpenStreetMap contributors (ODbL). Textures/HDRI: Poly Haven (CC0) and procedural.

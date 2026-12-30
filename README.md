# SF Real Map (Godot 4.8 or newer)

San Francisco at true scale (1 unit = 1 metre), built from real street, building and elevation data.

## Run it
1. Clone this repo (or Code > Download ZIP and unzip it).
2. Open Godot 4.8+ (standard build), click Import, pick `project.godot`.
3. Wait for the first import to finish, then press F5.

## Controls
| Key | Action |
|---|---|
| WASD / arrows, mouse | Move, look |
| Shift / Space | Run / jump (swim up in water) |
| E | Get in or out of any car (parked, moving, brought) or bike; enter or leave shops on foot |
| B | Bring the next car or bike to you |
| Q / K | Car doors / rear-view mirror |
| In a vehicle: W/S, A/D, Space, X | Throttle and brake, steer, handbrake drift, flip upright |
| F | Fly on and off (Space up, C down, Shift fast) |
| T / Shift+T | Next / previous place |
| M | Full map (click to travel, right-click to set the GPS) |
| N | Day, sunset, night |
| G | Graphics: low, medium, high, ultra |
| P | Rain on and off |
| O | Motion blur on and off |
| V / mouse wheel | First person / camera distance |
| R / H / Esc | Back to start / help / release mouse |

Needs a graphics card with Vulkan (Forward+). The first launch picks a starting tier from the GPU name
(integrated, mobile, entry-level and software adapters start on `low`, everything else on `medium`); press G to
cycle tiers at any time. To force a tier, launch with `-- --quality=low` (or `medium`, `high`, `ultra`).

## Graphics and performance
| Tier | What you get |
|---|---|
| low | 67% render scale with FSR 1.0 upscaling, FXAA, no MSAA, 2-split 140 m shadows, 1024 positional shadow atlas, SSAO / SSIL / SSR / volumetric fog / post pass off, 64 px sky radiance refreshed incrementally, 5 cloud march steps, no reflection probe or water mirror, 8 lamp lights, shortest city LOD distances, thinned trees and parked cars, near walls built without fire escapes, bays and cornices, 6-step facade parallax, shorter car and clutter draw ranges, 18 traffic cars, 8 pedestrians, quieter wind layer, 2x anisotropy, aggressive mesh LOD |
| medium | 100% render scale, 2x MSAA, 4-split 420 m shadows, 2048 positional shadow atlas, SSAO, SSR only on rain-slicked streets, 128 px sky radiance, 8 cloud steps, cloud-shadow / haze / light-shaft / motion-blur pass with screen-space rain streaks, 4x anisotropy, half-resolution water mirror, 16 lamp lights |
| high | AgX tonemapping, 4x MSAA, 600 m 4-split shadows with high-quality soft filtering and a 4096 shadow atlas, SSIL, SSR, volumetric fog, full cloud-shadow / haze / light-shaft / motion-blur pass plus rain streaks, sun lens flare with faint ghosts, light sharpening, split-tone grade, vignette and lens fringing, 256 px realtime sky radiance with 14 cloud steps, 8x anisotropy, live reflection probe and 3/4-resolution water mirror, 24 lamp lights, 22-step parallax |
| ultra | Everything in high plus SDFGI cascaded global illumination (day and sunset; skipped on weak adapters that cannot run it), 64-step SSR, longer volumetric fog and 800 m shadows with the 8192 shadow atlas, 16x anisotropy, full-resolution water mirror, 32 lamp lights, longest city LOD distances and far plane, 28-step parallax |

How it stays fast on weak PCs and detailed on strong ones:
- **Real asset cars everywhere**: there are no synthetic street cars left. Every parked car on the kerbs and every AI traffic car is one of the real `.glb` cars from `assets/cars/` (Cobra, Z28, Jaguar Mk2, R8, Supra, Porsche 911 GTS, Mercedes Coupe, Range Rover Evoque, VW Beetle, Cargo van), drawn with decimated proxy meshes generated from those models by `tools/car_proxy_builder.gd` into `assets/cars/proxy/` (`scripts/car_proxies.gd`). The pool is weighted towards the hero cars (Cobra, Z28, Jaguar Mk2, R8, Supra), which are also the cars you see most parked and driving. Parked cars (`scripts/street_cars.gd`) and traffic (`scripts/life.gd`) are split into near (full shadows, close up) and far (no shadows, out to the fog) proxy pools rebuilt around the player; parked cars within 80 m get static box colliders sized to their model. Walk up to any parked or moving car, press E and the proxy (or AI traffic entry) is swapped for the full drivable `SFVehicle` of the same asset, colour, spot and heading - moving cars keep their speed. Tinted hero cars (Cobra, Z28, Jaguar Mk2, R8, Supra) take a per-car body colour on their real paint materials, both on the proxy and on the drivable car. The old synthetic traffic shapes and `assets/traffic/` were removed.
- **Enterable shops and interiors**: `scripts/interiors.gd` (`SFInteriors`, with 12 procedural shaders in `shaders/interior_*.gdshader`) builds detailed storefronts along the sidewalks around the player - brick, stone or plaster walls, a painted plank sign fascia with lettering, pilasters, a dentilled cornice, a scalloped striped awning with bulb string, a recessed display window with a diorama backdrop and props, real glass, a panelled door with brass pull, neon OPEN, wall lantern, planter and A-board. Walk up to one, press E, and you step into a real enclosed shop interior themed and coloured per store: patterned wallpaper and wainscot, a checker / plank / terrazzo / tile floor, tiled ceiling, three shelving units stocked with MultiMesh goods, a panelled counter with till, display case and props, a glass drinks cooler, framed art, a live clock, plants, a green EXIT door and a backlit shop-name board. Press E at the door to come back out to the street where you left. Entrances are placed deterministically and rebuilt as you travel; the system costs nothing inside the city until you are near a storefront. Quality tiers gate the extras: low hides dust, light shafts, the accent lights, the extra props and the storefront window dressing, and updates the reflection probe once; medium adds dust, the accent lights, one shadowed pendant and the full storefront dressing; high and ultra add all props, light shafts, two shadowed pendants and an always-updating probe.
- **GTA V-style HUD and minimap**: the corner radar is a rounded, shadowed, framed heading-up minimap (`scripts/radar.gd`, `shaders/radar.gdshader`) in a GTA V palette with a violet GPS route, rim north badge, player arrow, destination blip and distance pill; under it sit green health, blue armor and yellow special bars. The bottom-right credit strip is gone (credits remain in this file).
- **Upgraded materials**: clearcoat two-scale flake car paint with fresnel sheen and orange-peel micro normals, refractive bay water with depth-aware screen refraction, sun glitter and shore foam, richer billowing steam with self-shadowing and night tint, shopfronts with varied sign palettes, awnings, neon underglow and lit interior shelves/hanging lights, view-dependent leaf translucency, and micro-detail PBR breakup on terrain and asphalt. Wet-surface response from the rain toggle applies on top.
- **Night sky and controlled bloom**: night uses a dedicated procedural sky shader (`shaders/sky_night.gdshader`) with layered stars, a faint Milky Way, a shaded moon that matches the cool moon light direction and warm horizon light pollution. HDR glow is kept high-threshold and low-bloom so bright lanterns, lamps and the sun disc glow softly instead of whiting out the frame; the sun disc in the daytime sky shader carries its own soft aureole.
- **Cinematic post pass**: `shaders/post_fx.glsl` (medium and up, skipped on low) adds two layers of slanted rain streaks when rain is on, a soft sun lens flare with an anamorphic streak and three faint ghosts, and on high/ultra light unsharp-mask sharpening, split-tone colour grading (cool shadows, warm highlights), a gentle lens vignette and corner chromatic fringing.
- **Weather response**: the `wetness` global shader parameter not only fills puddles and darkens roads, but also darkens and glosses building facades (with run-off streaks, less on glass), roofs, terrain and foliage; rain also thickens and cools the air and slightly desaturates the grade.
- **Streaming LOD with hysteresis**: city tiles switch between four detail levels, and only drop or gain a level once clearly past a boundary, so tiles at a boundary do not rebuild back and forth.
- **Frustum culling**: the engine culls instances against the camera; in addition only street lamps inside the view frustum receive one of the pooled dynamic lights, and pedestrians well outside the view stop animating their skeletons and are hidden until they come back into view.
- **Occlusion culling**: tall, sizeable building footprints are extruded into closed prism occluders per tile (`ArrayOccluder3D`), so whole blocks hidden behind downtown towers are skipped.
- **Light baking**: on worker threads each tile bakes a 65 x 65 ambient occlusion map from the building massing and an eight-direction horizon scan; terrain and road shaders sample it as `AO`, so streets next to tall walls get contact shading even without SSAO.
- **Mesh quantization**: procedurally built meshes are stored with Godot's compressed vertex attributes (`ARRAY_FLAG_COMPRESS_ATTRIBUTES`); the custom channel stays full-precision RGBA float because the shaders read exact values from it.
- **Draw call batching and trim sheets**: window walls and the shared trim-sheet ironwork, awnings and fittings of a tile are merged into a single surface and material after the collision triangles have been read.
- **Procedural generation**: city tiles, facades, streets, terrain, clouds and the soundscape are all generated in code from the map data.
- **Audio synthesis**: `scripts/audio_synth.gd` synthesizes looping 16-bit PCM city hum, wind and rain beds at startup; no audio files are shipped for ambience.
- **Tree shaking / detail stripping**: low graphics skip the fine near-tile fittings entirely, thin trees and parked cars, and shorten the parked/traffic proxy distances; replaced tile nodes are freed, and the rain voice only plays while rain is fading out.

## Vehicles
Eighteen cars, a motorcycle and a bicycle with suspension, tyre grip, drifting, tyre smoke and skid marks
(`scripts/vehicle_specs.gd`, `scripts/model_rig.gd`, `scripts/vehicle.gd`, `scripts/garage.gd`). Every one of them is
built from a real `.glb` model in `assets/cars/`; the same models fill the streets as parked cars and AI traffic.
There is no car called "Z8" in the asset pack - the Camaro-style asset is `Z28.glb` ("Z28"), and that is the car used
everywhere the request meant Z8. The Concept GT is a third-party model, see `assets/cars/LICENSE.txt`. The
motorcycle and bicycle meshes are described in `scripts/bike_mesh.gd` on top of `scripts/car_mesh.gd`.

## What is real and what is generated
- Real: street layout and names, building footprints and heights, hills and coastline.
- Generated: building fronts, windows, materials, trees, cars and people. They are not photographs of
  the real buildings. Well-known landmarks are simplified models.

## Folders
`data/` map data, `assets/` textures, skies and people, `scripts/`, `shaders/`, `scenes/`.

If you export a build, add `*.pack, *.gz, *.json, *.bin` to the export preset's include filter.

## Credits and licences
- Supra: model supplied by the project owner, converted with `tools/obj_to_car.py`. Check its licence before sharing it.
- Concept GT: "Car Concept" from the Khronos glTF Sample Assets, (c) Darmstadt Graphics Group, based on a CC0 model by
  Unity Fan. CC BY 4.0, https://creativecommons.org/licenses/by/4.0/ . Logo and number plate removed. Keep this credit.
- Map data: (c) OpenStreetMap contributors, Open Database License (ODbL) 1.0,
  https://www.openstreetmap.org/copyright . If you ship a game with this map, show that credit.
  If you publish a changed version of the data in `data/`, it has to stay under ODbL.
- Elevation: U.S. Geological Survey (public domain).
- Textures and skies: ambientCG and Poly Haven (CC0).
- People and their walking motion: Microsoft Rocketbox avatar library, MIT licence
  (see `assets/people/LICENSE.txt`).
- Neighbourhood outlines: codeforgermany/click_that_hood.

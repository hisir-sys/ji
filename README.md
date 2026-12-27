# SF Real Map (Godot 4.4 or newer)

San Francisco at true scale (1 unit = 1 metre), built from real street, building and elevation data.

## Run it
1. Clone this repo (or Code > Download ZIP and unzip it).
2. Open Godot 4.4+ (standard build), click Import, pick `project.godot`.
3. Wait for the first import to finish, then press F5.

## Controls
| Key | Action |
|---|---|
| WASD / arrows, mouse | Move, look |
| Shift / Space | Run / jump (swim up in water) |
| E | Get in or out of a car or bike |
| B | Bring the next car or bike to you |
| In a vehicle: W/S, A/D, Space, X | Throttle and brake, steer, handbrake drift, flip upright |
| F | Fly on and off (Space up, C down, Shift fast) |
| T / Shift+T | Next / previous place |
| M | Full map (click to travel, right-click to set the GPS) |
| N | Day, sunset, night |
| G | Graphics: low, medium, high |
| V / mouse wheel | First person / camera distance |
| R / H / Esc | Back to start / help / release mouse |

Needs a graphics card with Vulkan (Forward+). If it runs slowly, press G until it says "low".

## Vehicles
Six cars and two motorbikes with suspension, tyre grip, drifting, tyre smoke and skid marks
(`scripts/vehicle.gd`, `scripts/garage.gd`). They are original generic designs built in code, not real makes.

## What is real and what is generated
- Real: street layout and names, building footprints and heights, hills and coastline.
- Generated: building fronts, windows, materials, trees, cars and people. They are not photographs of
  the real buildings. Well-known landmarks are simplified models.

## Folders
`data/` map data, `assets/` textures, skies and people, `scripts/`, `shaders/`, `scenes/`.

If you export a build, add `*.pack, *.gz, *.json, *.bin` to the export preset's include filter.

## Credits and licences
- Map data: (c) OpenStreetMap contributors, Open Database License (ODbL) 1.0,
  https://www.openstreetmap.org/copyright . If you ship a game with this map, show that credit.
  If you publish a changed version of the data in `data/`, it has to stay under ODbL.
- Elevation: U.S. Geological Survey (public domain).
- Textures and skies: ambientCG and Poly Haven (CC0).
- People and their walking motion: Microsoft Rocketbox avatar library, MIT licence
  (see `assets/people/LICENSE.txt`).
- Neighbourhood outlines: codeforgermany/click_that_hood.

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
| Q / K | Car doors / rear-view mirror |
| In a vehicle: W/S, A/D, Space, X | Throttle and brake, steer, handbrake drift, flip upright |
| F | Fly on and off (Space up, C down, Shift fast) |
| T / Shift+T | Next / previous place |
| M | Full map (click to travel, right-click to set the GPS) |
| N | Day, sunset, night |
| G | Graphics: low, medium, high |
| P | Rain on and off |
| O | Motion blur on and off |
| V / mouse wheel | First person / camera distance |
| R / H / Esc | Back to start / help / release mouse |

Needs a graphics card with Vulkan (Forward+). If it runs slowly, press G until it says "low".

## Vehicles
Fifteen cars, three motorbikes and a scooter with suspension, tyre grip, drifting, tyre smoke and skid marks
(`scripts/vehicle.gd`, `scripts/garage.gd`). The bodies are original generic designs built in code (`scripts/car_mesh.gd`,
`scripts/bike_mesh.gd`), not real makes. The Concept GT is a model, see `assets/cars/LICENSE.txt`.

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

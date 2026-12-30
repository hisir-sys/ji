class_name SFInteriors
extends Node3D
## Enterable shops: richly built procedural storefronts along nearby pavements and one real
## walk-in room under the map (shelves of goods, panelled counter, glass display case, drinks
## cooler, framed art, plants, themed wallpaper / floor / ceiling, reflection probe, dust, EXIT).
## Everything is built once in setup(); themes and quality tiers only re-tint / toggle nodes.

const NAMES: Array[String] = ["Golden Gate Deli", "Bay City Books", "Mission Street Coffee", "Fisherman's Fresh",
		"Nob Hill Market", "Presidio Hardware", "Embarcadero Pizza", "Haight Records", "Twin Peaks Bakery",
		"Chinatown Tea House", "Marina Cleaners", "Castro Flowers", "Sunset Surf Shop", "Union Square Gifts"]
## [primary, sign board, wall, trim, light, counter]
const THEMES: Array = [
		[Color(0.62, 0.2, 0.14), Color(0.93, 0.88, 0.72), Color(0.84, 0.78, 0.66), Color(0.3, 0.17, 0.1), Color(1.0, 0.86, 0.65), Color(0.45, 0.22, 0.14)],
		[Color(0.12, 0.36, 0.4), Color(0.92, 0.84, 0.56), Color(0.76, 0.8, 0.72), Color(0.22, 0.16, 0.12), Color(1.0, 0.9, 0.72), Color(0.2, 0.32, 0.34)],
		[Color(0.3, 0.19, 0.13), Color(0.94, 0.9, 0.8), Color(0.82, 0.74, 0.62), Color(0.16, 0.12, 0.1), Color(1.0, 0.82, 0.6), Color(0.3, 0.2, 0.14)],
		[Color(0.14, 0.42, 0.22), Color(0.94, 0.94, 0.88), Color(0.8, 0.86, 0.78), Color(0.1, 0.24, 0.14), Color(0.95, 0.96, 0.85), Color(0.16, 0.34, 0.2)],
		[Color(0.72, 0.22, 0.1), Color(0.95, 0.9, 0.75), Color(0.88, 0.82, 0.62), Color(0.2, 0.22, 0.12), Color(1.0, 0.84, 0.6), Color(0.42, 0.2, 0.12)],
		[Color(0.3, 0.16, 0.42), Color(0.96, 0.84, 0.3), Color(0.78, 0.76, 0.84), Color(0.1, 0.1, 0.12), Color(0.96, 0.88, 0.95), Color(0.18, 0.12, 0.24)],
		[Color(0.7, 0.24, 0.4), Color(0.9, 0.94, 0.86), Color(0.88, 0.8, 0.78), Color(0.14, 0.26, 0.16), Color(1.0, 0.9, 0.86), Color(0.4, 0.3, 0.22)],
		[Color(0.1, 0.38, 0.56), Color(0.95, 0.88, 0.68), Color(0.86, 0.82, 0.72), Color(0.3, 0.26, 0.22), Color(1.0, 0.94, 0.82), Color(0.18, 0.3, 0.4)],
		[Color(0.72, 0.38, 0.42), Color(0.97, 0.9, 0.78), Color(0.9, 0.8, 0.72), Color(0.25, 0.15, 0.1), Color(1.0, 0.88, 0.72), Color(0.5, 0.3, 0.2)],
		[Color(0.12, 0.42, 0.3), Color(0.95, 0.88, 0.62), Color(0.78, 0.84, 0.72), Color(0.42, 0.1, 0.08), Color(1.0, 0.9, 0.72), Color(0.3, 0.12, 0.08)],
		[Color(0.16, 0.46, 0.72), Color(0.96, 0.97, 0.98), Color(0.8, 0.86, 0.9), Color(0.1, 0.16, 0.3), Color(0.9, 0.95, 1.0), Color(0.3, 0.42, 0.55)],
		[Color(0.82, 0.3, 0.48), Color(0.98, 0.93, 0.86), Color(0.82, 0.9, 0.82), Color(0.12, 0.3, 0.16), Color(1.0, 0.9, 0.92), Color(0.35, 0.45, 0.35)],
		[Color(0.1, 0.5, 0.62), Color(0.96, 0.88, 0.7), Color(0.9, 0.86, 0.72), Color(0.36, 0.24, 0.14), Color(1.0, 0.94, 0.82), Color(0.12, 0.34, 0.42)],
		[Color(0.42, 0.22, 0.56), Color(0.95, 0.88, 0.62), Color(0.84, 0.8, 0.9), Color(0.12, 0.1, 0.14), Color(0.96, 0.9, 1.0), Color(0.22, 0.14, 0.3)],
]
const PRODUCT_COLOURS: Array[Color] = [Color(0.82, 0.2, 0.16), Color(0.95, 0.55, 0.14), Color(0.96, 0.82, 0.24),
		Color(0.32, 0.68, 0.3), Color(0.16, 0.62, 0.62), Color(0.2, 0.42, 0.8), Color(0.55, 0.32, 0.72),
		Color(0.86, 0.42, 0.6), Color(0.92, 0.88, 0.78), Color(0.48, 0.32, 0.2)]
const LEAF_COLOURS: Array[Color] = [Color(0.2, 0.46, 0.2), Color(0.28, 0.56, 0.24), Color(0.16, 0.38, 0.22), Color(0.36, 0.6, 0.3)]
const QUALITY_LEVELS: Array[String] = ["low", "medium", "high", "ultra"]
## The room sits this far below the street, directly under the shop the player walked into, so the
## city keeps streaming, the radar and everything else still see the player at the same street corner.
const ROOM_DEPTH := -420.0
const ROOM_HX := 4.5
const ROOM_HZ := 3.5
const MAX_ENTRANCES := 8
const REACH := 3.5
const DOOR_XZ := Vector2(0.0, 3.1)
## Per-theme interior / storefront styling. Index matches THEMES.
## keys: pattern, paper, ink, wainscot, floor [style, a, b, c, grout, tile, gloss], ceiling [pattern, a, b],
## counter [a, b, paint, planks], top [a, b, gloss, paint], door [a, b, planks], neon, art [3 styles],
## display, ext [style, a, b, mortar], tagline, mix [4 goods kinds per shelf row]
const STYLES: Array[Dictionary] = [
	{"pattern": 0, "paper": Color(0.86, 0.8, 0.66), "ink": Color(0.7, 0.45, 0.25), "wainscot": Color(0.36, 0.19, 0.11),
		"floor": [0, Color(0.87, 0.84, 0.75), Color(0.11, 0.12, 0.15), Color(0.5, 0.5, 0.5), Color(0.28, 0.26, 0.22), 0.58, 0.88],
		"ceiling": [1, Color(0.84, 0.8, 0.72), Color(0.42, 0.36, 0.28)],
		"counter": [Color(0.5, 0.24, 0.14), Color(0.24, 0.1, 0.05), 0.25, 1], "top": [Color(0.36, 0.22, 0.13), Color(0.16, 0.09, 0.05), 0.95, 0.0],
		"door": [Color(0.34, 0.2, 0.12), Color(0.16, 0.09, 0.05), 1], "neon": Color(1.0, 0.62, 0.28), "art": [0, 4, 5], "display": 0,
		"ext": [0, Color(0.56, 0.22, 0.15), Color(0.4, 0.15, 0.11), Color(0.72, 0.68, 0.6)], "tagline": "SANDWICHES\nFRESH BREAD", "mix": [4, 3, 2, 1]},
	{"pattern": 3, "paper": Color(0.52, 0.63, 0.52), "ink": Color(0.3, 0.4, 0.3), "wainscot": Color(0.24, 0.15, 0.1),
		"floor": [1, Color(0.5, 0.4, 0.3), Color(0.2, 0.11, 0.06), Color(0.58, 0.38, 0.21), Color(0.1, 0.07, 0.05), 0.9, 0.45],
		"ceiling": [2, Color(0.44, 0.3, 0.18), Color(0.22, 0.14, 0.08)],
		"counter": [Color(0.2, 0.32, 0.32), Color(0.08, 0.14, 0.14), 0.55, 1], "top": [Color(0.4, 0.26, 0.15), Color(0.2, 0.11, 0.06), 0.9, 0.0],
		"door": [Color(0.22, 0.15, 0.1), Color(0.1, 0.07, 0.05), 1], "neon": Color(1.0, 0.7, 0.36), "art": [1, 3, 2], "display": 1,
		"ext": [1, Color(0.63, 0.6, 0.54), Color(0.5, 0.47, 0.42), Color(0.3, 0.28, 0.25)], "tagline": "NEW & USED\nBOOKS", "mix": [0, 0, 0, 0]},
	{"pattern": 2, "paper": Color(0.78, 0.68, 0.54), "ink": Color(0.48, 0.34, 0.2), "wainscot": Color(0.2, 0.13, 0.09),
		"floor": [0, Color(0.84, 0.74, 0.6), Color(0.5, 0.26, 0.16), Color(0.5, 0.5, 0.5), Color(0.27, 0.2, 0.15), 0.42, 0.75],
		"ceiling": [2, Color(0.47, 0.32, 0.2), Color(0.24, 0.15, 0.09)],
		"counter": [Color(0.36, 0.22, 0.13), Color(0.16, 0.09, 0.05), 0.15, 1], "top": [Color(0.2, 0.12, 0.07), Color(0.08, 0.05, 0.03), 0.95, 0.0],
		"door": [Color(0.28, 0.17, 0.1), Color(0.13, 0.08, 0.05), 1], "neon": Color(1.0, 0.66, 0.32), "art": [4, 3, 0], "display": 2,
		"ext": [0, Color(0.48, 0.3, 0.2), Color(0.34, 0.2, 0.13), Color(0.55, 0.5, 0.44)], "tagline": "ESPRESSO\n& PASTRY", "mix": [2, 1, 3, 4]},
	{"pattern": 4, "paper": Color(0.7, 0.79, 0.77), "ink": Color(0.55, 0.68, 0.68), "wainscot": Color(0.1, 0.28, 0.21),
		"floor": [3, Color(0.82, 0.9, 0.9), Color(0.42, 0.62, 0.66), Color(0.62, 0.78, 0.8), Color(0.3, 0.38, 0.4), 0.2, 0.9],
		"ceiling": [0, Color(0.82, 0.86, 0.85), Color(0.56, 0.6, 0.6)],
		"counter": [Color(0.16, 0.36, 0.24), Color(0.06, 0.16, 0.1), 0.5, 1], "top": [Color(0.74, 0.78, 0.8), Color(0.5, 0.55, 0.58), 1.0, 1.0],
		"door": [Color(0.12, 0.3, 0.2), Color(0.05, 0.14, 0.09), 1], "neon": Color(0.5, 0.9, 1.0), "art": [0, 3, 2], "display": 4,
		"ext": [2, Color(0.74, 0.82, 0.78), Color(0.6, 0.7, 0.66), Color(0.3, 0.36, 0.34)], "tagline": "CATCH OF\nTHE DAY", "mix": [4, 2, 1, 3]},
	{"pattern": 0, "paper": Color(0.88, 0.82, 0.66), "ink": Color(0.75, 0.42, 0.2), "wainscot": Color(0.42, 0.22, 0.12),
		"floor": [0, Color(0.9, 0.85, 0.7), Color(0.42, 0.2, 0.12), Color(0.5, 0.5, 0.5), Color(0.3, 0.24, 0.16), 0.48, 0.82],
		"ceiling": [0, Color(0.85, 0.81, 0.71), Color(0.56, 0.54, 0.48)],
		"counter": [Color(0.52, 0.26, 0.14), Color(0.24, 0.11, 0.05), 0.3, 1], "top": [Color(0.32, 0.2, 0.12), Color(0.14, 0.08, 0.04), 0.9, 0.0],
		"door": [Color(0.4, 0.2, 0.1), Color(0.18, 0.09, 0.04), 1], "neon": Color(1.0, 0.6, 0.2), "art": [5, 4, 1], "display": 4,
		"ext": [0, Color(0.66, 0.36, 0.2), Color(0.5, 0.24, 0.13), Color(0.75, 0.7, 0.6)], "tagline": "FRESH PRODUCE\nDAILY", "mix": [3, 4, 1, 0]},
	{"pattern": 3, "paper": Color(0.68, 0.64, 0.76), "ink": Color(0.4, 0.36, 0.5), "wainscot": Color(0.17, 0.16, 0.22),
		"floor": [2, Color(0.56, 0.51, 0.46), Color(0.42, 0.3, 0.2), Color(0.2, 0.22, 0.26), Color(0.3, 0.28, 0.26), 0.5, 0.55],
		"ceiling": [1, Color(0.74, 0.72, 0.78), Color(0.36, 0.35, 0.4)],
		"counter": [Color(0.26, 0.16, 0.36), Color(0.1, 0.06, 0.16), 0.55, 1], "top": [Color(0.46, 0.36, 0.2), Color(0.2, 0.14, 0.06), 0.85, 0.35],
		"door": [Color(0.2, 0.12, 0.3), Color(0.08, 0.05, 0.14), 1], "neon": Color(0.75, 0.55, 1.0), "art": [1, 5, 3], "display": 3,
		"ext": [1, Color(0.55, 0.52, 0.6), Color(0.44, 0.42, 0.5), Color(0.25, 0.24, 0.3)], "tagline": "TOOLS\n& PAINT", "mix": [1, 2, 3, 4]},
	{"pattern": 1, "paper": Color(0.88, 0.8, 0.74), "ink": Color(0.68, 0.28, 0.42), "wainscot": Color(0.16, 0.3, 0.2),
		"floor": [0, Color(0.9, 0.85, 0.78), Color(0.58, 0.16, 0.16), Color(0.5, 0.5, 0.5), Color(0.34, 0.26, 0.22), 0.36, 0.88],
		"ceiling": [2, Color(0.46, 0.3, 0.2), Color(0.22, 0.14, 0.09)],
		"counter": [Color(0.5, 0.24, 0.14), Color(0.22, 0.1, 0.05), 0.3, 1], "top": [Color(0.72, 0.68, 0.62), Color(0.45, 0.42, 0.38), 0.9, 0.8],
		"door": [Color(0.36, 0.2, 0.12), Color(0.16, 0.09, 0.05), 1], "neon": Color(1.0, 0.45, 0.32), "art": [5, 4, 0], "display": 2,
		"ext": [2, Color(0.88, 0.76, 0.68), Color(0.76, 0.62, 0.54), Color(0.5, 0.35, 0.28)], "tagline": "HOT PIZZA\nBY THE SLICE", "mix": [4, 2, 0, 3]},
	{"pattern": 2, "paper": Color(0.84, 0.74, 0.56), "ink": Color(0.2, 0.42, 0.62), "wainscot": Color(0.16, 0.18, 0.28),
		"floor": [0, Color(0.82, 0.8, 0.76), Color(0.1, 0.3, 0.48), Color(0.7, 0.3, 0.2), Color(0.14, 0.14, 0.16), 0.5, 0.85],
		"ceiling": [1, Color(0.76, 0.74, 0.72), Color(0.3, 0.3, 0.32)],
		"counter": [Color(0.18, 0.3, 0.42), Color(0.07, 0.12, 0.18), 0.55, 1], "top": [Color(0.3, 0.2, 0.12), Color(0.12, 0.08, 0.05), 0.95, 0.0],
		"door": [Color(0.14, 0.24, 0.36), Color(0.06, 0.1, 0.16), 1], "neon": Color(0.3, 0.75, 1.0), "art": [3, 1, 4], "display": 3,
		"ext": [0, Color(0.3, 0.34, 0.42), Color(0.2, 0.24, 0.32), Color(0.6, 0.6, 0.62)], "tagline": "VINYL\nLIVE MUSIC", "mix": [0, 1, 2, 0]},
	{"pattern": 0, "paper": Color(0.94, 0.86, 0.8), "ink": Color(0.8, 0.52, 0.52), "wainscot": Color(0.44, 0.27, 0.18),
		"floor": [0, Color(0.94, 0.9, 0.82), Color(0.3, 0.2, 0.16), Color(0.5, 0.5, 0.5), Color(0.5, 0.44, 0.36), 0.32, 0.62],
		"ceiling": [2, Color(0.52, 0.36, 0.24), Color(0.26, 0.17, 0.1)],
		"counter": [Color(0.56, 0.34, 0.22), Color(0.28, 0.15, 0.09), 0.2, 1], "top": [Color(0.86, 0.8, 0.7), Color(0.55, 0.48, 0.4), 0.8, 1.0],
		"door": [Color(0.42, 0.26, 0.16), Color(0.2, 0.12, 0.07), 1], "neon": Color(1.0, 0.72, 0.5), "art": [4, 2, 5], "display": 0,
		"ext": [2, Color(0.94, 0.86, 0.78), Color(0.84, 0.72, 0.66), Color(0.6, 0.45, 0.4)], "tagline": "FRESH BAKED\nBREAD", "mix": [4, 3, 0, 3]},
	{"pattern": 1, "paper": Color(0.8, 0.84, 0.72), "ink": Color(0.3, 0.5, 0.36), "wainscot": Color(0.37, 0.14, 0.1),
		"floor": [0, Color(0.85, 0.86, 0.74), Color(0.22, 0.42, 0.32), Color(0.5, 0.5, 0.5), Color(0.3, 0.3, 0.24), 0.4, 0.72],
		"ceiling": [2, Color(0.42, 0.28, 0.16), Color(0.2, 0.13, 0.07)],
		"counter": [Color(0.4, 0.15, 0.1), Color(0.18, 0.06, 0.04), 0.25, 1], "top": [Color(0.26, 0.12, 0.08), Color(0.1, 0.05, 0.03), 0.95, 0.0],
		"door": [Color(0.3, 0.1, 0.07), Color(0.12, 0.04, 0.03), 1], "neon": Color(0.45, 1.0, 0.65), "art": [2, 3, 5], "display": 0,
		"ext": [0, Color(0.52, 0.2, 0.16), Color(0.36, 0.12, 0.1), Color(0.72, 0.62, 0.5)], "tagline": "TEA & DIM SUM\nALL DAY", "mix": [3, 2, 3, 1]},
	{"pattern": 4, "paper": Color(0.78, 0.86, 0.92), "ink": Color(0.6, 0.72, 0.82), "wainscot": Color(0.16, 0.28, 0.44),
		"floor": [0, Color(0.9, 0.94, 0.96), Color(0.3, 0.5, 0.72), Color(0.5, 0.5, 0.5), Color(0.5, 0.56, 0.6), 0.45, 0.9],
		"ceiling": [0, Color(0.84, 0.88, 0.92), Color(0.56, 0.6, 0.64)],
		"counter": [Color(0.24, 0.4, 0.56), Color(0.1, 0.18, 0.28), 0.6, 1], "top": [Color(0.82, 0.86, 0.9), Color(0.55, 0.6, 0.66), 1.0, 1.0],
		"door": [Color(0.16, 0.3, 0.5), Color(0.07, 0.14, 0.26), 1], "neon": Color(0.55, 0.85, 1.0), "art": [0, 1, 3], "display": 3,
		"ext": [1, Color(0.72, 0.78, 0.84), Color(0.6, 0.66, 0.74), Color(0.35, 0.4, 0.48)], "tagline": "DRY CLEANING\nALTERATIONS", "mix": [4, 2, 3, 1]},
	{"pattern": 0, "paper": Color(0.84, 0.9, 0.82), "ink": Color(0.55, 0.68, 0.52), "wainscot": Color(0.16, 0.32, 0.2),
		"floor": [2, Color(0.86, 0.84, 0.8), Color(0.55, 0.65, 0.5), Color(0.82, 0.4, 0.5), Color(0.5, 0.48, 0.44), 0.5, 0.8],
		"ceiling": [0, Color(0.84, 0.86, 0.8), Color(0.56, 0.6, 0.54)],
		"counter": [Color(0.3, 0.42, 0.3), Color(0.12, 0.18, 0.12), 0.45, 1], "top": [Color(0.8, 0.76, 0.68), Color(0.5, 0.46, 0.4), 0.9, 1.0],
		"door": [Color(0.2, 0.34, 0.22), Color(0.08, 0.14, 0.09), 1], "neon": Color(1.0, 0.5, 0.72), "art": [2, 0, 4], "display": 4,
		"ext": [2, Color(0.86, 0.9, 0.84), Color(0.74, 0.8, 0.72), Color(0.45, 0.55, 0.45)], "tagline": "FRESH FLOWERS\nBOUQUETS", "mix": [3, 2, 4, 3]},
	{"pattern": 3, "paper": Color(0.56, 0.74, 0.78), "ink": Color(0.32, 0.5, 0.56), "wainscot": Color(0.36, 0.24, 0.14),
		"floor": [1, Color(0.5, 0.4, 0.3), Color(0.3, 0.2, 0.12), Color(0.68, 0.52, 0.34), Color(0.2, 0.14, 0.09), 0.9, 0.45],
		"ceiling": [2, Color(0.46, 0.32, 0.2), Color(0.22, 0.14, 0.09)],
		"counter": [Color(0.16, 0.36, 0.42), Color(0.06, 0.15, 0.18), 0.5, 1], "top": [Color(0.56, 0.4, 0.24), Color(0.28, 0.18, 0.1), 0.9, 0.0],
		"door": [Color(0.12, 0.3, 0.36), Color(0.05, 0.12, 0.15), 1], "neon": Color(0.35, 0.95, 0.95), "art": [0, 3, 5], "display": 3,
		"ext": [0, Color(0.78, 0.7, 0.56), Color(0.62, 0.54, 0.42), Color(0.86, 0.82, 0.72)], "tagline": "SURF & SKATE\nRENTALS", "mix": [3, 1, 2, 1]},
	{"pattern": 2, "paper": Color(0.86, 0.82, 0.92), "ink": Color(0.58, 0.42, 0.72), "wainscot": Color(0.2, 0.14, 0.28),
		"floor": [0, Color(0.9, 0.88, 0.94), Color(0.3, 0.2, 0.38), Color(0.5, 0.5, 0.5), Color(0.3, 0.28, 0.34), 0.38, 0.9],
		"ceiling": [1, Color(0.8, 0.78, 0.86), Color(0.38, 0.36, 0.44)],
		"counter": [Color(0.3, 0.18, 0.4), Color(0.12, 0.07, 0.18), 0.55, 1], "top": [Color(0.2, 0.14, 0.26), Color(0.08, 0.05, 0.12), 0.95, 0.0],
		"door": [Color(0.26, 0.14, 0.36), Color(0.1, 0.05, 0.16), 1], "neon": Color(0.85, 0.55, 1.0), "art": [1, 2, 3], "display": 3,
		"ext": [1, Color(0.5, 0.46, 0.56), Color(0.38, 0.34, 0.46), Color(0.22, 0.2, 0.28)], "tagline": "GIFTS &\nSOUVENIRS", "mix": [0, 3, 4, 2]},
]

var city: SFCity
var player: SFPlayer
var hud: SFHud

var _entrances: Array[Dictionary] = []
var _scanned_at := Vector3.INF
var _retry := 0.0
var _inside := false
var _cooldown := 0.0
var _prompted := -1
var _outside_at := Vector3.ZERO
var _outside_yaw := 0.0
var _current := -1
var _quality := ""
var _built := false
var _theme_now := 0
var _night := -1.0

var _mats := {}
# room
var _room: Node3D
var _probe: ReflectionProbe
var _lights: Array[OmniLight3D] = []
var _lights_main: Array[OmniLight3D] = []
var _lights_extra: Array[OmniLight3D] = []
var _sf_lights: Array[OmniLight3D] = []
var _room_low_hide: Array[Node3D] = []
var _room_mid_hide: Array[Node3D] = []
var _room_high_hide: Array[Node3D] = []
var _sf_low_hide: Array[Node3D] = []
var _dust: GPUParticles3D
var _shafts: Array[MeshInstance3D] = []
var _goods: Array[Dictionary] = []
var _leaf_mats: Array[ShaderMaterial] = []
var _m_wall: ShaderMaterial
var _m_floor: ShaderMaterial
var _m_ceiling: ShaderMaterial
var _m_trim: ShaderMaterial
var _m_counter: ShaderMaterial
var _m_top: ShaderMaterial
var _m_shelf: ShaderMaterial
var _m_board: ShaderMaterial
var _m_door: ShaderMaterial
var _m_door_panel: ShaderMaterial
var _m_sign_glow: ShaderMaterial
var _m_lightdiff: ShaderMaterial
var _m_bulb: ShaderMaterial
var _m_cooler_glow: ShaderMaterial
var _m_screen: ShaderMaterial
var _m_exit_glow: ShaderMaterial
var _m_shaft: ShaderMaterial
var _m_clock_face: StandardMaterial3D
var _m_case_glass: ShaderMaterial
var _m_cooler_glass: ShaderMaterial
var _m_brass: StandardMaterial3D
var _m_iron: StandardMaterial3D
var _m_dark: StandardMaterial3D
var _m_white: StandardMaterial3D
var _m_mat: StandardMaterial3D
var _m_exit_mat: StandardMaterial3D
var _m_labelstrip: StandardMaterial3D
var _m_soil: StandardMaterial3D
var _m_stone_light: StandardMaterial3D
var _m_coir: StandardMaterial3D
var _m_cooler: StandardMaterial3D
var _m_shade: StandardMaterial3D
var _m_goods_matte: StandardMaterial3D
var _m_goods_gloss: StandardMaterial3D
var _m_windows: StandardMaterial3D
var _arts: Array[ShaderMaterial] = []
var _art_styles: Array[int] = []
var _art_mats: Array[ShaderMaterial] = []
var _art_slots: Array[int] = []
var _shop_label: Label3D
var _exit_label: Label3D
var _clock_hands: Array[Node3D] = []
var _dot_tex: GradientTexture2D


func setup(city_: SFCity, player_: SFPlayer, hud_: SFHud) -> void:
	city = city_
	player = player_
	hud = hud_
	_ensure_action()
	_build_room()
	if _quality == "":
		_quality = city.quality if QUALITY_LEVELS.has(city.quality) else "high"
	_built = true
	_apply_theme(0, NAMES[0])
	_apply_quality()


func _ensure_action() -> void:
	if InputMap.has_action("enter_vehicle"):
		return
	InputMap.add_action("enter_vehicle")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_E
	InputMap.action_add_event("enter_vehicle", k)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_X
	InputMap.action_add_event("enter_vehicle", b)


## Graphics tier for the shop interiors and storefront extras ("low", "medium", "high", "ultra").
## Safe to call before or after setup(); the tier is remembered and applied once the room exists.
func set_quality(value: String) -> void:
	var v := value.to_lower()
	if not QUALITY_LEVELS.has(v):
		v = "high"
	_quality = v
	if _built:
		_apply_quality()


func _quality_tier() -> int:
	return maxi(QUALITY_LEVELS.find(_quality), 0)


func _apply_quality() -> void:
	var tier := _quality_tier()
	var low := tier == 0
	for n in _room_low_hide:
		if is_instance_valid(n):
			n.visible = not low
	for n in _room_mid_hide:
		if is_instance_valid(n):
			n.visible = tier >= 2
	for n in _room_high_hide:
		if is_instance_valid(n):
			n.visible = tier >= 2
	for n in _sf_low_hide:
		if is_instance_valid(n):
			n.visible = not low
	# shadows: none on low, the left ceiling light on medium, both main lights on high / ultra
	for i in _lights_main.size():
		_lights_main[i].shadow_enabled = tier >= 2 or (tier == 1 and i == 0)
	if _dust != null:
		_dust.visible = not low
		_dust.emitting = not low
		if tier >= 3:
			_dust.amount = 48
		elif tier == 2:
			_dust.amount = 42
		else:
			_dust.amount = 34
	for l in _lights_extra:
		if is_instance_valid(l):
			l.visible = not low
	if _probe != null:
		_probe.ambient_color_energy = 0.38 if low else 0.46
		_update_probe(true)
	_update_storefront_lights(true)


## Called when the player travels elsewhere: forget the old shop and rebuild entrances at the new place.
func reset() -> void:
	_inside = false
	_current = -1
	_prompted = -1
	_cooldown = 0.2
	_scanned_at = Vector3.INF
	if player != null:
		player.indoors = false
	_clear_entrances()
	_update_probe(true)


func is_inside() -> bool:
	return _inside


## Nearest entrance marker to the player within `reach` metres, or an empty dictionary.
func nearest_entrance(reach: float) -> Dictionary:
	if _entrances.is_empty() or player == null:
		return {}
	var here := player.global_position
	var best: Dictionary = {}
	var best_d := reach
	for e in _entrances:
		var at: Vector3 = e.at
		var d := at.distance_to(here)
		if d < best_d:
			best_d = d
			best = e
	return best


func _unhandled_input(event: InputEvent) -> void:
	if city == null or player == null or hud == null or _cooldown > 0.0:
		return
	if player.held or hud.map_open():
		return
	if not event.is_action_pressed("enter_vehicle"):
		return
	var handled := false
	if _inside:
		_try_exit()
		handled = true
	elif player.vehicle == null and not player.flying:
		var e := nearest_entrance(REACH)
		if not e.is_empty():
			_enter(e)
			handled = true
	if handled:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if city == null or player == null or hud == null:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_update_storefront_lights(false)
	if _inside:
		_update_clock()
	if _inside or player.vehicle != null or player.flying or player.held or hud.map_open():
		return
	_retry -= delta
	if _retry <= 0.0:
		_retry = 1.2
		if _entrances.is_empty() or player.global_position.distance_to(_scanned_at) > 120.0:
			_scan()
	if _entrances.is_empty():
		return
	var near := nearest_entrance(REACH + 2.0)
	if near.is_empty():
		_prompted = -1
		return
	var at: Vector3 = near.at
	var idx: int = int(near.index)
	if player.global_position.distance_to(at) < REACH and _prompted != idx:
		_prompted = idx
		hud.toast("Press E to enter " + str(near.name))


func _enter(e: Dictionary) -> void:
	_outside_at = player.global_position
	_outside_yaw = player.view_yaw()
	_inside = true
	_cooldown = 0.4
	_prompted = -1
	var theme: int = int(e.theme)
	_current = int(e.index)
	_apply_theme(theme, str(e.name))
	var room_pos := Vector3(_outside_at.x, ROOM_DEPTH, _outside_at.z)
	_room.position = room_pos
	_update_probe(true)
	player.indoors = true
	player.teleport(room_pos + Vector3(0.0, 0.12, 1.45), 0.0, -0.06)
	hud.toast("Entered %s - walk to the EXIT door and press E" % str(e.name))


func _try_exit() -> void:
	_cooldown = 0.35
	var local := player.global_position - _room.position
	if Vector2(local.x, local.z).distance_to(DOOR_XZ) > 1.25:
		hud.toast("Walk to the green EXIT door to leave")
		return
	_inside = false
	_current = -1
	player.indoors = false
	_update_probe(true)
	player.teleport(_outside_at, _outside_yaw, -0.05)
	hud.toast("Back on the street")


# --- street entrances -------------------------------------------------------------------------

func _scan() -> void:
	_scanned_at = player.global_position
	_clear_entrances()
	var here := Vector2(player.global_position.x, player.global_position.z)
	# streets_near carries the real carriageway width, pavement width and blocked sides, unlike the
	# simplified streets_around copy that the radar draws.
	var streets: Array = city.streets_near(player.global_position)
	var cands: Array[Dictionary] = []
	for street in streets:
		var pts3: PackedVector3Array = street[1]
		var width: float = float(street[2])
		var walk: float = float(street[5])
		var blocked: int = int(street[6])
		var bridge: bool = bool(street[7])
		if bridge or pts3.size() < 2 or walk < 1.2:
			continue
		var off := width * 0.5 + clampf(walk * 0.55, 1.25, 2.2)
		for i in range(1, pts3.size()):
			var a := Vector2(pts3[i - 1].x, pts3[i - 1].z)
			var b := Vector2(pts3[i].x, pts3[i].z)
			var seg := a.distance_to(b)
			if seg < 26.0:
				continue
			var dir := (b - a) / seg
			var nrm := Vector2(-dir.y, dir.x)
			for side: float in [-1.0, 1.0]:
				if blocked & (2 if side > 0.0 else 1):
					continue
				var t := 16.0
				while t < seg - 12.0:
					var p := a + dir * t + nrm * off * side
					t += 42.0
					var dist := p.distance_to(here)
					if dist < 12.0 or dist > 150.0:
						continue
					var cell := Vector2i(floori(p.x / 22.0), floori(p.y / 22.0))
					if absi(hash(cell + Vector2i(31, 17))) % 100 >= 58:
						continue
					var gy: float = city.ground_height(p.x, p.y)
					if gy < 1.5 or gy > 320.0:
						continue
					var dup := false
					for q in cands:
						var qp: Vector2 = q.pos
						if qp.distance_to(p) < 26.0:
							dup = true
							break
					if dup:
						continue
					cands.append({"pos": p, "gy": gy, "yaw": atan2(-nrm.x * side, -nrm.y * side)})
	for k in MAX_ENTRANCES:
		if cands.is_empty():
			break
		var pick := 0
		var best_d := INF
		for ci in cands.size():
			var cp: Vector2 = cands[ci].pos
			var d := cp.distance_squared_to(here)
			if d < best_d:
				best_d = d
				pick = ci
		var chosen: Dictionary = cands[pick]
		cands.remove_at(pick)
		_place_entrance(k, chosen)


func _clear_entrances() -> void:
	for e in _entrances:
		var node: Node3D = e.node
		if is_instance_valid(node):
			node.queue_free()
	_entrances.clear()
	_sf_lights.clear()
	_sf_low_hide.clear()


func _place_entrance(k: int, c: Dictionary) -> void:
	var p: Vector2 = c.pos
	var gy: float = c.gy
	var yaw: float = c.yaw
	var at := Vector3(p.x, gy + 0.03, p.y)
	var theme := k % THEMES.size()
	var name_: String = NAMES[k % NAMES.size()]
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	node.name = "Shop%d" % k
	add_child(node)
	_build_storefront(node, theme, name_)
	_entrances.append({"node": node, "at": at, "yaw": yaw, "name": name_, "theme": theme, "index": k})
	_update_storefront_lights(true)


# @@STOREFRONT@@

# --- shared material / mesh helpers -----------------------------------------------------------

static func _style(theme: int) -> Dictionary:
	return STYLES[theme % STYLES.size()]


static func _lum(c: Color) -> float:
	return c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722


static func _std(colour: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	return m


func _shader_mat(key: String, path: String) -> ShaderMaterial:
	var found: ShaderMaterial = _mats.get(key)
	if found != null:
		return found
	var m := ShaderMaterial.new()
	m.shader = load(path)
	_mats[key] = m
	return m


func _std_c(key: String, colour: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var found: StandardMaterial3D = _mats.get(key)
	if found != null:
		return found
	found = _std(colour, rough, metal)
	_mats[key] = found
	return found


func _glow_c(key: String, albedo: Color, emission: Color, day_e: float, night_e: float, pulse := 0.0) -> ShaderMaterial:
	var found: ShaderMaterial = _mats.get(key)
	if found != null:
		return found
	found = ShaderMaterial.new()
	found.shader = load("res://shaders/interior_glow.gdshader")
	found.set_shader_parameter("albedo_color", albedo)
	found.set_shader_parameter("emission_color", emission)
	found.set_shader_parameter("day_energy", day_e)
	found.set_shader_parameter("night_energy", night_e)
	found.set_shader_parameter("pulse", pulse)
	_mats[key] = found
	return found


func _glass_shared() -> ShaderMaterial:
	return _shader_mat("glass_shared", "res://shaders/interior_glass.gdshader")


func _leaf_material(kind: int) -> ShaderMaterial:
	if _leaf_mats.is_empty():
		for i in 3:
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/interior_leaf.gdshader")
			m.set_shader_parameter("shape_kind", float(i))
			_leaf_mats.append(m)
	return _leaf_mats[kind % _leaf_mats.size()]


func _sf_ext_mat(theme: int) -> ShaderMaterial:
	var key := "sf_ext_%d" % theme
	var m := _shader_mat(key, "res://shaders/interior_ext.gdshader")
	var st := _style(theme)
	var ext: Array = st.ext
	m.set_shader_parameter("style", int(ext[0]))
	m.set_shader_parameter("color_a", ext[1])
	m.set_shader_parameter("color_b", ext[2])
	m.set_shader_parameter("trim_color", ext[3])
	m.set_shader_parameter("seed", float(theme) * 3.17 + 1.0)
	return m


func _sf_wood_mat(key: String, a: Color, b: Color, paint: float, planks: int, plank_w: float, gloss: float, seed: float, axis := 0.0) -> ShaderMaterial:
	var m := _shader_mat(key, "res://shaders/interior_wood.gdshader")
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("paint", paint)
	m.set_shader_parameter("planks", planks)
	m.set_shader_parameter("plank_w", plank_w)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("grain_axis", axis)
	return m


func _sf_fascia_mat(theme: int) -> ShaderMaterial:
	var pal: Array = THEMES[theme]
	var primary: Color = pal[0]
	var dark := primary.darkened(0.45)
	return _sf_wood_mat("sf_fascia_%d" % theme, primary, dark, 1.0, 2, 0.17, 0.32, float(theme) + 0.7)


func _sf_trim_mat(theme: int) -> ShaderMaterial:
	var pal: Array = THEMES[theme]
	var trim: Color = pal[3]
	var board: Color = pal[1]
	# light timber trim on dark fascias, deep painted trim on pale ones
	var base := trim.lerp(board, 0.72) if _lum(trim) < 0.25 else trim.lerp(Color(0.92, 0.9, 0.84), 0.45)
	return _sf_wood_mat("sf_trim_%d" % theme, base, base.darkened(0.45), 1.0, 0, 0.16, 0.55, float(theme) + 1.9)

func _sf_awning_mat(theme: int, valance: bool, plain: bool) -> ShaderMaterial:
	var key := "sf_awning_%d_%d_%d" % [theme, int(valance), int(plain)]
	if _mats.has(key):
		return _mats[key]
	var pal: Array = THEMES[theme]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/interior_awning.gdshader")
	m.set_shader_parameter("color_a", pal[0])
	m.set_shader_parameter("color_b", pal[1])
	m.set_shader_parameter("stripe_w", 0.21)
	m.set_shader_parameter("plain", 1.0 if plain else 0.0)
	m.set_shader_parameter("valance", 1.0 if valance else 0.0)
	m.set_shader_parameter("seed", float(theme) * 1.7)
	_mats[key] = m
	return m


func _sf_door_mat(theme: int) -> ShaderMaterial:
	var st := _style(theme)
	var d: Array = st.door
	return _sf_wood_mat("sf_door_%d" % theme, d[0], d[1], 1.0, int(d[2]), 0.14, 0.62, float(theme) + 2.6)


func _sf_window_wood(theme: int) -> ShaderMaterial:
	var pal: Array = THEMES[theme]
	var c: Color = pal[3].lerp(pal[1], 0.35)
	return _sf_wood_mat("sf_wwin_%d" % theme, c, c.darkened(0.4), 1.0, 0, 0.14, 0.55, float(theme) + 3.1)


func _sf_stone_mat(theme: int) -> StandardMaterial3D:
	var key := "sf_stone_%d" % theme
	var found: StandardMaterial3D = _mats.get(key)
	if found != null:
		return found
	var pal: Array = THEMES[theme]
	var board: Color = pal[1]
	var base := board.lerp(Color(0.62, 0.6, 0.56), 0.62)
	found = _std(base, 0.82)
	_mats[key] = found
	return found


func _sf_display_mat(theme: int) -> ShaderMaterial:
	var key := "sf_display_%d" % theme
	if _mats.has(key):
		return _mats[key]
	var pal: Array = THEMES[theme]
	var st := _style(theme)
	var board: Color = pal[1]
	var primary: Color = pal[0]
	var trim: Color = pal[3]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/interior_display.gdshader")
	m.set_shader_parameter("mode", int(st.display))
	m.set_shader_parameter("wall_a", board.lerp(Color(1.0, 0.9, 0.72), 0.45))
	m.set_shader_parameter("wall_b", trim.lerp(primary, 0.3).darkened(0.15))
	m.set_shader_parameter("accent", primary)
	m.set_shader_parameter("curtain", board.darkened(0.08))
	m.set_shader_parameter("p1", PRODUCT_COLOURS[(theme * 3) % PRODUCT_COLOURS.size()])
	m.set_shader_parameter("p2", PRODUCT_COLOURS[(theme * 3 + 3) % PRODUCT_COLOURS.size()])
	m.set_shader_parameter("p3", PRODUCT_COLOURS[(theme * 3 + 6) % PRODUCT_COLOURS.size()])
	m.set_shader_parameter("p4", PRODUCT_COLOURS[(theme * 3 + 8) % PRODUCT_COLOURS.size()])
	m.set_shader_parameter("seed", float(theme) * 2.3 + 0.5)
	m.set_shader_parameter("brightness", 1.1)
	_mats[key] = m
	return m


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material, rot := Vector3.ZERO, cast := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, rot := Vector3.ZERO, cast := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, at, mat, rot, cast)


func _cyl(parent: Node3D, radius: float, height: float, at: Vector3, mat: Material, rot := Vector3.ZERO, cast := false, top_radius := -1.0, sides := 16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return _mesh(parent, mesh, at, mat, rot, cast)


func _sphere(parent: Node3D, radius: float, at: Vector3, mat: Material, scale := Vector3.ONE, cast := false, segs := 12) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segs
	mesh.rings = maxi(segs / 2, 4)
	var mi := _mesh(parent, mesh, at, mat, Vector3.ZERO, cast)
	mi.scale = scale
	return mi


## Quad in the XY plane facing +Z, UV 0..1 (top-left at UV.y = 0).
func _quad(parent: Node3D, size: Vector2, at: Vector3, mat: Material, rot := Vector3.ZERO, cast := false) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, at, mat, rot, cast)


func _label(parent: Node3D, text: String, at: Vector3, font_size: int, pixel_size: float, colour: Color, rot := Vector3.ZERO, outline := 0, outline_colour := Color(0, 0, 0, 1)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.position = at
	l.rotation = rot
	l.modulate = colour
	l.outline_size = outline
	l.outline_modulate = outline_colour
	l.shaded = false
	l.double_sided = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.line_spacing = -6.0
	parent.add_child(l)
	return l


## Label pixel size so `text` fits in `max_width` metres at the given font size.
static func _fit_pixel(text: String, font_size: int, max_width: float, cap: float) -> float:
	var longest := 1
	for line in text.split("\n"):
		longest = maxi(longest, line.length())
	return minf(cap, max_width / (float(longest) * float(font_size) * 0.58))


func _collider(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)


func _tri_mesh(a: Vector3, b: Vector3, c: Vector3, na: Vector3) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([a, b, c])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([na, na, na])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Truncated cone with the top at the node origin, UV.y running 0 (top) to 1 (bottom).
func _cone_mesh(top_r: float, bot_r: float, height: float, segs := 18) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var t0 := Vector3(cos(a0) * top_r, 0.0, sin(a0) * top_r)
		var t1 := Vector3(cos(a1) * top_r, 0.0, sin(a1) * top_r)
		var b0 := Vector3(cos(a0) * bot_r, -height, sin(a0) * bot_r)
		var b1 := Vector3(cos(a1) * bot_r, -height, sin(a1) * bot_r)
		var n0 := Vector3(cos(a0), 0.25, sin(a0)).normalized()
		var n1 := Vector3(cos(a1), 0.25, sin(a1)).normalized()
		st.set_normal(n0)
		st.set_uv(Vector2(float(i) / float(segs), 0.0))
		st.add_vertex(t0)
		st.set_normal(n1)
		st.set_uv(Vector2(float(i + 1) / float(segs), 0.0))
		st.add_vertex(t1)
		st.set_normal(n1)
		st.set_uv(Vector2(float(i + 1) / float(segs), 1.0))
		st.add_vertex(b1)
		st.set_normal(n0)
		st.set_uv(Vector2(float(i) / float(segs), 0.0))
		st.add_vertex(t0)
		st.set_normal(n1)
		st.set_uv(Vector2(float(i + 1) / float(segs), 1.0))
		st.add_vertex(b1)
		st.set_normal(n0)
		st.set_uv(Vector2(float(i) / float(segs), 1.0))
		st.add_vertex(b0)
	return st.commit()


## Scalloped awning valance strip: top edge at y = 0, hem hanging down `hem` plus half-round scallops.
func _valance_mesh(width: float, hem: float, scallops: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sw := width / float(scallops)
	var segs := 6
	for s in scallops:
		for j in segs:
			var u0 := float(j) / float(segs)
			var u1 := float(j + 1) / float(segs)
			var x0 := -width * 0.5 + (float(s) + u0) * sw
			var x1 := -width * 0.5 + (float(s) + u1) * sw
			var l0 := (-1.0 + 2.0 * u0)
			var l1 := (-1.0 + 2.0 * u1)
			var y0 := -hem - sw * 0.42 * sqrt(maxf(1.0 - l0 * l0, 0.0))
			var y1 := -hem - sw * 0.42 * sqrt(maxf(1.0 - l1 * l1, 0.0))
			var n := Vector3(0, 0, 1)
			st.set_normal(n)
			st.set_uv(Vector2(x0, 0.0))
			st.add_vertex(Vector3(x0, 0.0, 0.0))
			st.set_normal(n)
			st.set_uv(Vector2(x1, 0.0))
			st.add_vertex(Vector3(x1, 0.0, 0.0))
			st.set_normal(n)
			st.set_uv(Vector2(x1, y1))
			st.add_vertex(Vector3(x1, y1, 0.0))
			st.set_normal(n)
			st.set_uv(Vector2(x0, 0.0))
			st.add_vertex(Vector3(x0, 0.0, 0.0))
			st.set_normal(n)
			st.set_uv(Vector2(x1, y1))
			st.add_vertex(Vector3(x1, y1, 0.0))
			st.set_normal(n)
			st.set_uv(Vector2(x0, y0))
			st.add_vertex(Vector3(x0, y0, 0.0))
	return st.commit()


## MultiMeshInstance of leaf cards fanning out of a point, tinted through instance colours.
func _leaves(parent: Node3D, at: Vector3, count: int, radius: float, card: Vector2, kind: int, seed_f: float, up := 0.75) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = card
	quad.center_offset = Vector3(0.0, card.y * 0.5, 0.0)
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		var h1 := float(hash(Vector3(seed_f * 13.0 + i, 1.7, 4.2)) & 0x3ff) / 1024.0
		var h2 := float(hash(Vector3(seed_f * 7.0 + i, 2.3, 9.1)) & 0x3ff) / 1024.0
		var h3 := float(hash(Vector3(seed_f * 3.0 + i, 5.1, 1.3)) & 0x3ff) / 1024.0
		var ang := h1 * TAU
		var tilt := lerpf(0.25, 1.15, h2) + (1.0 - up) * 0.45
		var dir := Vector3(cos(ang) * sin(tilt), cos(tilt) + 0.15, sin(ang) * sin(tilt)).normalized()
		var pos := Vector3(0.0, h3 * radius * 0.25, 0.0) + Vector3(cos(ang), 0.0, sin(ang)) * radius * 0.12
		var by := dir
		var bx := Vector3(dir.z, 0.0, -dir.x)
		if bx.length_squared() < 0.01:
			bx = Vector3(1, 0, 0)
		bx = bx.normalized()
		var bz := bx.cross(by).normalized()
		# random roll around the growth direction (card's local Y runs along the leaf)
		var roll := (h3 - 0.5) * 1.6
		var basis := Basis(Vector3.UP, roll) * Basis(bx, by, bz)
		mm.set_instance_transform(i, Transform3D(basis, pos))
		var col: Color = LEAF_COLOURS[posmod(hash(Vector3(seed_f + i, 3.3, 7.7)), LEAF_COLOURS.size())]
		col = col.lightened(h2 * 0.18)
		mm.set_instance_color(i, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _leaf_material(kind)
	mmi.position = at
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


## Potted plant: tapered pot + rim + soil + three fanning leaf clusters.
func _make_plant(parent: Node3D, at: Vector3, scale_f: float, seed_f: int, pot_colour: Color, pot_key: String, leaves := 26) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.scale = Vector3.ONE * scale_f
	parent.add_child(root)
	var pot_mat := _std_c("pot_" + pot_key, pot_colour, 0.72)
	var rim_mat := _std_c("rim_" + pot_key, pot_colour.darkened(0.2), 0.6)
	_cyl(root, 0.24, 0.44, Vector3(0.0, 0.22, 0.0), pot_mat, Vector3.ZERO, true, 0.31, 14)
	_cyl(root, 0.335, 0.07, Vector3(0.0, 0.455, 0.0), rim_mat, Vector3.ZERO, false, 0.34, 14)
	_cyl(root, 0.285, 0.02, Vector3(0.0, 0.49, 0.0), _m_soil, Vector3.ZERO, false, 0.285, 14)
	# a couple of woody stems
	var stem_mat := _std_c("plant_stem", Color(0.2, 0.14, 0.08), 0.85)
	for s in 2:
		var ang := float(s) * PI + float(seed_f) * 0.7
		_cyl(root, 0.02, 0.85, Vector3(cos(ang) * 0.06, 0.86, sin(ang) * 0.06), stem_mat, Vector3(sin(ang) * 0.18, 0.0, -cos(ang) * 0.18), false, 0.013, 6)
	var half_leaves := int(ceilf(float(leaves) * 0.5))
	_leaves(root, Vector3(0.0, 0.62, 0.0), half_leaves, 0.62, Vector2(0.34, 0.62), 1, float(seed_f) + 0.3, 0.85)
	_leaves(root, Vector3(0.0, 1.05, 0.0), leaves - half_leaves, 0.66, Vector2(0.3, 0.66), 0, float(seed_f) + 11.0, 0.7)
	return root

# --- storefront on the street -----------------------------------------------------------------

func _build_storefront(root: Node3D, theme: int, name_: String) -> void:
	var st := _style(theme)
	var body := StaticBody3D.new()
	body.name = "Body"
	root.add_child(body)
	_collider(body, Vector3(3.86, 3.1, 1.62), Vector3(0.0, 1.55, -0.72))
	_sf_shell(root, theme)
	_sf_window(root, theme)
	_sf_door(root, theme)
	_sf_sign(root, theme, name_)
	_sf_awning(root, theme)
	_sf_extras(root, theme, st)


func _sf_shell(root: Node3D, theme: int) -> void:
	var ext := _sf_ext_mat(theme)
	var stone := _sf_stone_mat(theme)
	var trim := _sf_trim_mat(theme)
	var winw := _sf_window_wood(theme)
	# the shop box behind the shopfront: side walls, back wall, roof and cornice
	_box(root, Vector3(3.72, 3.12, 0.1), Vector3(0.0, 1.56, -1.45), ext, Vector3.ZERO, true)
	_box(root, Vector3(0.1, 3.12, 1.5), Vector3(-1.86, 1.56, -0.71), ext, Vector3.ZERO, true)
	_box(root, Vector3(0.1, 3.12, 1.5), Vector3(1.86, 1.56, -0.71), ext, Vector3.ZERO, true)
	_box(root, Vector3(3.84, 0.1, 1.66), Vector3(0.0, 3.1, -0.69), trim, Vector3.ZERO, true)
	# pilasters with stone plinths and caps
	for sx: float in [-1.725, 1.725]:
		_box(root, Vector3(0.45, 3.12, 0.2), Vector3(sx, 1.56, 0.06), ext, Vector3.ZERO, true)
		_box(root, Vector3(0.53, 0.46, 0.28), Vector3(sx, 0.23, 0.09), stone)
		_box(root, Vector3(0.51, 0.06, 0.26), Vector3(sx, 0.49, 0.085), stone)
		_box(root, Vector3(0.55, 0.1, 0.3), Vector3(sx, 2.39, 0.1), stone)
		_box(root, Vector3(0.5, 0.06, 0.25), Vector3(sx, 2.2, 0.085), stone)
	# window header band and door header band
	_box(root, Vector3(1.92, 0.24, 0.2), Vector3(-0.54, 2.34, 0.06), ext)
	_box(root, Vector3(1.08, 0.16, 0.18), Vector3(0.96, 2.37, 0.05), ext)


func _sf_window(root: Node3D, theme: int) -> void:
	var winw := _sf_window_wood(theme)
	var riser := _sf_wood_mat("sf_riser_%d" % theme, (THEMES[theme][0] as Color).darkened(0.08), (THEMES[theme][0] as Color).darkened(0.55), 1.0, 1, 0.21, 0.32, float(theme) + 4.2)
	var glass := _glass_shared()
	var display := _sf_display_mat(theme)
	# panelled stall riser under the window
	_box(root, Vector3(1.92, 0.72, 0.14), Vector3(-0.54, 0.36, 0.03), riser)
	_box(root, Vector3(0.66, 0.4, 0.03), Vector3(-0.98, 0.37, 0.105), winw)
	_box(root, Vector3(0.66, 0.4, 0.03), Vector3(-0.6, 0.37, 0.105), winw)
	_box(root, Vector3(0.42, 0.4, 0.03), Vector3(-0.17, 0.37, 0.105), winw)
	# window cavity: lit backdrop diorama, reveal walls
	_quad(root, Vector2(1.78, 1.52), Vector3(-0.61, 1.47, -0.3), display)
	_box(root, Vector3(0.03, 1.54, 0.38), Vector3(-1.495, 1.47, -0.12), winw)
	_box(root, Vector3(0.03, 1.54, 0.38), Vector3(0.275, 1.47, -0.12), winw)
	_box(root, Vector3(1.78, 0.03, 0.38), Vector3(-0.61, 2.21, -0.12), winw)
	_box(root, Vector3(1.78, 0.04, 0.4), Vector3(-0.61, 0.705, -0.11), winw)
	# frame, mullions and projecting sill
	_box(root, Vector3(1.94, 0.07, 0.13), Vector3(-0.61, 2.235, 0.1), winw)
	_box(root, Vector3(2.0, 0.07, 0.26), Vector3(-0.61, 0.69, 0.17), winw)
	_box(root, Vector3(0.07, 1.56, 0.13), Vector3(-1.495, 1.46, 0.1), winw)
	_box(root, Vector3(0.07, 1.56, 0.13), Vector3(0.275, 1.46, 0.1), winw)
	_box(root, Vector3(0.05, 1.5, 0.1), Vector3(-0.61, 1.46, 0.085), winw)
	_box(root, Vector3(1.78, 0.045, 0.1), Vector3(-0.61, 1.86, 0.085), winw)
	_box(root, Vector3(1.77, 1.51, 0.014), Vector3(-0.61, 1.47, 0.045), glass)
	# props standing in the window display (in front of the painted backdrop)
	var props := Node3D.new()
	root.add_child(props)
	var c1: Color = PRODUCT_COLOURS[(theme * 3) % PRODUCT_COLOURS.size()]
	var c2: Color = PRODUCT_COLOURS[(theme * 3 + 3) % PRODUCT_COLOURS.size()]
	var c3: Color = PRODUCT_COLOURS[(theme * 3 + 6) % PRODUCT_COLOURS.size()]
	_box(props, Vector3(0.36, 0.16, 0.18), Vector3(-1.26, 0.81, -0.11), winw)
	_box(props, Vector3(0.11, 0.2, 0.1), Vector3(-1.36, 0.99, -0.11), _std_c("pf_%s" % c1.to_html(), c1, 0.55))
	_box(props, Vector3(0.12, 0.17, 0.1), Vector3(-1.22, 0.975, -0.11), _std_c("pf_%s" % c2.to_html(), c2, 0.55))
	_cyl(props, 0.05, 0.22, Vector3(-1.07, 0.84, -0.11), _std_c("pf_%s" % c3.to_html(), c3, 0.25), Vector3.ZERO, false, 0.035, 10)
	_cyl(props, 0.075, 0.2, Vector3(-0.08, 0.83, -0.1), _std_c("pf_%s" % c2.to_html(), c2, 0.3), Vector3.ZERO, false, 0.07, 12)
	_box(props, Vector3(0.2, 0.13, 0.14), Vector3(0.06, 0.795, -0.1), _std_c("pf_%s" % c1.to_html(), c1, 0.6))
	_cyl(props, 0.06, 0.18, Vector3(0.17, 0.82, -0.11), _std_c("pf_%s" % c3.to_html(), c3, 0.3), Vector3.ZERO, false, 0.05, 10)
	_sf_low_hide.append(props)
	# neon OPEN sign hanging behind the glass
	_box(root, Vector3(0.4, 0.15, 0.02), Vector3(-1.18, 1.99, 0.012), _m_iron)
	_label(root, "OPEN", Vector3(-1.18, 1.99, 0.03), 44, 0.0026, Color(1.7, 0.42, 0.32))


func _sf_door(root: Node3D, theme: int) -> void:
	var winw := _sf_window_wood(theme)
	var door := _sf_door_mat(theme)
	var glass := _glass_shared()
	var display := _sf_display_mat(theme)
	var stone := _sf_stone_mat(theme).duplicate() as StandardMaterial3D
	stone.albedo_color = stone.albedo_color.darkened(0.12)
	# frame
	_box(root, Vector3(0.07, 2.34, 0.18), Vector3(0.455, 1.17, 0.08), winw)
	_box(root, Vector3(0.07, 2.34, 0.18), Vector3(1.465, 1.17, 0.08), winw)
	_box(root, Vector3(1.08, 0.09, 0.18), Vector3(0.96, 2.315, 0.08), winw)
	# leaf
	_box(root, Vector3(0.96, 2.24, 0.055), Vector3(0.96, 1.14, 0.03), door)
	_quad(root, Vector2(0.62, 0.92), Vector3(0.96, 1.62, 0.059), display)
	_box(root, Vector3(0.64, 0.94, 0.012), Vector3(0.96, 1.62, 0.063), glass)
	_box(root, Vector3(0.68, 0.67, 0.024), Vector3(0.96, 0.545, 0.058), winw)
	_box(root, Vector3(0.03, 0.92, 0.028), Vector3(0.96, 1.62, 0.072), winw)
	_box(root, Vector3(0.62, 0.03, 0.028), Vector3(0.96, 1.62, 0.072), winw)
	# kick plate, pull handle with standoffs
	_box(root, Vector3(0.9, 0.15, 0.012), Vector3(0.96, 0.15, 0.062), _m_brass)
	_box(root, Vector3(0.035, 0.52, 0.035), Vector3(0.605, 1.1, 0.108), _m_brass)
	_box(root, Vector3(0.028, 0.028, 0.05), Vector3(0.605, 0.88, 0.082), _m_brass)
	_box(root, Vector3(0.028, 0.028, 0.05), Vector3(0.605, 1.32, 0.082), _m_brass)
	# step and threshold
	_box(root, Vector3(1.24, 0.075, 0.5), Vector3(0.96, 0.037, 0.3), stone)
	_box(root, Vector3(1.3, 0.03, 0.54), Vector3(0.96, 0.086, 0.3), _m_stone_light)
	# welcome mat in front of the door
	_box(root, Vector3(0.95, 0.012, 0.55), Vector3(0.96, 0.012, 0.93), _m_exit_mat)
	_box(root, Vector3(0.78, 0.014, 0.38), Vector3(0.96, 0.013, 0.93), _m_coir)


func _sf_sign(root: Node3D, theme: int, name_: String) -> void:
	var window_wood := _sf_window_wood(theme)
	var stone := _sf_stone_mat(theme)
	var pal: Array = THEMES[theme]
	var primary: Color = pal[0]
	# painted plank fascia with mouldings and brass pinstripes
	_box(root, Vector3(3.98, 0.64, 0.14), Vector3(0.0, 2.76, 0.065), _sf_fascia_mat(theme))
	_box(root, Vector3(4.04, 0.05, 0.22), Vector3(0.0, 3.075, 0.11), window_wood)
	_box(root, Vector3(4.0, 0.045, 0.2), Vector3(0.0, 2.445, 0.1), window_wood)
	for sx: float in [-1.84, 1.84]:
		_box(root, Vector3(0.022, 0.44, 0.022), Vector3(sx, 2.76, 0.14), _m_brass)
	# cornice with dentils
	_box(root, Vector3(4.08, 0.1, 0.44), Vector3(0.0, 3.13, 0.0), stone, Vector3.ZERO, true)
	_box(root, Vector3(4.16, 0.045, 0.52), Vector3(0.0, 3.2, 0.02), stone)
	for i in 9:
		_box(root, Vector3(0.11, 0.07, 0.12), Vector3(-1.76 + float(i) * 0.44, 3.045, 0.2), window_wood)
	# crisp shop name lettering on the fascia
	var ink := Color(1.14, 1.08, 0.94) if _lum(primary) < 0.46 else Color(0.1, 0.08, 0.07)
	var px := _fit_pixel(name_, 64, 3.45, 0.0050)
	_label(root, name_, Vector3(0.0, 2.765, 0.152), 64, px, ink)


func _sf_awning(root: Node3D, theme: int) -> void:
	var mat := _sf_awning_mat(theme, false, false)
	# sloping canopy (attachment at y=2.40, z=0.16; outer edge at y=2.12, z=1.02)
	_box(root, Vector3(1.98, 0.024, 0.904), Vector3(-0.63, 2.26, 0.59), mat, Vector3(0.315, 0.0, 0.0), true)
	_mesh(root, _valance_mesh(1.98, 0.125, 7), Vector3(-0.63, 2.135, 1.035), _sf_awning_mat(theme, true, false))
	var side := _sf_awning_mat(theme, false, true)
	_mesh(root, _tri_mesh(Vector3(-1.62, 2.4, 0.16), Vector3(-1.62, 2.12, 1.02), Vector3(-1.62, 1.94, 1.02), Vector3(-1, 0, 0)), Vector3.ZERO, side)
	_mesh(root, _tri_mesh(Vector3(0.36, 2.4, 0.16), Vector3(0.36, 2.12, 1.02), Vector3(0.36, 1.94, 1.02), Vector3(1, 0, 0)), Vector3.ZERO, side)
	# iron support poles with base plates
	for sx: float in [-1.58, 0.32]:
		_cyl(root, 0.024, 2.12, Vector3(sx, 1.06, 0.985), _m_iron, Vector3.ZERO, false, 0.024, 10)
		_cyl(root, 0.07, 0.03, Vector3(sx, 0.015, 0.985), _m_iron, Vector3.ZERO, false, 0.07, 12)
		_sphere(root, 0.04, Vector3(sx, 2.14, 0.985), _m_brass, Vector3.ONE, false, 10)
	# warm bulb string along the valance
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bulb := SphereMesh.new()
	bulb.radius = 0.032
	bulb.height = 0.064
	bulb.radial_segments = 8
	bulb.rings = 4
	mm.mesh = bulb
	mm.instance_count = 7
	for i in 7:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-1.62 + (float(i) + 0.5) * 0.2829, 2.14, 1.06)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _glow_c("sf_bulbs", Color(0.45, 0.36, 0.22), Color(1.0, 0.82, 0.52), 1.3, 3.2)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	_sf_low_hide.append(mmi)


func _sf_extras(root: Node3D, theme: int, st: Dictionary) -> void:
	var pal: Array = THEMES[theme]
	# wall lantern on the left pilaster + its low-energy warm light
	_box(root, Vector3(0.045, 0.045, 0.28), Vector3(-1.725, 2.13, 0.25), _m_iron)
	_box(root, Vector3(0.19, 0.035, 0.19), Vector3(-1.725, 2.085, 0.37), _m_iron)
	_box(root, Vector3(0.13, 0.22, 0.13), Vector3(-1.725, 1.955, 0.37), _glow_c("sf_lantern", Color(0.42, 0.32, 0.2), Color(1.0, 0.78, 0.48), 1.7, 3.4))
	_box(root, Vector3(0.16, 0.03, 0.16), Vector3(-1.725, 1.835, 0.37), _m_iron)
	for dz: float in [-0.068, 0.068]:
		for dx: float in [-0.068, 0.068]:
			_box(root, Vector3(0.016, 0.23, 0.016), Vector3(-1.725 + dx, 1.955, 0.37 + dz), _m_iron)
	var light := OmniLight3D.new()
	light.position = Vector3(-1.725, 1.95, 0.56)
	light.omni_range = 4.4
	light.omni_attenuation = 1.3
	light.light_color = Color(1.0, 0.76, 0.46)
	light.light_energy = 0.5
	light.shadow_enabled = false
	light.light_specular = 0.6
	root.add_child(light)
	_sf_lights.append(light)
	# planter box in front of the right pilaster with leafy greens and a few blooms
	_box(root, Vector3(0.46, 0.26, 0.26), Vector3(1.725, 0.16, 0.36), _sf_wood_mat("sf_planter_%d" % theme, (pal[3] as Color).lerp(Color(0.45, 0.3, 0.2), 0.4), Color(0.16, 0.1, 0.06), 0.2, 2, 0.1, 0.35, float(theme) + 6.0))
	_box(root, Vector3(0.4, 0.03, 0.2), Vector3(1.725, 0.3, 0.36), _m_soil)
	var leaves := _leaves(root, Vector3(1.725, 0.3, 0.36), 16, 0.3, Vector2(0.16, 0.3), 0, float(theme) * 4.0 + 2.0, 0.8)
	_sf_low_hide.append(leaves)
	var bloom := _glow_c("sf_blooms", Color(0.8, 0.3, 0.4), (pal[0] as Color).lightened(0.35), 0.25, 0.3)
	for i in 4:
		var bx := 1.6 + float(i % 2) * 0.22 + float(i) * 0.015
		_sphere(root, 0.032, Vector3(bx, 0.5 + float(i) * 0.025, 0.36 + (0.04 if i % 2 == 0 else -0.03)), bloom, Vector3.ONE, false, 8)
	# A-board menu stand on the pavement, out of the doorway path
	var menu := Node3D.new()
	menu.position = Vector3(-1.28, 0.0, 0.76)
	menu.rotation.y = 0.26
	root.add_child(menu)
	var board_mat := _std_c("menu_board", Color(0.1, 0.13, 0.11), 0.85)
	var frame_mat := _sf_trim_mat(theme)
	for s: float in [-1.0, 1.0]:
		var ang := -0.21 * s
		_box(menu, Vector3(0.54, 0.76, 0.022), Vector3(0.0, 0.37, 0.075 * s), frame_mat, Vector3(ang, 0.0, 0.0))
		_box(menu, Vector3(0.45, 0.6, 0.012), Vector3(0.0, 0.385, 0.075 * s + 0.016 * s), board_mat, Vector3(ang, 0.0, 0.0))
	var tag: String = st.tagline
	var tag_px := _fit_pixel(tag, 40, 0.4, 0.0021)
	_label(menu, tag, Vector3(0.0, 0.4, 0.115), 40, tag_px, Color(0.94, 0.92, 0.84), Vector3(-0.21, 0.0, 0.0))
	# small capstone box linking the two panels
	_box(menu, Vector3(0.56, 0.045, 0.09), Vector3(0.0, 0.775, 0.0), frame_mat)

# --- the room under the map -------------------------------------------------------------------

func _group(parent: Node3D, gname: String) -> Node3D:
	var g := Node3D.new()
	g.name = gname
	parent.add_child(g)
	return g


func _init_room_mats() -> void:
	_m_brass = _std_c("brass", Color(0.8, 0.64, 0.32), 0.28, 0.92)
	_m_iron = _std_c("iron", Color(0.09, 0.09, 0.1), 0.5, 0.75)
	_m_dark = _std_c("dark", Color(0.07, 0.07, 0.08), 0.45, 0.35)
	_m_white = _std_c("white", Color(0.85, 0.84, 0.8), 0.55)
	_m_stone_light = _std_c("stone_light", Color(0.72, 0.7, 0.66), 0.85)
	_m_mat = _std_c("mat_coir", Color(0.4, 0.28, 0.16), 0.96)
	_m_coir = _std_c("mat_sisal", Color(0.62, 0.5, 0.32), 0.95)
	_m_exit_mat = _std_c("mat_rubber", Color(0.1, 0.24, 0.15), 0.94)
	_m_stone_light = _std_c("stone_light", Color(0.72, 0.7, 0.66), 0.85)
	_m_soil = _std_c("soil", Color(0.16, 0.11, 0.08), 0.95)
	_m_labelstrip = _std_c("labelstrip", Color(0.86, 0.82, 0.72), 0.62)
	_m_clock_face = _std_c("clock_face", Color(0.93, 0.9, 0.84), 0.45)
	_m_cooler = _std_c("cooler_body", Color(0.1, 0.11, 0.13), 0.42, 0.55)
	_m_shade = _std_c("pendant_shade", Color(0.16, 0.14, 0.13), 0.35, 0.7)
	_m_shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m_shade.emission_enabled = true
	_m_shade.emission = Color(1.0, 0.72, 0.42)
	_m_shade.emission_energy_multiplier = 0.08
	_m_goods_matte = _std_c("goods_matte", Color.WHITE, 0.62)
	_m_goods_matte.vertex_color_use_as_albedo = true
	_m_goods_gloss = _std_c("goods_gloss", Color.WHITE, 0.22, 0.3)
	_m_goods_gloss.vertex_color_use_as_albedo = true
	_m_case_glass = _glass_shared()
	_m_cooler_glass = _glass_shared()
	_m_wall = _shader_mat("room_wall", "res://shaders/interior_wall.gdshader")
	_m_floor = _shader_mat("room_floor", "res://shaders/interior_floor.gdshader")
	_m_ceiling = _shader_mat("room_ceiling", "res://shaders/interior_ceiling.gdshader")
	_m_trim = _shader_mat("room_trim", "res://shaders/interior_wood.gdshader")
	_m_counter = _shader_mat("room_counter", "res://shaders/interior_wood.gdshader")
	_m_top = _shader_mat("room_top", "res://shaders/interior_wood.gdshader")
	_m_shelf = _shader_mat("room_shelf", "res://shaders/interior_wood.gdshader")
	_m_board = _shader_mat("room_board", "res://shaders/interior_wood.gdshader")
	_m_door = _shader_mat("room_door", "res://shaders/interior_wood.gdshader")
	_m_door_panel = _shader_mat("room_door_panel", "res://shaders/interior_wood.gdshader")
	_m_sign_glow = _glow_c("room_sign_glow", Color(0.4, 0.3, 0.2), Color(1.0, 0.75, 0.45), 2.0, 2.8)
	_m_lightdiff = _glow_c("room_lightdiff", Color(0.92, 0.9, 0.84), Color(1.0, 0.92, 0.78), 1.55, 1.75)
	_m_bulb = _glow_c("room_bulb", Color(0.9, 0.75, 0.5), Color(1.0, 0.8, 0.5), 2.4, 3.2)
	_m_cooler_glow = _glow_c("room_cooler_glow", Color(0.5, 0.65, 0.78), Color(0.72, 0.88, 1.0), 1.45, 1.7)
	_m_screen = _glow_c("room_screen", Color(0.05, 0.1, 0.14), Color(0.35, 0.8, 1.0), 1.8, 2.1, 0.2)
	_m_exit_glow = _glow_c("room_exit_glow", Color(0.1, 0.5, 0.25), Color(0.3, 1.0, 0.5), 1.9, 2.3)
	_m_shaft = _shader_mat("room_shaft", "res://shaders/interior_lightshaft.gdshader")


func _build_room() -> void:
	_room = Node3D.new()
	_room.name = "ShopRoom"
	_room.position = Vector3(0.0, ROOM_DEPTH, 0.0)
	add_child(_room)
	_init_room_mats()
	var shell := _group(_room, "Shell")
	var trim := _group(_room, "Trim")
	var shelves := _group(_room, "Shelves")
	var counter := _group(_room, "Counter")
	var cooler := _group(_room, "Cooler")
	var decor := _group(_room, "Decor")
	var fx := _group(_room, "FX")
	_room_shell(shell)
	_room_trim(trim)
	_room_shelves(shelves)
	_room_counter(counter)
	_room_cooler(cooler)
	_room_decor(decor)
	_room_lights(fx)


func _room_shell(shell: Node3D) -> void:
	# shell: floor, ceiling and four walls (visuals) + one static body with the six collision boxes.
	# The shell casts shadows so sun and sky outside cannot shine through the ceiling into the room.
	# Wall visuals sit ~6.5 cm BEHIND the collision planes (inner faces at +-4.565 / +-3.565).
	# The spring-arm camera stops about 1 cm off colliders, so it can never cross the wallpaper
	# plane or clip through it; the floor and ceiling slabs extend under the walls to hide seams.
	const WALL_OUT := 0.135
	const WALL_H := 3.3
	_box(shell, Vector3(ROOM_HX * 2.0 + 0.62, 0.12, ROOM_HZ * 2.0 + 0.62), Vector3(0.0, -0.06, 0.0), _m_floor, Vector3.ZERO, true)
	_box(shell, Vector3(ROOM_HX * 2.0 + 0.62, 0.14, ROOM_HZ * 2.0 + 0.62), Vector3(0.0, 3.17, 0.0), _m_ceiling, Vector3.ZERO, true)
	_box(shell, Vector3(0.14, WALL_H, ROOM_HZ * 2.0 + 0.5), Vector3(-ROOM_HX - WALL_OUT, 1.55, 0.0), _m_wall, Vector3.ZERO, true)
	_box(shell, Vector3(0.14, WALL_H, ROOM_HZ * 2.0 + 0.5), Vector3(ROOM_HX + WALL_OUT, 1.55, 0.0), _m_wall, Vector3.ZERO, true)
	_box(shell, Vector3(ROOM_HX * 2.0 + 0.5, WALL_H, 0.14), Vector3(0.0, 1.55, -ROOM_HZ - WALL_OUT), _m_wall, Vector3.ZERO, true)
	_box(shell, Vector3(ROOM_HX * 2.0 + 0.5, WALL_H, 0.14), Vector3(0.0, 1.55, ROOM_HZ + WALL_OUT), _m_wall, Vector3.ZERO, true)
	var body := StaticBody3D.new()
	_room.add_child(body)
	_collider(body, Vector3(ROOM_HX * 2.0 + 0.8, 0.5, ROOM_HZ * 2.0 + 0.8), Vector3(0.0, -0.25, 0.0))
	_collider(body, Vector3(ROOM_HX * 2.0 + 0.8, 0.5, ROOM_HZ * 2.0 + 0.8), Vector3(0.0, 3.35, 0.0))
	_collider(body, Vector3(0.4, 3.6, ROOM_HZ * 2.0 + 0.8), Vector3(-ROOM_HX - 0.2, 1.6, 0.0))
	_collider(body, Vector3(0.4, 3.6, ROOM_HZ * 2.0 + 0.8), Vector3(ROOM_HX + 0.2, 1.6, 0.0))
	_collider(body, Vector3(ROOM_HX * 2.0 + 0.8, 3.6, 0.4), Vector3(0.0, 1.6, -ROOM_HZ - 0.2))
	_collider(body, Vector3(ROOM_HX * 2.0 + 0.8, 3.6, 0.4), Vector3(0.0, 1.6, ROOM_HZ + 0.2))


func _room_trim(trim: Node3D) -> void:
	# Wallpaper planes: x = +-4.565, z = +-3.565. Everything below hugs those planes and
	# protrudes slightly into the room (never buried inside the wall, never floating).
	# baseboards (split around the EXIT door on the front wall)
	_box(trim, Vector3(8.94, 0.16, 0.05), Vector3(0.0, 0.08, -3.54), _m_trim)
	_box(trim, Vector3(0.05, 0.16, 6.94), Vector3(-4.54, 0.08, 0.0), _m_trim)
	_box(trim, Vector3(0.05, 0.16, 6.94), Vector3(4.54, 0.08, 0.0), _m_trim)
	for sx: float in [-2.58, 2.58]:
		_box(trim, Vector3(3.88, 0.16, 0.05), Vector3(sx, 0.08, 3.54), _m_trim)
	# chair rail
	_box(trim, Vector3(8.94, 0.075, 0.055), Vector3(0.0, 0.98, -3.5375), _m_trim)
	_box(trim, Vector3(0.055, 0.075, 6.94), Vector3(-4.5375, 0.98, 0.0), _m_trim)
	_box(trim, Vector3(0.055, 0.075, 6.94), Vector3(4.5375, 0.98, 0.0), _m_trim)
	for sx: float in [-2.58, 2.58]:
		_box(trim, Vector3(3.88, 0.075, 0.055), Vector3(sx, 0.98, 3.5375), _m_trim)
	# raised wainscot stiles on the side walls and the front wall
	for sz: float in [-2.88, -1.73, -0.58, 0.57, 1.72, 2.87]:
		for sx: float in [-4.5475, 4.5475]:
			_box(trim, Vector3(0.035, 0.79, 0.055), Vector3(sx, 0.535, sz), _m_trim)
	for sx: float in [-4.32, -3.22, -2.12, -1.02, 1.02, 2.12, 3.22, 4.32]:
		_box(trim, Vector3(0.07, 0.79, 0.035), Vector3(sx, 0.535, 3.5475), _m_trim)
	# stepped crown moulding
	for sz: float in [-3.495, 3.495]:
		_box(trim, Vector3(8.94, 0.065, 0.14), Vector3(0.0, 3.0675, sz), _m_trim)
		_box(trim, Vector3(8.88, 0.075, 0.085), Vector3(0.0, 2.9975, signf(sz) * 3.5225), _m_trim)
	for sx: float in [-4.495, 4.495]:
		_box(trim, Vector3(0.14, 0.065, 6.94), Vector3(sx, 3.0675, 0.0), _m_trim)
		_box(trim, Vector3(0.085, 0.075, 6.88), Vector3(signf(sx) * 4.5225, 2.9975, 0.0), _m_trim)
	# panel caps directly under the chair rail on the side walls
	for sz: float in [-2.3, -1.15, 0.0, 1.15, 2.3]:
		for sx: float in [-4.555, 4.555]:
			_box(trim, Vector3(0.02, 0.03, 0.9), Vector3(sx, 0.9, sz), _m_trim)

# --- shelving and goods ----------------------------------------------------------------------

const SHELF_X: Array[float] = [-3.05, -0.35, 2.35]
const SHELF_Y: Array[float] = [0.18, 0.68, 1.18, 1.68]

func _room_shelves(grp: Node3D) -> void:
	# accumulate goods per kind: [Transform3D, Color]
	var goods: Array = [[], [], [], [], []]
	for si in SHELF_X.size():
		var cx := SHELF_X[si]
		_shelf_unit(grp, cx, si, goods)
	_build_goods(grp, goods)
	# price/name strip along the very top of each unit and a backlit shop-name board
	_box(grp, Vector3(5.9, 0.72, 0.1), Vector3(-0.35, 2.64, -3.5), _m_board)
	_box(grp, Vector3(6.0, 0.06, 0.16), Vector3(-0.35, 3.03, -3.49), _m_trim)
	_box(grp, Vector3(6.0, 0.06, 0.16), Vector3(-0.35, 2.25, -3.49), _m_trim)
	_box(grp, Vector3(5.7, 0.56, 0.02), Vector3(-0.35, 2.64, -3.44), _m_sign_glow)
	_shop_label = _label(grp, NAMES[0], Vector3(-0.35, 2.64, -3.42), 96, 0.0042, Color(0.16, 0.08, 0.04))
	_shop_label.outline_size = 0
	# brass sconces either end of the board
	for sx: float in [-3.35, 2.65]:
		_cyl(grp, 0.05, 0.08, Vector3(sx, 2.64, -3.43), _m_brass, Vector3(PI * 0.5, 0.0, 0.0), false, 0.035, 10)
		_sphere(grp, 0.085, Vector3(sx, 2.64, -3.36), _m_bulb, Vector3(1.0, 1.0, 0.7), false, 12)


func _shelf_unit(grp: Node3D, cx: float, unit_idx: int, goods: Array) -> void:
	var st := _style(_theme_now)
	var mixv: Array = st.mix
	var width := 2.42
	var depth := 0.44
	var zc := -3.31
	# uprights and back panel
	for ux: float in [-1.19, 0.0, 1.19]:
		_box(grp, Vector3(0.055, 2.28, depth), Vector3(cx + ux, 1.14, zc), _m_shelf)
	_box(grp, Vector3(width - 0.06, 2.2, 0.028), Vector3(cx, 1.14, -3.515), _m_shelf)
	# back panel gets a painted inset stripe so it reads as slatted timber
	for i in 6:
		_box(grp, Vector3(width - 0.14, 0.03, 0.012), Vector3(cx, 0.28 + float(i) * 0.38, -3.496), _m_trim)
	# top cap
	_box(grp, Vector3(width + 0.06, 0.07, depth + 0.05), Vector3(cx, 2.28, zc + 0.01), _m_trim)
	_box(grp, Vector3(width + 0.1, 0.035, depth + 0.1), Vector3(cx, 2.325, zc + 0.01), _m_board)
	# shelf boards with price strips and a front lip
	for li in SHELF_Y.size():
		var y: float = SHELF_Y[li]
		_box(grp, Vector3(width - 0.1, 0.05, depth - 0.02), Vector3(cx, y, zc), _m_shelf, Vector3.ZERO, true)
		_box(grp, Vector3(width - 0.1, 0.05, 0.018), Vector3(cx, y - 0.005, zc + depth * 0.5 - 0.005), _m_trim)
		_box(grp, Vector3(width - 0.14, 0.042, 0.012), Vector3(cx, y - 0.008, zc + depth * 0.5 + 0.008), _m_labelstrip)
		# coloured price tags every so often along the strip
		for t in 5:
			var ti := si_hash(unit_idx, li, t, 3) % 6
			var tag_c: Color = PRODUCT_COLOURS[ti]
			_box(grp, Vector3(0.1, 0.03, 0.006), Vector3(cx - 0.9 + float(t) * 0.45, y - 0.008, zc + depth * 0.5 + 0.016), _std_c("tag_%d" % ti, tag_c, 0.7))
		# fill the board with goods of this row's kind
		var kind: int = int(mixv[(unit_idx + li) % mixv.size()])
		_fill_row(goods, kind, cx, y + 0.025, zc, width - 0.16, unit_idx, li)
	# kick plate at the bottom
	_box(grp, Vector3(width - 0.04, 0.11, 0.02), Vector3(cx, 0.07, zc + depth * 0.5 - 0.01), _m_trim)


static func si_hash(a: int, b: int, c: int, d: int) -> int:
	return hash(Vector4i(a, b, c, d)) & 0x7fffffff


func _fill_row(goods: Array, kind: int, cx: float, y: float, zc: float, span: float, unit_idx: int, row: int) -> void:
	var step := 0.16
	var h := 0.24
	if kind == 1:
		step = 0.14
		h = 0.32
	elif kind == 2:
		step = 0.13
		h = 0.19
	elif kind == 3:
		step = 0.165
		h = 0.2
	elif kind == 4:
		# wrapped loaves / pouches lying on their side
		step = 0.15
		h = 0.115
	var n := int(span / step)
	var x0 := cx - float(n - 1) * step * 0.5
	for i in n:
		var hsh := si_hash(unit_idx * 31 + i, row, kind, 17)
		if hsh % 23 == 0:
			continue
		var x := x0 + float(i) * step + float(hsh % 7 - 3) * 0.004
		var rows := 1 if kind == 1 else 2
		for r in rows:
			var z := zc + 0.115 - float(r) * 0.115 + float((hsh >> 3) % 5 - 2) * 0.004
			if r == 1 and (hsh % 5 != 0):
				continue
			var scale_y := 1.0 + float((hsh >> 6) % 5) * 0.03
			var col: Color = PRODUCT_COLOURS[(hsh >> 2) % PRODUCT_COLOURS.size()]
			col = col.lightened(float(hsh % 9) * 0.02).darkened(float((hsh >> 5) % 5) * 0.025)
			var basis := Basis.IDENTITY
			var yaw := float((hsh >> 8) % 9 - 4) * 0.06
			if kind == 4:
				basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, yaw)
				scale_y = 1.0 + float((hsh >> 6) % 5) * 0.03
			elif kind == 2 or kind == 3 or kind == 0:
				basis = Basis(Vector3.UP, yaw)
			var sc := Vector3(1.0, scale_y, 1.0)
			var ty := y + h * scale_y * 0.5
			var tr := Transform3D(basis.scaled(sc), Vector3(x, ty, z))
			goods[kind].append([tr, col, hsh])


func _build_goods(grp: Node3D, goods: Array) -> void:
	# kind 0: cereal / tea boxes, 1: bottles, 2: tins, 3: jars
	var meshes: Array[Mesh] = []
	var b0 := BoxMesh.new()
	b0.size = Vector3(0.115, 0.24, 0.085)
	meshes.append(b0)
	var bottle := CylinderMesh.new()
	bottle.bottom_radius = 0.046
	bottle.top_radius = 0.02
	bottle.height = 0.32
	bottle.radial_segments = 10
	bottle.rings = 1
	meshes.append(bottle)
	var can := CylinderMesh.new()
	can.top_radius = 0.047
	can.bottom_radius = 0.047
	can.height = 0.19
	can.radial_segments = 12
	can.rings = 1
	meshes.append(can)
	var jar := CylinderMesh.new()
	jar.top_radius = 0.058
	jar.bottom_radius = 0.06
	jar.height = 0.2
	jar.radial_segments = 12
	jar.rings = 1
	meshes.append(jar)
	var loaf := CapsuleMesh.new()
	loaf.radius = 0.056
	loaf.height = 0.21
	loaf.radial_segments = 10
	loaf.rings = 4
	meshes.append(loaf)
	var lids := CylinderMesh.new()
	lids.top_radius = 0.045
	lids.bottom_radius = 0.045
	lids.height = 0.028
	lids.radial_segments = 10
	lids.rings = 1
	var lid_xf: Array = []
	var lid_col: Array[Color] = []
	for k in 5:
		var arr: Array = goods[k]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[k]
		mm.instance_count = arr.size()
		for i in arr.size():
			var item: Array = arr[i]
			var tr: Transform3D = item[0]
			var col: Color = item[1]
			mm.set_instance_transform(i, tr)
			mm.set_instance_color(i, col)
			if k == 1 or k == 3:
				var hsh: int = item[2]
				var top_y := tr.origin.y + (0.16 if k == 1 else 0.1) + 0.014
				lid_xf.append(Transform3D(Basis.IDENTITY, Vector3(tr.origin.x, top_y, tr.origin.z)))
				lid_col.append(col.darkened(0.45) if k == 1 else (col.lightened(0.5) if hsh % 2 == 0 else Color(0.42, 0.28, 0.14)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var mat: StandardMaterial3D = _m_goods_gloss if (k == 1 or k == 3 or k == 4) else _m_goods_matte
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(mmi)
	if not lid_xf.is_empty():
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.use_colors = true
		mm2.mesh = lids
		mm2.instance_count = lid_xf.size()
		for i in lid_xf.size():
			mm2.set_instance_transform(i, lid_xf[i])
			mm2.set_instance_color(i, lid_col[i])
		var mmi2 := MultiMeshInstance3D.new()
		mmi2.multimesh = mm2
		mmi2.material_override = _m_goods_gloss
		mmi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(mmi2)

# --- shop counter, till and glass display case -------------------------------------------------

func _room_counter(grp: Node3D) -> void:
	# footprint x -4.05..-1.25, z -1.35..-0.55, worktop y = 1.0
	var cx := -2.65
	var cz := -0.95
	_box(grp, Vector3(2.72, 0.12, 0.70), Vector3(cx, 0.06, cz), _m_dark)
	_box(grp, Vector3(2.74, 0.84, 0.74), Vector3(cx, 0.54, cz), _m_counter, Vector3.ZERO, true)
	# frame-and-panel front: stiles, rails and raised field panels
	for sx: float in [-1.36, -0.46, 0.46, 1.36]:
		_box(grp, Vector3(0.09, 0.86, 0.035), Vector3(cx + sx, 0.54, cz + 0.365), _m_counter)
	for py: float in [0.15, 0.93]:
		_box(grp, Vector3(2.74, 0.085, 0.035), Vector3(cx, py, cz + 0.365), _m_counter)
	for px: float in [-0.91, 0.0, 0.91]:
		_box(grp, Vector3(0.72, 0.58, 0.022), Vector3(cx + px, 0.54, cz + 0.372), _m_counter)
		_box(grp, Vector3(0.6, 0.46, 0.022), Vector3(cx + px, 0.54, cz + 0.381), _m_trim)
		_box(grp, Vector3(0.5, 0.36, 0.018), Vector3(cx + px, 0.54, cz + 0.389), _m_counter)
	# end panels
	for sx: float in [-1.40, 1.40]:
		_box(grp, Vector3(0.035, 0.84, 0.68), Vector3(cx + sx, 0.54, cz), _m_counter)
		_box(grp, Vector3(0.02, 0.48, 0.44), Vector3(cx + sx + signf(sx) * 0.022, 0.54, cz), _m_trim)
	# worktop with a moulded front edge and brass kick rail
	_box(grp, Vector3(2.88, 0.065, 0.88), Vector3(cx, 0.975, cz + 0.02), _m_top, Vector3.ZERO, true)
	_box(grp, Vector3(2.9, 0.03, 0.035), Vector3(cx, 0.975, cz + 0.47), _m_trim)
	_cyl(grp, 0.022, 2.64, Vector3(cx, 0.17, cz + 0.48), _m_brass, Vector3(0.0, 0.0, PI * 0.5), false, 0.022, 10)
	for bx: float in [-1.2, 0.0, 1.2]:
		_cyl(grp, 0.014, 0.09, Vector3(cx + bx, 0.17, cz + 0.43), _m_brass, Vector3(PI * 0.5, 0.0, 0.0), false, 0.014, 8)
	# till / register
	var reg_grp := Node3D.new()
	reg_grp.name = "Till"
	reg_grp.position = Vector3(cx - 0.62, 1.007, cz - 0.1)
	grp.add_child(reg_grp)
	_box(reg_grp, Vector3(0.44, 0.09, 0.4), Vector3(0.0, 0.045, 0.0), _m_dark, Vector3.ZERO, true)
	_box(reg_grp, Vector3(0.4, 0.05, 0.34), Vector3(0.0, 0.11, 0.03), _m_iron)
	_box(reg_grp, Vector3(0.2, 0.012, 0.05), Vector3(0.0, 0.14, 0.14), _m_dark)
	# tilted operator screen with keys
	_box(reg_grp, Vector3(0.38, 0.28, 0.035), Vector3(0.0, 0.28, -0.09), _m_dark, Vector3(-0.32, 0.0, 0.0), true)
	_quad(reg_grp, Vector2(0.32, 0.21), Vector3(0.0, 0.285, -0.066), _m_screen, Vector3(-0.32, 0.0, 0.0))
	_box(reg_grp, Vector3(0.06, 0.18, 0.05), Vector3(0.0, 0.15, -0.12), _m_dark)
	# angled keypad in front of the screen
	_box(reg_grp, Vector3(0.32, 0.025, 0.13), Vector3(0.0, 0.115, 0.19), _m_iron, Vector3(0.22, 0.0, 0.0))
	for r in 3:
		for c in 5:
			var kc := Color(0.82, 0.8, 0.74) if (r != 1 or c != 2) else Color(0.75, 0.22, 0.16)
			_box(reg_grp, Vector3(0.04, 0.012, 0.03), Vector3(-0.11 + float(c) * 0.055, 0.127 + float(r) * 0.006, 0.165 + float(r) * 0.029), _std_c("key_%s" % kc.to_html(), kc, 0.55))
	# customer-facing display on a stalk
	_box(reg_grp, Vector3(0.045, 0.26, 0.045), Vector3(-0.08, 0.24, 0.16), _m_dark, Vector3.ZERO, true)
	_box(reg_grp, Vector3(0.26, 0.17, 0.03), Vector3(-0.08, 0.4, 0.16), _m_dark, Vector3(0.0, 0.0, 0.0), true)
	# rotate the customer display so it faces the customer (+Z) tilted slightly upward
	_quad(reg_grp, Vector2(0.22, 0.13), Vector3(-0.08, 0.4, 0.177), _m_screen, Vector3(0.14, 0.0, 0.0))
	# card reader and receipt roll
	_box(reg_grp, Vector3(0.1, 0.03, 0.16), Vector3(0.33, 0.035, 0.08), _m_dark, Vector3(0.0, 0.3, 0.0))
	_box(reg_grp, Vector3(0.075, 0.008, 0.05), Vector3(0.335, 0.054, 0.07), _m_screen, Vector3(0.0, 0.3, 0.0))
	# receipt roll, pen pot and service bell along the counter
	_cyl(grp, 0.045, 0.1, Vector3(cx - 0.15, 1.057, cz + 0.02), _m_white, Vector3(0.0, 0.0, PI * 0.5), false, 0.045, 14)
	_cyl(grp, 0.045, 0.012, Vector3(cx - 0.15, 1.057, cz + 0.072), _m_labelstrip, Vector3(0.0, 0.0, PI * 0.5), false, 0.045, 14)
	_cyl(grp, 0.05, 0.11, Vector3(cx + 0.42, 1.062, cz + 0.1), _m_brass, Vector3.ZERO, false, 0.06, 14)
	for pi in 3:
		var pc: Color = PRODUCT_COLOURS[(pi * 3 + 1) % PRODUCT_COLOURS.size()]
		_cyl(grp, 0.007, 0.2, Vector3(cx + 0.4 + float(pi) * 0.018, 1.15, cz + 0.09 + float(pi % 2) * 0.02), _std_c("pen_%d" % pi, pc, 0.4), Vector3(0.15 * float(pi - 1), 0.0, 0.12 * float(pi - 1)), false, 0.007, 6)
	_cyl(grp, 0.055, 0.025, Vector3(cx + 0.12, 1.02, cz + 0.26), _m_brass, Vector3.ZERO, false, 0.045, 14)
	_sphere(grp, 0.055, Vector3(cx + 0.12, 1.045, cz + 0.26), _m_brass, Vector3(1.0, 0.72, 1.0), false, 14)
	_cyl(grp, 0.01, 0.05, Vector3(cx + 0.12, 1.085, cz + 0.26), _m_brass, Vector3.ZERO, false, 0.014, 8)
	# charity / tip jar
	_cyl(grp, 0.06, 0.15, Vector3(cx - 0.42, 1.083, cz + 0.27), _m_case_glass, Vector3.ZERO, false, 0.06, 14)
	_cyl(grp, 0.045, 0.06, Vector3(cx - 0.42, 1.04, cz + 0.27), _m_brass, Vector3.ZERO, false, 0.05, 12)
	_room_display_case(grp, cx + 0.72, 1.007, cz + 0.02)


func _room_display_case(grp: Node3D, x: float, y: float, z: float) -> void:
	var case := Node3D.new()
	case.name = "DisplayCase"
	case.position = Vector3(x, y, z)
	grp.add_child(case)
	# wooden plinth and tray
	_box(case, Vector3(0.94, 0.07, 0.52), Vector3(0.0, 0.035, 0.0), _m_counter, Vector3.ZERO, true)
	_box(case, Vector3(0.88, 0.02, 0.46), Vector3(0.0, 0.08, 0.0), _m_trim)
	# brass corner posts and top frame + glass panes
	var gw := 0.86
	var gd := 0.44
	var gh := 0.4
	var gy := 0.09 + gh * 0.5
	for sx: float in [-gw * 0.5, gw * 0.5]:
		for sz: float in [-gd * 0.5, gd * 0.5]:
			_cyl(case, 0.014, gh + 0.02, Vector3(sx, gy, sz), _m_brass, Vector3.ZERO, false, 0.014, 8)
	_quad(case, Vector2(gw, gh), Vector3(0.0, gy, gd * 0.5), _m_case_glass)
	_quad(case, Vector2(gw, gh), Vector3(0.0, gy, -gd * 0.5), _m_case_glass, Vector3(0.0, PI, 0.0))
	_quad(case, Vector2(gd, gh), Vector3(gw * 0.5, gy, 0.0), _m_case_glass, Vector3(0.0, PI * 0.5, 0.0))
	_quad(case, Vector2(gd, gh), Vector3(-gw * 0.5, gy, 0.0), _m_case_glass, Vector3(0.0, -PI * 0.5, 0.0))
	_quad(case, Vector2(gw, gd), Vector3(0.0, 0.09 + gh, 0.0), _m_case_glass, Vector3(-PI * 0.5, 0.0, 0.0))
	_box(case, Vector3(gw + 0.05, 0.022, gd + 0.05), Vector3(0.0, 0.09 + gh + 0.008, 0.0), _m_trim)
	# glass mid shelf with small treats / goods
	_box(case, Vector3(gw - 0.04, 0.01, gd - 0.04), Vector3(0.0, 0.09 + gh * 0.5, 0.0), _m_case_glass)
	for tier in 2:
		var ty := 0.09 + 0.014 + (gh * 0.5 if tier == 0 else gh * 0.5 + 0.012)
		for i in 5:
			var col: Color = PRODUCT_COLOURS[(i * 2 + tier * 3 + _theme_now) % PRODUCT_COLOURS.size()]
			var mat := _std_c("treat_%d_%d" % [i % 3, tier], col.lerp(Color(0.95, 0.85, 0.7), 0.3), 0.45)
			if (i + tier) % 2 == 0:
				_sphere(case, 0.052, Vector3(-0.31 + float(i) * 0.155, ty + 0.05, 0.02 * float(tier * 2 - 1)), mat, Vector3(1.0, 0.85, 1.0), false, 12)
			else:
				_box(case, Vector3(0.1, 0.075, 0.1), Vector3(-0.31 + float(i) * 0.155, ty + 0.038, 0.02 * float(tier * 2 - 1)), mat, Vector3(0.0, 0.3 * float(i - 2), 0.0))
	# a little price card leaning on the front
	_box(case, Vector3(0.14, 0.08, 0.01), Vector3(0.28, 0.12, 0.225), _m_labelstrip, Vector3(-0.25, 0.0, 0.0))

# --- glass-front drinks cooler along the right wall -------------------------------------------

func _room_cooler(grp: Node3D) -> void:
	var root := Node3D.new()
	root.name = "DrinksCooler"
	grp.add_child(root)
	# coordinates: front face toward -X at x = 3.76; cabinet back x = 4.56 flush to the wall at 4.565
	var zc := -2.2
	var z_lo := -2.95
	var z_hi := -1.45
	var xf := 3.76
	var xb := 4.56
	_box(root, Vector3(0.84, 0.13, 1.54), Vector3(xb - 0.4, 0.065, zc), _m_dark, Vector3.ZERO, true)
	_box(root, Vector3(0.8, 0.1, 1.5), Vector3(xb - 0.4, 2.13, zc), _m_cooler, Vector3.ZERO, true)
	_box(root, Vector3(0.16, 1.95, 1.5), Vector3(xb - 0.08, 1.105, zc), _m_cooler, Vector3.ZERO, true)
	_box(root, Vector3(0.8, 1.95, 0.07), Vector3(xb - 0.4, 1.105, z_lo + 0.035), _m_cooler, Vector3.ZERO, true)
	_box(root, Vector3(0.8, 1.95, 0.07), Vector3(xb - 0.4, 1.105, z_hi - 0.035), _m_cooler, Vector3.ZERO, true)
	# bright cool back panel + white interior sides
	_quad(root, Vector2(1.36, 1.84), Vector3(xb - 0.165, 1.105, zc), _m_cooler_glow, Vector3(0.0, -PI * 0.5, 0.0))
	_box(root, Vector3(0.62, 1.9, 0.02), Vector3(xb - 0.48, 1.105, z_lo + 0.08), _m_white)
	_box(root, Vector3(0.62, 1.9, 0.02), Vector3(xb - 0.48, 1.105, z_hi - 0.08), _m_white)
	_box(root, Vector3(0.6, 0.02, 1.42), Vector3(xb - 0.48, 0.16, zc), _m_white)
	# shelves
	var shelf_y: Array[float] = [0.36, 0.7, 1.04, 1.38, 1.72]
	for sy in shelf_y:
		_box(root, Vector3(0.58, 0.018, 1.36), Vector3(xb - 0.47, sy, zc), _m_labelstrip)
		_box(root, Vector3(0.012, 0.045, 1.36), Vector3(xf + 0.045, sy - 0.005, zc), _m_white)
	# bottles in rows of three deep
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = 0.042
	mesh.top_radius = 0.026
	mesh.height = 0.3
	mesh.radial_segments = 10
	mesh.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var transforms: Array[Transform3D] = []
	var colours: Array[Color] = []
	var drink_cols: Array[Color] = [Color(0.16, 0.55, 0.85), Color(0.85, 0.2, 0.16), Color(0.95, 0.62, 0.14), Color(0.25, 0.7, 0.3), Color(0.92, 0.86, 0.7), Color(0.55, 0.25, 0.72), Color(0.9, 0.4, 0.6), Color(0.2, 0.75, 0.78)]
	for ri in shelf_y.size():
		var base_y: float = shelf_y[ri] + 0.009 + 0.15
		var nz := 14
		for zi in nz:
			if si_hash(ri, zi, 91, 5) % 17 == 0:
				continue
			var col: Color = drink_cols[(zi / 3 + ri * 2 + (si_hash(ri, zi, 3, 1) % 3)) % drink_cols.size()]
			for di in 3:
				var bxp := xf + 0.16 + float(di) * 0.15
				var bz := zc - 0.65 + float(zi) * 0.1 + float(di) * 0.012
				var tr := Transform3D(Basis.IDENTITY, Vector3(bxp, base_y, bz))
				transforms.append(tr)
				colours.append(col.lightened(0.06 * float(di)).darkened(0.08 * float(ri % 2)))
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colours[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _m_goods_gloss
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	# two framed glass doors with chrome handles
	var door_z: Array[float] = [zc - 0.375, zc + 0.375]
	for dz in door_z:
		var dw := 0.68
		var top := 2.0
		var bot := 0.19
		var mid_y := (top + bot) * 0.5
		var dh := top - bot
		_box(root, Vector3(0.05, dh, 0.045), Vector3(xf, mid_y, dz - dw * 0.5 + 0.022), _m_cooler, Vector3.ZERO, true)
		_box(root, Vector3(0.05, dh, 0.045), Vector3(xf, mid_y, dz + dw * 0.5 - 0.022), _m_cooler, Vector3.ZERO, true)
		_box(root, Vector3(0.05, 0.055, dw), Vector3(xf, top - 0.027, dz), _m_cooler, Vector3.ZERO, true)
		_box(root, Vector3(0.05, 0.055, dw), Vector3(xf, bot + 0.027, dz), _m_cooler, Vector3.ZERO, true)
		_quad(root, Vector2(dw - 0.085, dh - 0.1), Vector3(xf - 0.004, mid_y, dz), _m_cooler_glass, Vector3(0.0, -PI * 0.5, 0.0))
		# vertical pull handle on the inner side of each door
		var hz := dz + (0.24 if dz < zc else -0.24)
		_cyl(root, 0.016, 0.62, Vector3(xf - 0.075, 1.2, hz), _m_white, Vector3.ZERO, false, 0.016, 10)
		for hy: float in [0.94, 1.46]:
			_box(root, Vector3(0.07, 0.026, 0.026), Vector3(xf - 0.04, hy, hz), _m_white)
	# header sign on top of the cooler
	_box(root, Vector3(0.08, 0.26, 1.46), Vector3(xf + 0.02, 2.32, zc), _m_cooler, Vector3.ZERO, true)
	_box(root, Vector3(0.025, 0.18, 1.32), Vector3(xf - 0.025, 2.32, zc), _glow_c("room_cool_sign", Color(0.1, 0.3, 0.45), Color(0.75, 0.9, 1.0), 1.5, 1.75))
	var lbl := _label(root, "COLD DRINKS", Vector3(xf - 0.045, 2.32, zc), 56, 0.0032, Color(0.05, 0.14, 0.24), Vector3(0.0, -PI * 0.5, 0.0))
	lbl.outline_size = 0

# --- EXIT door, framed art, clock, plants and small dressing ----------------------------------

func _room_decor(grp: Node3D) -> void:
	_exit_door(grp)
	_wall_art_set(grp)
	_wall_clock(grp)
	# two potted plants framing the exit on the front wall side
	var p1 := _make_plant(grp, Vector3(-3.95, 0.0, 3.02), 1.35, 11, Color(0.62, 0.3, 0.18), "terracotta", 34)
	_room_low_hide.append(p1)
	var p2 := _make_plant(grp, Vector3(4.02, 0.0, 3.0), 1.1, 23, Color(0.16, 0.3, 0.34), "teal", 26)
	_room_low_hide.append(p2)
	# second smaller plant beside the counter
	var p3 := _make_plant(grp, Vector3(-0.92, 0.0, -1.58), 0.7, 37, Color(0.78, 0.72, 0.6), "cream", 20)
	_room_mid_hide.append(p3)
	# entrance runner rug, layered border + field
	_box(grp, Vector3(1.34, 0.012, 2.05), Vector3(0.0, 0.006, 2.38), _m_mat)
	_box(grp, Vector3(1.18, 0.014, 1.89), Vector3(0.0, 0.007, 2.38), _m_exit_mat)
	_box(grp, Vector3(0.9, 0.016, 1.6), Vector3(0.0, 0.008, 2.38), _m_mat)
	for i in 5:
		_box(grp, Vector3(0.72, 0.017, 0.045), Vector3(0.0, 0.009, 1.92 + float(i) * 0.23), _m_exit_mat)
	# brass umbrella stand with two umbrellas to the right of the door
	var stand_x := 1.32
	var stand_z := 3.16
	_cyl(grp, 0.15, 0.46, Vector3(stand_x, 0.23, stand_z), _m_brass, Vector3.ZERO, false, 0.17, 14)
	_cyl(grp, 0.13, 0.03, Vector3(stand_x, 0.465, stand_z), _m_dark, Vector3.ZERO, false, 0.13, 14)
	_cyl(grp, 0.026, 0.78, Vector3(stand_x - 0.03, 0.72, stand_z), _m_dark, Vector3(0.1, 0.0, 0.14), false, 0.03, 8)
	_cyl(grp, 0.026, 0.3, Vector3(stand_x + 0.04, 0.56, stand_z + 0.02), _std_c("umbrella_red", Color(0.6, 0.16, 0.14), 0.7), Vector3(-0.08, 0.0, -0.12), false, 0.036, 8)
	_sphere(grp, 0.036, Vector3(stand_x + 0.07, 0.94, stand_z), _m_brass, Vector3.ONE, false, 10)
	# small stack of baskets / crates beside the shelves in the back-left corner, mid/high only
	var crates := Node3D.new()
	crates.name = "CrateStack"
	crates.position = Vector3(-4.0, 0.0, -2.55)
	grp.add_child(crates)
	var crate_mat := _std_c("crate", Color(0.52, 0.36, 0.2), 0.82)
	for ci in 3:
		var cy := 0.16 + float(ci) * 0.32
		var rot := Vector3(0.0, 0.12 * float(ci) - 0.1, 0.0)
		_box(crates, Vector3(0.52, 0.3, 0.4), Vector3(0.02 * float(ci % 2), cy, 0.03 * float(ci)), crate_mat, rot, true)
		_box(crates, Vector3(0.55, 0.035, 0.43), Vector3(0.02 * float(ci % 2), cy + 0.15, 0.03 * float(ci)), _m_trim, rot)
		_box(crates, Vector3(0.56, 0.035, 0.44), Vector3(0.02 * float(ci % 2), cy - 0.15, 0.03 * float(ci)), _m_trim, rot)
	_room_mid_hide.append(crates)
	# stacked shopping baskets just inside the entrance on the left
	var baskets := Node3D.new()
	baskets.name = "Baskets"
	baskets.position = Vector3(-1.35, 0.0, 2.72)
	baskets.rotation.y = 0.2
	grp.add_child(baskets)
	var bmat := _std_c("basket_red", Color(0.62, 0.14, 0.12), 0.55)
	var bmat2 := _std_c("basket_dark", Color(0.2, 0.14, 0.12), 0.6)
	for bi in 4:
		var by := 0.045 + float(bi) * 0.055
		var sc := 1.0 - float(bi) * 0.06
		_box(baskets, Vector3(0.46 * sc, 0.05, 0.32 * sc), Vector3(0.0, by, 0.0), bmat, Vector3(0.06, 0.0, 0.0))
		_box(baskets, Vector3(0.48 * sc, 0.02, 0.34 * sc), Vector3(0.0, by + 0.028, 0.0), bmat2, Vector3(0.06, 0.0, 0.0))
	_cyl(baskets, 0.012, 0.42, Vector3(0.0, 0.34, 0.0), _m_iron, Vector3(0.06, 0.0, PI * 0.5), false, 0.012, 8)
	_room_mid_hide.append(baskets)


func _exit_door(grp: Node3D) -> void:
	var door := Node3D.new()
	door.name = "ExitDoor"
	door.position = Vector3(0.0, 0.0, 3.505)
	grp.add_child(door)
	# since local +Z points into the room here (toward the player at -Z? no: room centre is -Z)
	# build facing -Z directly: everything sits near z=0 with front faces toward -Z.
	var z0 := 0.0
	# frame
	_box(door, Vector3(0.1, 2.32, 0.14), Vector3(-0.56, 1.16, z0 - 0.01), _m_door, Vector3.ZERO, true)
	_box(door, Vector3(0.1, 2.32, 0.14), Vector3(0.56, 1.16, z0 - 0.01), _m_door, Vector3.ZERO, true)
	_box(door, Vector3(1.22, 0.12, 0.14), Vector3(0.0, 2.26, z0 - 0.01), _m_door, Vector3.ZERO, true)
	# leaf: kick base, stiles and rails framing a tall frosted glass slit
	_box(door, Vector3(1.0, 0.78, 0.075), Vector3(0.0, 0.39, z0), _m_door, Vector3.ZERO, true)
	_box(door, Vector3(0.26, 1.36, 0.075), Vector3(-0.37, 1.46, z0), _m_door, Vector3.ZERO, true)
	_box(door, Vector3(0.26, 1.36, 0.075), Vector3(0.37, 1.46, z0), _m_door, Vector3.ZERO, true)
	_box(door, Vector3(1.0, 0.3, 0.075), Vector3(0.0, 1.99, z0), _m_door, Vector3.ZERO, true)
	_quad(door, Vector2(0.5, 1.06), Vector3(0.0, 1.46, z0 + 0.012), _glow_c("exit_glass", Color(0.2, 0.3, 0.38), Color(0.5, 0.66, 0.8), 0.8, 1.1), Vector3(0.0, PI, 0.0))
	_quad(door, Vector2(0.5, 1.06), Vector3(0.0, 1.46, z0 - 0.04), _m_case_glass, Vector3(0.0, PI, 0.0))
	for px: float in [-0.22, 0.0, 0.22]:
		_box(door, Vector3(0.024, 1.06, 0.03), Vector3(px, 1.46, z0 - 0.045), _m_door)
	# recessed lower panels
	for px: float in [-0.27, 0.27]:
		_box(door, Vector3(0.38, 0.5, 0.025), Vector3(px, 0.48, z0 - 0.045), _m_door_panel)
		_box(door, Vector3(0.3, 0.42, 0.02), Vector3(px, 0.48, z0 - 0.06), _m_door)
	_box(door, Vector3(0.3, 0.16, 0.02), Vector3(0.0, 1.95, z0 - 0.045), _m_door_panel)
	# brass kick plate and push bar
	_box(door, Vector3(0.92, 0.16, 0.02), Vector3(0.0, 0.14, z0 - 0.045), _m_brass)
	_cyl(door, 0.024, 0.82, Vector3(0.0, 1.1, z0 - 0.12), _m_brass, Vector3(0.0, 0.0, PI * 0.5), false, 0.024, 12)
	for px: float in [-0.36, 0.36]:
		_cyl(door, 0.018, 0.09, Vector3(px, 1.1, z0 - 0.08), _m_brass, Vector3(PI * 0.5, 0.0, 0.0), false, 0.018, 8)
	# threshold plate and interior mat
	_box(door, Vector3(1.1, 0.025, 0.16), Vector3(0.0, 0.012, z0 - 0.08), _m_brass)
	_box(door, Vector3(1.16, 0.012, 0.62), Vector3(0.0, 0.006, z0 - 0.5), _m_exit_mat)
	_box(door, Vector3(0.98, 0.014, 0.48), Vector3(0.0, 0.007, z0 - 0.5), _m_coir)
	# green EXIT sign box above the door, facing into the room (-Z)
	_box(door, Vector3(0.62, 0.25, 0.09), Vector3(0.0, 2.52, z0 - 0.03), _m_dark, Vector3.ZERO, true)
	_box(door, Vector3(0.56, 0.19, 0.02), Vector3(0.0, 2.52, z0 - 0.085), _m_exit_glow)
	_box(door, Vector3(0.66, 0.03, 0.11), Vector3(0.0, 2.66, z0 - 0.03), _m_trim)
	for sx: float in [-0.2, 0.2]:
		_box(door, Vector3(0.03, 0.04, 0.16), Vector3(sx, 2.665, z0 - 0.07), _m_iron)
	_exit_label = _label(door, "EXIT", Vector3(0.0, 2.52, z0 - 0.1), 104, 0.00185, Color(0.95, 1.0, 0.95), Vector3(0.0, PI, 0.0))
	_exit_label.outline_size = 14
	_exit_label.outline_modulate = Color(0.02, 0.22, 0.09)
	# small "PUSH" plate under the bar
	var push := _label(door, "PUSH", Vector3(0.0, 0.98, z0 - 0.048), 40, 0.0016, Color(0.86, 0.74, 0.44), Vector3(0.0, PI, 0.0))
	push.outline_size = 0


func _wall_art_set(grp: Node3D) -> void:
	# left wall: two pieces; right wall: two pieces between cooler and entrance; front wall: one each side
	_wall_art(grp, Vector3(-4.565, 1.85, -0.95), PI * 0.5, 0.72, 0.92, 0)
	_wall_art(grp, Vector3(-4.565, 1.85, 0.35), PI * 0.5, 0.72, 0.92, 1)
	_wall_art(grp, Vector3(-4.565, 1.85, 1.62), PI * 0.5, 0.56, 0.72, 2)
	_wall_art(grp, Vector3(4.565, 1.78, -0.35), -PI * 0.5, 0.76, 0.96, 0)
	_wall_art(grp, Vector3(4.565, 1.78, 0.95), -PI * 0.5, 0.6, 0.78, 1)
	_wall_art(grp, Vector3(-2.45, 1.82, 3.565), PI, 0.66, 0.86, 2)
	_wall_art(grp, Vector3(-1.5, 1.82, 3.565), PI, 0.52, 0.66, 1)
	_wall_art(grp, Vector3(2.45, 1.82, 3.565), PI, 0.62, 0.8, 0)


func _wall_art(grp: Node3D, pos: Vector3, yaw: float, w: float, h: float, slot: int) -> void:
	var node := Node3D.new()
	node.position = pos
	node.rotation.y = yaw
	grp.add_child(node)
	var frame_mat := _m_board
	_box(node, Vector3(w, h, 0.045), Vector3(0.0, 0.0, 0.02), frame_mat, Vector3.ZERO, false)
	_box(node, Vector3(w - 0.1, h - 0.1, 0.015), Vector3(0.0, 0.0, 0.043), _m_labelstrip)
	_box(node, Vector3(w - 0.2, h - 0.2, 0.012), Vector3(0.0, 0.0, 0.05), _m_brass)
	var art_mat := ShaderMaterial.new()
	art_mat.shader = load("res://shaders/interior_art.gdshader")
	_art_mats.append(art_mat)
	_art_slots.append(slot)
	var q := _quad(node, Vector2(w - 0.24, h - 0.24), Vector3(0.0, 0.0, 0.058), art_mat)
	q.name = "Art%d" % (_art_mats.size() - 1)


func _wall_clock(grp: Node3D) -> void:
	var clock := Node3D.new()
	clock.name = "Clock"
	clock.position = Vector3(4.565, 2.5, 0.35)
	clock.rotation.y = -PI * 0.5
	grp.add_child(clock)
	_cyl(clock, 0.27, 0.06, Vector3(0.0, 0.0, 0.02), _m_board, Vector3(PI * 0.5, 0.0, 0.0), true, 0.27, 24)
	_cyl(clock, 0.235, 0.02, Vector3(0.0, 0.0, 0.045), _m_clock_face, Vector3(PI * 0.5, 0.0, 0.0), false, 0.235, 24)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.228
	rim.outer_radius = 0.272
	rim.rings = 24
	rim.ring_segments = 8
	_mesh(clock, rim, Vector3(0.0, 0.0, 0.055), _m_brass, Vector3(PI * 0.5, 0.0, 0.0))
	# ticks
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var len := 0.05 if i % 3 == 0 else 0.03
		var thick := 0.016 if i % 3 == 0 else 0.009
		_box(clock, Vector3(thick, len, 0.008), Vector3(sin(ang) * 0.2, cos(ang) * 0.2, 0.06), _m_dark, Vector3(0.0, 0.0, -ang))
	# hands pivoted at the centre
	for hi in 2:
		var hand := Node3D.new()
		hand.position = Vector3(0.0, 0.0, 0.07 + float(hi) * 0.008)
		clock.add_child(hand)
		var hl := 0.13 if hi == 0 else 0.185
		var hw := 0.024 if hi == 0 else 0.016
		_box(hand, Vector3(hw, hl, 0.006), Vector3(0.0, hl * 0.42, 0.0), _m_dark)
		_clock_hands.append(hand)
	_sphere(clock, 0.02, Vector3(0.0, 0.0, 0.085), _m_brass, Vector3.ONE, false, 10)
	_cyl(clock, 0.008, 0.06, Vector3(0.0, 0.0, 0.04), _m_brass, Vector3.ZERO, false, 0.008, 6)

# --- lighting, reflection probe, ceiling fixtures, dust and light shafts -----------------------

func _room_lights(fx: Node3D) -> void:
	var ceiling := _group(_room, "CeilingRig")
	# four framed recessed light panels flush with the ceiling
	for px: float in [-2.75, 2.75]:
		for pz: float in [-1.55, 1.55]:
			_box(ceiling, Vector3(1.28, 0.045, 0.7), Vector3(px, 3.085, pz), _m_trim)
			_box(ceiling, Vector3(1.16, 0.02, 0.58), Vector3(px, 3.068, pz), _m_lightdiff)
			_box(ceiling, Vector3(1.22, 0.012, 0.03), Vector3(px, 3.052, pz), _m_trim)
	# two pendant lamps hanging over the shop floor with warm bulbs and cords
	var pend_x: Array[float] = [-1.85, 1.85]
	var pend_z := -0.15
	var warm := Color(1.0, 0.86, 0.68)
	for pi in pend_x.size():
		var px: float = pend_x[pi]
		_cyl(ceiling, 0.035, 0.06, Vector3(px, 3.07, pend_z), _m_brass, Vector3.ZERO, false, 0.045, 10)
		_cyl(ceiling, 0.008, 0.46, Vector3(px, 2.83, pend_z), _m_iron, Vector3.ZERO, false, 0.008, 6)
		var shade := _mesh(ceiling, _cone_mesh(0.07, 0.32, 0.24, 20), Vector3(px, 2.61, pend_z), _m_shade)
		shade.name = "Pendant%d" % pi
		_cyl(ceiling, 0.055, 0.05, Vector3(px, 2.6, pend_z), _m_brass, Vector3.ZERO, false, 0.07, 12)
		_sphere(ceiling, 0.062, Vector3(px, 2.55, pend_z), _m_bulb, Vector3(1.0, 1.15, 1.0), false, 14)
		var l := OmniLight3D.new()
		l.position = Vector3(px, 2.44, pend_z)
		l.light_color = warm
		l.light_energy = 2.15
		l.omni_range = 8.2
		l.omni_attenuation = 1.15
		l.light_specular = 0.9
		l.shadow_enabled = false
		l.shadow_bias = 0.06
		l.shadow_blur = 1.6
		ceiling.add_child(l)
		_lights_main.append(l)
		_lights.append(l)
		# additive light cone under each pendant (high / ultra only)
		var shaft := _mesh(fx, _cone_mesh(0.24, 1.05, 1.75, 20), Vector3(px, 2.56, pend_z), _m_shaft)
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shafts.append(shaft)
		_room_high_hide.append(shaft)
	# extra fill lights: cooler glow, counter accent and the green spill from the EXIT sign
	var cooler_l := OmniLight3D.new()
	cooler_l.position = Vector3(3.42, 1.3, -2.2)
	cooler_l.light_color = Color(0.72, 0.86, 1.0)
	cooler_l.light_energy = 0.85
	cooler_l.omni_range = 3.4
	cooler_l.omni_attenuation = 1.3
	cooler_l.light_specular = 0.5
	ceiling.add_child(cooler_l)
	_lights_extra.append(cooler_l)
	_lights.append(cooler_l)
	var accent_l := OmniLight3D.new()
	accent_l.position = Vector3(-2.65, 1.55, -0.35)
	accent_l.light_color = Color(1.0, 0.82, 0.58)
	accent_l.light_energy = 0.7
	accent_l.omni_range = 3.8
	accent_l.omni_attenuation = 1.25
	accent_l.light_specular = 0.7
	ceiling.add_child(accent_l)
	_lights_extra.append(accent_l)
	_lights.append(accent_l)
	var exit_l := OmniLight3D.new()
	exit_l.position = Vector3(0.0, 2.42, 2.95)
	exit_l.light_color = Color(0.34, 1.0, 0.56)
	exit_l.light_energy = 0.42
	exit_l.omni_range = 2.8
	exit_l.omni_attenuation = 1.3
	exit_l.light_specular = 0.3
	ceiling.add_child(exit_l)
	_lights_extra.append(exit_l)
	_lights.append(exit_l)
	# reflection probe: interior ambient + reflections, no sky leak into the sealed room
	_probe = ReflectionProbe.new()
	_probe.name = "RoomProbe"
	_probe.position = Vector3(0.0, 1.55, 0.0)
	_probe.size = Vector3(9.1, 3.3, 7.1)
	_probe.origin_offset = Vector3(0.0, -0.1, 0.0)
	_probe.interior = true
	_probe.enable_shadows = false
	_probe.box_projection = false
	_probe.intensity = 1.0
	_probe.max_distance = 24.0
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	_probe.ambient_color = Color(0.86, 0.8, 0.7)
	_probe.ambient_color_energy = 0.46
	_probe.visible = false
	_room.add_child(_probe)
	# floating dust motes, caught by the pendant light
	_dust = GPUParticles3D.new()
	_dust.name = "Dust"
	_dust.position = Vector3(0.0, 1.55, 0.0)
	_dust.amount = 44
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.randomness = 0.8
	_dust.fixed_fps = 30
	_dust.local_coords = false
	_dust.visibility_aabb = AABB(Vector3(-4.6, -1.7, -3.6), Vector3(9.2, 3.4, 7.2))
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.2, 1.35, 3.2)
	pm.direction = Vector3(0.1, 0.05, 0.05)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.01
	pm.initial_velocity_max = 0.05
	pm.gravity = Vector3(0.0, 0.004, 0.0)
	pm.scale_min = 0.55
	pm.scale_max = 1.5
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.14
	pm.turbulence_noise_scale = 1.8
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.07
	pm.color = Color(1.0, 0.93, 0.8, 0.55)
	_dust.process_material = pm
	var mote := QuadMesh.new()
	mote.size = Vector2(0.014, 0.014)
	var mote_mat := StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mote_mat.billboard_keep_scale = true
	mote_mat.albedo_color = Color(1.0, 0.9, 0.72, 0.5)
	mote_mat.albedo_texture = _soft_dot_texture()
	mote_mat.vertex_color_use_as_albedo = true
	mote.material = mote_mat
	_dust.draw_pass_1 = mote
	fx.add_child(_dust)


func _soft_dot_texture() -> GradientTexture2D:
	if _dot_tex != null:
		return _dot_tex
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_dot_tex = t
	return t

# --- theme, probe and light updates -----------------------------------------------------------

func _apply_theme(theme: int, name_: String) -> void:
	_theme_now = theme
	var st := _style(theme)
	var pal: Array = THEMES[theme % THEMES.size()]
	var primary: Color = pal[0]
	var board: Color = pal[1]
	var wall_c: Color = pal[2]
	var trim_c: Color = pal[3]
	var light_c: Color = pal[4]
	var counter_c: Color = pal[5]
	if _m_wall != null:
		_m_wall.set_shader_parameter("pattern", int(st.pattern))
		_m_wall.set_shader_parameter("paper_color", st.paper)
		_m_wall.set_shader_parameter("ink_color", st.ink)
		_m_wall.set_shader_parameter("wainscot_color", st.wainscot)
		_m_wall.set_shader_parameter("wainscot_ink", (st.wainscot as Color).darkened(0.45))
		_m_wall.set_shader_parameter("rail_y", -0.57)
		_m_wall.set_shader_parameter("seed", float(theme) * 1.31 + 0.4)
		var fl: Array = st.floor
		_m_floor.set_shader_parameter("style", int(fl[0]))
		_m_floor.set_shader_parameter("color_a", fl[1])
		_m_floor.set_shader_parameter("color_b", fl[2])
		_m_floor.set_shader_parameter("color_c", fl[3])
		_m_floor.set_shader_parameter("grout_color", fl[4])
		_m_floor.set_shader_parameter("tile_size", float(fl[5]))
		_m_floor.set_shader_parameter("gloss", float(fl[6]))
		_m_floor.set_shader_parameter("seed", float(theme) * 0.73 + 0.2)
		var ce: Array = st.ceiling
		_m_ceiling.set_shader_parameter("pattern", int(ce[0]))
		_m_ceiling.set_shader_parameter("color_a", ce[1])
		_m_ceiling.set_shader_parameter("color_b", ce[2])
		_m_ceiling.set_shader_parameter("seed", float(theme) * 0.57 + 1.1)
		# joinery
		var trim_base := trim_c.lerp(board, 0.34)
		if _lum(trim_base) < 0.2:
			trim_base = trim_base.lerp(Color(0.72, 0.56, 0.4), 0.45)
		_set_wood(_m_trim, trim_base, trim_base.darkened(0.5), 1.0, 0, 0.16, 0.5, float(theme) + 0.8, 0.0)
		var c: Array = st.counter
		_set_wood(_m_counter, c[0], c[1], float(c[2]), int(c[3]), 0.16, 0.5, float(theme) + 1.4, 0.0)
		var t: Array = st.top
		var top_gloss := float(t[2])
		_set_wood(_m_top, t[0], t[1], float(t[3]), 0, 0.2, top_gloss, float(theme) + 2.1, 0.0)
		var shelf_a := trim_c.lerp(counter_c, 0.5)
		_set_wood(_m_shelf, shelf_a, shelf_a.darkened(0.5), 0.35, 2, 0.145, 0.42, float(theme) + 3.3, 0.0)
		_set_wood(_m_board, trim_c.lerp(board, 0.22), trim_c.darkened(0.6), 0.6, 1, 0.17, 0.42, float(theme) + 4.1, 0.0)
		var d: Array = st.door
		_set_wood(_m_door, d[0], d[1], 1.0, int(d[2]), 0.14, 0.58, float(theme) + 5.2, 0.0)
		var panel_c := trim_c.lerp(board, 0.42)
		_set_wood(_m_door_panel, panel_c, panel_c.darkened(0.5), 1.0, 0, 0.16, 0.5, float(theme) + 6.0, 0.0)
		# emissive fixtures pick up the theme's sign board and light colour
		var sign_em := board.lerp(Color(1.0, 0.9, 0.7), 0.3)
		_m_sign_glow.set_shader_parameter("albedo_color", sign_em.darkened(0.6))
		_m_sign_glow.set_shader_parameter("emission_color", sign_em)
		_m_sign_glow.set_shader_parameter("day_energy", 1.28)
		_m_sign_glow.set_shader_parameter("night_energy", 1.62)
		_m_lightdiff.set_shader_parameter("albedo_color", light_c.lerp(Color(0.9, 0.88, 0.82), 0.5))
		_m_lightdiff.set_shader_parameter("emission_color", light_c.lerp(Color(1.0, 0.96, 0.88), 0.45))
		_m_lightdiff.set_shader_parameter("day_energy", 1.42)
		_m_lightdiff.set_shader_parameter("night_energy", 1.66)
		_m_bulb.set_shader_parameter("albedo_color", light_c.darkened(0.3))
		_m_bulb.set_shader_parameter("emission_color", light_c.lerp(Color(1.0, 0.92, 0.8), 0.3))
		_m_bulb.set_shader_parameter("day_energy", 2.15)
		_m_bulb.set_shader_parameter("night_energy", 2.75)
		_m_cooler_glow.set_shader_parameter("emission_color", Color(0.72, 0.88, 1.0).lerp(light_c, 0.12))
		_m_screen.set_shader_parameter("emission_color", Color(0.3, 0.72, 1.0).lerp(light_c, 0.25))
		_m_shaft.set_shader_parameter("color", light_c.lerp(Color(1.0, 0.9, 0.75), 0.25))
		# framed art: palette drawn from the shop's theme
		for i in _art_mats.size():
			var am: ShaderMaterial = _art_mats[i]
			var slot: int = _art_slots[i]
			var alt_pal: Array = THEMES[(theme + 2 + slot * 3) % THEMES.size()]
			am.set_shader_parameter("style", int(st.art[slot % 3]))
			am.set_shader_parameter("paper", board.lerp(Color(0.96, 0.93, 0.84), 0.55))
			am.set_shader_parameter("c1", primary.lerp(Color(0.86, 0.28, 0.16), 0.2))
			am.set_shader_parameter("c2", (alt_pal[0] as Color).lerp(Color(0.14, 0.36, 0.44), 0.35))
			am.set_shader_parameter("c3", light_c.lerp(Color(0.96, 0.72, 0.3), 0.45))
			am.set_shader_parameter("c4", wall_c.lerp(Color(0.94, 0.88, 0.76), 0.4))
			am.set_shader_parameter("seed", float(theme) * 1.7 + float(i) * 0.9)
		# sign board text
		if _shop_label != null:
			_shop_label.text = name_
			var ink := Color(0.12, 0.07, 0.04) if _lum(sign_em) > 0.42 else Color(0.96, 0.92, 0.84)
			_shop_label.modulate = ink
			_shop_label.pixel_size = _fit_pixel(name_, 96, 5.3, 0.0042)
		# light colours follow the theme
		var warm := Color(1.0, 0.86, 0.68).lerp(light_c, 0.3)
		for l in _lights_main:
			l.light_color = warm
		if _lights_extra.size() >= 2:
			_lights_extra[1].light_color = light_c.lerp(Color(1.0, 0.86, 0.68), 0.35)
		if _probe != null:
			_probe.ambient_color = wall_c.lerp(Color(0.95, 0.9, 0.82), 0.5).lerp(Color(1.0, 0.94, 0.86), 0.25)
	# storefront theme label (existing entrance nodes are themed at build time)
	if not _entrances.is_empty():
		_update_storefront_lights(true)


func _set_wood(m: ShaderMaterial, a: Color, b: Color, paint: float, planks: int, plank_w: float, gloss: float, seed: float, axis: float) -> void:
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("paint", paint)
	m.set_shader_parameter("planks", planks)
	m.set_shader_parameter("plank_w", plank_w)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("grain_axis", axis)


func _update_probe(force: bool) -> void:
	if _probe == null:
		return
	var tier := _quality_tier()
	var want_visible := _inside and _built
	if force and want_visible:
		# re-trigger a bake for the current room position / theme
		_probe.visible = false
	_probe.visible = want_visible
	if not want_visible:
		return
	if tier >= 2:
		_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
	else:
		_probe.update_mode = ReflectionProbe.UPDATE_ONCE


func _update_storefront_lights(force: bool) -> void:
	var night := 1.0 if (city != null and city._night) else 0.0
	if not force and absf(night - _night) < 0.01:
		return
	_night = night
	var low := _quality_tier() == 0
	for l in _sf_lights:
		if not is_instance_valid(l):
			continue
		l.visible = not low
		l.light_energy = lerpf(0.22, 1.55, night)
		l.omni_range = lerpf(3.4, 5.0, night)


func _update_clock() -> void:
	if _clock_hands.size() < 2:
		return
	var t := Time.get_time_dict_from_system()
	var hours := float(int(t.hour) % 12) + float(t.minute) / 60.0
	var minutes := float(t.minute) + float(t.second) / 60.0
	_clock_hands[0].rotation.z = -hours / 12.0 * TAU
	_clock_hands[1].rotation.z = -minutes / 60.0 * TAU

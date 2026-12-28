@tool
class_name CityMaterials
extends RefCounted
## Loads the photographed (CC0) textures into texture arrays and sets up the shared materials.

const WALLS := ["siding", "stucco", "painted_plaster", "brick_red", "brick_tan", "concrete", "concrete_rough", "corrugated", "marble", "metal"]
# depth of the joints of each wall material, in metres
const RELIEF := [0.022, 0.008, 0.0, 0.05, 0.03, 0.0, 0.006, 0.03, 0.0, 0.0]
const GROUND := ["asphalt", "concrete", "grass", "sand", "rock", "forest_floor", "paving", "gravel_roof", "roof_tiles"]

var facade: ShaderMaterial
var roof: ShaderMaterial
var road: ShaderMaterial
var terrain: ShaderMaterial
var far_ground: ShaderMaterial
var water: ShaderMaterial


func _init(data: CityData) -> void:
	var means: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/tex/means.json"))
	var ground_color := _array("g", GROUND, "color")
	var ground_normal := _array("g", GROUND, "normal")

	facade = _shader("facade")
	facade.set_shader_parameter("wall_color", _array("w", WALLS, "color"))
	facade.set_shader_parameter("wall_normal", _array("w", WALLS, "normal"))
	facade.set_shader_parameter("wall_rough", _array("w", WALLS, "rough"))
	facade.set_shader_parameter("layer_luma", _luma(means, "w", WALLS))
	facade.set_shader_parameter("relief", PackedFloat32Array(RELIEF))

	roof = _shader("roof")
	roof.set_shader_parameter("ground_color", ground_color)
	roof.set_shader_parameter("ground_normal", ground_normal)
	roof.set_shader_parameter("layer_luma", _luma(means, "g", GROUND))

	road = _shader("road")
	road.set_shader_parameter("ground_color", ground_color)
	road.set_shader_parameter("ground_normal", ground_normal)

	terrain = _shader("terrain")
	terrain.set_shader_parameter("ground_color", ground_color)
	terrain.set_shader_parameter("ground_normal", ground_normal)

	far_ground = _shader("farground")
	var city_map: Texture2D = load("res://data/citymap.jpg")
	far_ground.set_shader_parameter("city_map", city_map)
	# the colour map covers the 4 m grid, one texel of which is the far edge
	far_ground.set_shader_parameter("extent", Vector4(data.x0, data.z0, data.tc * data.tile + data.cell, data.tr * data.tile + data.cell))

	water = _shader("water")
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018
	noise.fractal_octaves = 4
	var ripple := NoiseTexture2D.new()
	ripple.width = 512
	ripple.height = 512
	ripple.seamless = true
	ripple.as_normal_map = true
	ripple.bump_strength = 7.0
	ripple.generate_mipmaps = true
	ripple.noise = noise
	water.set_shader_parameter("ripple", ripple)


## Quality-dependent shader tuning: low graphics shorten the facade ray-march (parallax occlusion);
## the top tiers keep the full depth. The wall and trim surfaces share this material, so one call
## covers every building.
func set_quality(value: String) -> void:
	var steps := 28
	if value == "low":
		steps = 6
	elif value == "medium":
		steps = 14
	elif value == "high":
		steps = 22
	if facade:
		facade.set_shader_parameter("parallax_steps", steps)


static func _shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	return m


static func _luma(means: Dictionary, prefix: String, list: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for name in list:
		var c: Array = means["%s_%s" % [prefix, name]]
		out.append(c[0] * 0.2126 + c[1] * 0.7152 + c[2] * 0.0722)
	return out


static func _array(prefix: String, list: Array, kind: String) -> Texture2DArray:
	var images: Array[Image] = []
	for name in list:
		var texture: Texture2D = load("res://assets/tex/%s_%s_%s.jpg" % [prefix, name, kind])
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGB8)
		var side := 1024 if prefix == "g" else 512
		if image.get_width() != side:
			image.resize(side, side, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		images.append(image)
	var array := Texture2DArray.new()
	array.create_from_images(images)
	return array

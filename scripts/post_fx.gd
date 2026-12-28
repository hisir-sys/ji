@tool
class_name SFPostFx
extends CompositorEffect
## Runs post_fx.glsl over each frame. SFSky fills in the sun, the clouds and the strengths.

const CONTEXT := &"sf_post"
# the finished frame cannot be read and written at once, so it is copied first
const COPY := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform readonly image2D from_image;
layout(rgba16f, set = 0, binding = 1) uniform writeonly image2D to_image;
void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	if (all(lessThan(pixel, imageSize(to_image)))) {
		imageStore(to_image, pixel, imageLoad(from_image, pixel));
	}
}
"""

var sun_direction := Vector3.UP
var sun_colour := Color.WHITE
var shafts := 1.0
var haze := 0.0
var cloud_shadow := 0.0
var cloud_cover := 0.56
var motion_blur := 0.4
var clock := 0.0
# cinematic finishing, tuned per quality tier by SFSky
var sharpening := 0.0
var vignette := 0.0
var chroma := 0.0
var split_tone := 0.0
var rain := 0.0
var flare := 0.0
var night := 0.0

var _rd: RenderingDevice
var _shader := RID()
var _pipeline := RID()
var _copy_shader := RID()
var _copy_pipeline := RID()
var _nearest := RID()
var _linear := RID()
var _params := RID()
var _last_view := {}


func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	needs_motion_vectors = true
	_rd = RenderingServer.get_rendering_device()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd:
		for rid in [_shader, _copy_shader, _nearest, _linear, _params]:
			if rid.is_valid():
				_rd.free_rid(rid)


func _setup() -> bool:
	if _pipeline.is_valid():
		return true
	var file: RDShaderFile = load("res://shaders/post_fx.glsl")
	_shader = _rd.shader_create_from_spirv(file.get_spirv())
	if not _shader.is_valid():
		return false
	_pipeline = _rd.compute_pipeline_create(_shader)
	var source := RDShaderSource.new()
	source.source_compute = COPY
	_copy_shader = _rd.shader_create_from_spirv(_rd.shader_compile_spirv_from_source(source))
	_copy_pipeline = _rd.compute_pipeline_create(_copy_shader)
	var state := RDSamplerState.new()
	_nearest = _rd.sampler_create(state)
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_linear = _rd.sampler_create(state)
	_params = _rd.uniform_buffer_create(256)
	return true


func _uniform(binding: int, type: int, ids: Array) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = type
	u.binding = binding
	for id in ids:
		u.add_id(id)
	return u


static func _floats(t: Transform3D) -> PackedFloat32Array:
	var b := t.basis
	return PackedFloat32Array([b.x.x, b.x.y, b.x.z, 0, b.y.x, b.y.y, b.y.z, 0, b.z.x, b.z.y, b.z.z, 0,
			t.origin.x, t.origin.y, t.origin.z, 1])


func _render_callback(_type: int, render_data: RenderData) -> void:
	# `enabled` is CompositorEffect's own switch; low graphics turn the pass off so it costs nothing
	if not enabled or _rd == null or not _setup():
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene := render_data.get_render_scene_data() as RenderSceneDataRD
	if buffers == null or scene == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	if not buffers.has_texture(CONTEXT, &"copy"):
		buffers.create_texture(CONTEXT, &"copy", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
				RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,
				RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var camera := scene.get_cam_transform()
	var projection := scene.get_cam_projection()
	var view := camera.affine_inverse()
	var key := buffers.get_instance_id()
	var before: Transform3D = _last_view.get(key, view)
	_last_view[key] = view

	# where the sun is on the screen, if it is in front
	var sun_view := view.basis * sun_direction
	var sun_uv := Vector2(0.5, 0.5)
	var rays := 0.0
	if sun_view.z < -0.05:
		var ndc := Vector2(sun_view.x * projection.x.x, sun_view.y * projection.y.y) / -sun_view.z
		sun_uv = Vector2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5)
		rays = shafts * smoothstep(0.05, 0.6, -sun_view.z)

	var data := _floats(camera)
	data.append_array(_floats(before))
	data.append_array(PackedFloat32Array([projection.x.x, projection.y.y, projection.get_z_near(), projection.get_z_far(),
			sun_direction.x, sun_direction.y, sun_direction.z, clock,
			sun_uv.x, sun_uv.y, rays, cloud_cover,
			motion_blur * minf(1.0, Engine.get_frames_per_second() / 60.0), haze, cloud_shadow, sharpening,
			sun_colour.r, sun_colour.g, sun_colour.b, 1.0,
			size.x, size.y, 1.0 / size.x, 1.0 / size.y,
			vignette, 0.0, chroma, split_tone,
			rain, flare, night, 0.0]))
	var bytes := data.to_byte_array()
	_rd.buffer_update(_params, 0, bytes.size(), bytes)

	for layer in buffers.get_view_count():
		var color := buffers.get_color_layer(layer)
		var copy := buffers.get_texture_slice(CONTEXT, &"copy", layer, 0, 1, 1)
		var copy_set := UniformSetCacheRD.get_cache(_copy_shader, 0, [
			_uniform(0, RenderingDevice.UNIFORM_TYPE_IMAGE, [color]),
			_uniform(1, RenderingDevice.UNIFORM_TYPE_IMAGE, [copy]),
		])
		var copying := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(copying, _copy_pipeline)
		_rd.compute_list_bind_uniform_set(copying, copy_set, 0)
		_rd.compute_list_dispatch(copying, (size.x + 7) / 8, (size.y + 7) / 8, 1)
		_rd.compute_list_end()
		var uniforms := [
			_uniform(0, RenderingDevice.UNIFORM_TYPE_IMAGE, [color]),
			_uniform(1, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_linear, copy]),
			_uniform(2, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_nearest, buffers.get_depth_layer(layer)]),
			_uniform(3, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_nearest, buffers.get_velocity_layer(layer)]),
			_uniform(4, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_params]),
		]
		var set_ := UniformSetCacheRD.get_cache(_shader, 0, uniforms)
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _pipeline)
		_rd.compute_list_bind_uniform_set(list, set_, 0)
		_rd.compute_list_dispatch(list, (size.x + 7) / 8, (size.y + 7) / 8, 1)
		_rd.compute_list_end()

@tool
class_name MeshData
extends RefCounted
## Growable vertex arrays for one surface. Filled on worker threads, turned into a mesh on the main thread.

var v := PackedVector3Array()
var n := PackedVector3Array()
var t := PackedFloat32Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var col := PackedColorArray()
var custom := PackedFloat32Array()
var idx := PackedInt32Array()


func vert(p: Vector3, normal: Vector3, tangent: Vector3, a: Vector2, b: Vector2, c: Color, d: Color) -> int:
	v.append(p)
	n.append(normal)
	t.append(tangent.x); t.append(tangent.y); t.append(tangent.z); t.append(1.0)
	uv.append(a)
	uv2.append(b)
	col.append(c)
	custom.append(d.r); custom.append(d.g); custom.append(d.b); custom.append(d.a)
	return v.size() - 1


func tri(a: int, b: int, c: int) -> void:
	idx.append(a); idx.append(b); idx.append(c)


## Corners counter-clockwise as seen from the front: lower left, lower right, upper right, upper left.
func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2_: Vector2, uv3: Vector2,
		size: Vector2, c: Color, d: Color) -> void:
	var normal := (p1 - p0).cross(p3 - p0)
	if normal.length_squared() < 1e-10:
		normal = (p2 - p0).cross(p3 - p0)
	normal = normal.normalized()
	var tangent := (p1 - p0).normalized()
	var a := vert(p0, normal, tangent, uv0, size, c, d)
	var b := vert(p1, normal, tangent, uv1, size, c, d)
	var e := vert(p2, normal, tangent, uv2_, size, c, d)
	var f := vert(p3, normal, tangent, uv3, size, c, d)
	tri(a, e, b)
	tri(a, f, e)


## Turns the vertex arrays into one surface. `compress` enables Godot's mesh attribute compression
## (16-bit normals/tangents and tightly packed attributes), cutting vertex memory and bandwidth on
## low-end GPUs. The custom0 channel stays RGBA float, as the facade and road shaders read exact values.
func to_mesh(material: Material, compress := true) -> ArrayMesh:
	if idx.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TANGENT] = t
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if compress:
		flags |= Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	mesh.surface_set_material(0, material)
	return mesh


## Appends another batch of geometry to this one (draw call batching). Indices are rebased so
## both sets of triangles share a single surface and material.
func append(other: MeshData) -> void:
	if other.idx.is_empty():
		return
	var base := v.size()
	v.append_array(other.v)
	n.append_array(other.n)
	t.append_array(other.t)
	uv.append_array(other.uv)
	uv2.append_array(other.uv2)
	col.append_array(other.col)
	custom.append_array(other.custom)
	idx.resize(idx.size() + other.idx.size())
	var at := idx.size() - other.idx.size()
	for i in other.idx.size():
		idx[at + i] = base + other.idx[i]


## Collision triangles.
func faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(idx.size())
	for i in idx.size():
		out[i] = v[idx[i]]
	return out

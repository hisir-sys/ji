class_name SFBikeMesh
extends RefCounted
## Motorbike and scooter bodies, and where the rider holds on. Generic designs, facing +Z.


## Hips, handgrips and footrests (right-hand side; the left mirrors it) and how far the rider leans.
static func rider(kind: String, z: float) -> Dictionary:
	match kind:
		"sport":
			return {"hip": Vector3(0, 0.93, -0.3), "lean": 0.85, "hand": Vector3(0.29, 0.93, z - 0.3), "foot": Vector3(0.22, 0.42, -0.14)}
		"cruiser":
			return {"hip": Vector3(0, 0.82, -0.34), "lean": 0.08, "hand": Vector3(0.36, 1.12, z - 0.58), "foot": Vector3(0.24, 0.36, 0.5)}
		"adventure":
			return {"hip": Vector3(0, 0.98, -0.26), "lean": 0.25, "hand": Vector3(0.36, 1.2, z - 0.4), "foot": Vector3(0.22, 0.45, 0.02)}
		_:
			return {"hip": Vector3(0, 0.86, -0.28), "lean": 0.05, "hand": Vector3(0.29, 1.08, z - 0.22), "foot": Vector3(0.14, 0.34, 0.26)}


static func wheel(s: SFCarMesh.Surfaces, r: float, width: float, kind: String) -> void:
	var out := Vector3.RIGHT
	var u := Vector3.UP
	var v := out.cross(u)
	var h := width * 0.5
	# a rounded motorbike tyre
	var tyre: Array = []
	for i in 13:
		var a := PI * i / 12.0
		tyre.append([-cos(a) * h, r * 0.76 + pow(sin(a), 0.6) * r * 0.24])
	SFCarMesh.lathe(s, "rubber", Vector3.ZERO, out, u, v, tyre, 36, 6)
	for side in [-1.0, 1.0]:
		var axis: Vector3 = out * side
		var w: Vector3 = axis.cross(u)
		SFCarMesh.lathe(s, "chrome" if kind == "cruiser" else "rim", Vector3.ZERO, axis, u, w, [[h * 0.45, r * 0.78], [h * 0.6, r * 0.74], [h * 0.3, r * 0.68]], 36, 7)
		SFCarMesh.lathe(s, "chrome", Vector3.ZERO, axis, u, w, [[h * 0.5 + 0.012, r * 0.5], [h * 0.5 + 0.012, r * 0.3]], 28, 8)
	SFCarMesh.tube(s, "dark", Vector3(-h - 0.02, 0, 0), Vector3(h + 0.02, 0, 0), r * 0.13, 12)
	var spokes := 28 if kind == "cruiser" or kind == "adventure" else 7
	for i in spokes:
		var a := TAU * i / spokes
		var d := Vector3(0, cos(a), sin(a))
		var thick := 0.004 if spokes > 10 else r * 0.045
		SFCarMesh.tube(s, "chrome" if spokes > 10 else "rim", d * r * 0.1, d * r * 0.72, thick, 5)


static func build(spec: Dictionary, mats: Dictionary) -> ArrayMesh:
	var s := SFCarMesh.Surfaces.new(mats)
	var kind: String = spec.bike
	var z: float = spec.axle
	var r: float = spec.wheel
	var hold := rider(kind, z)
	var bar: Vector3 = hold.hand
	var seat: float = hold.hip.y - 0.12
	# forks, yokes, bars, mirrors and headlamp
	var head := Vector3(0, minf(bar.y, 0.98) - 0.02, z - 0.27)
	for x in [-1.0, 1.0]:
		var axle := Vector3(x * 0.085, r, z)
		var top := head + Vector3(x * 0.085, 0.02, 0)
		SFCarMesh.tube(s, "chrome", axle, axle.lerp(top, 0.5), 0.022, 10)
		SFCarMesh.tube(s, "dark" if kind == "sport" else "chrome", axle.lerp(top, 0.45), top, 0.032, 10)
		var grip := Vector3(x * bar.x, bar.y, bar.z)
		SFCarMesh.tube(s, "dark", head + Vector3(0, 0.05, 0), Vector3(x * 0.16, bar.y, bar.z + 0.02), 0.018, 8)
		SFCarMesh.tube(s, "dark", Vector3(x * 0.16, bar.y, bar.z + 0.02), grip, 0.016, 8)
		SFCarMesh.tube(s, "rubber", grip - Vector3(x * 0.09, 0, 0), grip + Vector3(x * 0.03, 0, 0), 0.025, 10)
		SFCarMesh.tube(s, "chrome", grip + Vector3(0, 0, 0.03), grip + Vector3(-x * 0.1, -0.005, 0.07), 0.008, 6)
		SFCarMesh.tube(s, "dark", grip - Vector3(x * 0.1, 0, 0), grip + Vector3(x * 0.02, 0.16, 0.02), 0.009, 6)
		SFCarMesh.ellipsoid(s, "chrome", grip + Vector3(x * 0.03, 0.18, 0.02), Vector3(0.07, 0.04, 0.025))
		SFCarMesh.ellipsoid(s, "head" if x > 0 else "head", Vector3(x * 0.15, head.y - 0.12, z - 0.14), Vector3(0.028, 0.028, 0.045))
	# front mudguard
	SFCarMesh.guard(s, "paint", Vector3(0, r, z), r + 0.04, 0.085, -0.75, 1.2)
	# frame, swing arm, footrests
	for x in [-1.0, 1.0]:
		SFCarMesh.tube(s, "dark", Vector3(x * 0.11, r, -z), Vector3(x * 0.1, 0.5, -0.12), 0.035, 8)
		SFCarMesh.tube(s, "dark", Vector3(x * 0.1, 0.5, -0.12), head + Vector3(x * 0.04, -0.05, -0.02), 0.032, 8)
		SFCarMesh.tube(s, "dark", Vector3(x * 0.1, 0.55, -0.12), Vector3(x * 0.08, seat, -z + 0.05), 0.022, 8)
		SFCarMesh.tube(s, "chrome", Vector3(x * 0.12, seat - 0.05, -z + 0.2), Vector3(x * 0.11, r, -z), 0.028, 10)
		var peg: Vector3 = hold.foot
		SFCarMesh.tube(s, "dark", Vector3(x * 0.08, peg.y, peg.z - 0.04), Vector3(x * (peg.x + 0.05), peg.y - 0.04, peg.z), 0.018, 8)
	if kind == "scooter":
		SFCarMesh.box(s, "dark", Vector3(0, 0.3, 0.14), Vector3(0.36, 0.05, 0.54))
		SFCarMesh.loft(s, "paint", [[-0.86, 0.6, 0.04, 0.05], [-0.7, 0.55, 0.17, 0.17], [-0.4, 0.5, 0.2, 0.22], [-0.15, 0.47, 0.17, 0.2], [-0.08, 0.42, 0.1, 0.12]])
		SFCarMesh.loft(s, "paint", [[0.36, 0.55, 0.07, 0.24], [0.45, 0.62, 0.2, 0.36], [0.53, 0.68, 0.16, 0.4], [0.58, 0.72, 0.05, 0.3]], 0.6)
		SFCarMesh.loft(s, "paint", [[head.z - 0.08, head.y + 0.1, 0.07, 0.06], [head.z, head.y + 0.1, 0.13, 0.1], [head.z + 0.09, head.y + 0.09, 0.07, 0.07]])
		SFCarMesh.ellipsoid(s, "head", Vector3(0, head.y + 0.1, head.z + 0.09), Vector3(0.07, 0.06, 0.03))
		SFCarMesh.loft(s, "seat", [[-0.68, seat - 0.02, 0.09, 0.03], [-0.5, seat, 0.15, 0.055], [-0.18, seat - 0.01, 0.13, 0.05], [-0.1, seat - 0.05, 0.05, 0.02]])
	else:
		# engine with cooling fins
		SFCarMesh.box(s, "dark", Vector3(0, 0.43, 0.02), Vector3(0.26, 0.24, 0.42))
		for i in 7:
			var y := 0.5 + i * 0.025
			SFCarMesh.box(s, "chrome" if kind == "cruiser" else "rim", Vector3(0, y, 0.12 + i * 0.006), Vector3(0.3, 0.008, 0.2))
			SFCarMesh.box(s, "chrome" if kind == "cruiser" else "rim", Vector3(0, y, -0.08 - i * 0.006), Vector3(0.3, 0.008, 0.16))
		for x in [-1.0, 1.0]:
			SFCarMesh.tube(s, "chrome" if kind == "cruiser" else "rim", Vector3(x * 0.12, 0.4, -0.02), Vector3(x * 0.18, 0.4, -0.02), 0.13, 20)
		# exhaust: down from the engine and back to the silencer
		var out_y := 0.34 if kind == "cruiser" else 0.52
		var path := [Vector3(0.1, 0.48, 0.25), Vector3(0.15, 0.3, 0.3), Vector3(0.18, 0.25, 0.08), Vector3(0.18, 0.29, -0.28), Vector3(0.19, out_y, -0.55)]
		for i in path.size() - 1:
			SFCarMesh.tube(s, "chrome", path[i], path[i + 1], 0.033, 10)
		SFCarMesh.tube(s, "chrome", path[-1], Vector3(0.2, out_y + (0.02 if kind == "cruiser" else 0.12), -z - 0.14), 0.055, 14, 0.07)
		# tank, seat and tail
		var tank: float = seat + 0.1
		SFCarMesh.loft(s, "paint", [[-0.14, tank - 0.07, 0.07, 0.05], [0.04, tank, 0.15, 0.11], [0.24, tank + 0.04, 0.18, 0.13], [0.4, tank + 0.02, 0.13, 0.11], [0.48, tank - 0.02, 0.05, 0.05]])
		SFCarMesh.ellipsoid(s, "chrome", Vector3(0, tank + 0.17, 0.22), Vector3(0.045, 0.012, 0.045))
		SFCarMesh.loft(s, "seat", [[-0.66, seat + 0.02, 0.07, 0.03], [-0.45, seat, 0.14, 0.05], [-0.22, seat - 0.03, 0.12, 0.045], [-0.1, seat + 0.01, 0.08, 0.03]])
		var lift := 0.12 if kind == "sport" else 0.0
		SFCarMesh.loft(s, "paint", [[-z - 0.24, seat + lift - 0.02, 0.03, 0.025], [-z - 0.05, seat + lift - 0.06, 0.1, 0.07], [-z + 0.25, seat - 0.1, 0.13, 0.09], [-0.2, seat - 0.14, 0.1, 0.07]])
		SFCarMesh.box(s, "tail", Vector3(0, seat + lift - 0.02, -z - 0.26), Vector3(0.11, 0.05, 0.03))
		SFCarMesh.box(s, "plate", Vector3(0, seat - 0.2 + lift, -z - 0.27), Vector3(0.18, 0.11, 0.012))
		if kind == "sport":
			# full fairing and screen
			SFCarMesh.loft(s, "paint", [[-0.05, 0.4, 0.14, 0.14], [0.15, 0.55, 0.2, 0.3], [0.4, 0.66, 0.21, 0.3], [z - 0.14, 0.86, 0.17, 0.17], [z + 0.04, 0.84, 0.09, 0.1], [z + 0.1, 0.82, 0.02, 0.03]], 0.55)
			SFCarMesh.loft(s, "dark", [[0.1, 0.27, 0.1, 0.05], [0.3, 0.28, 0.17, 0.1], [0.48, 0.38, 0.08, 0.08]], 0.6)
			SFCarMesh.loft(s, "glass", [[z - 0.3, 1.12, 0.08, 0.015], [z - 0.18, 1.07, 0.13, 0.04], [z - 0.04, 0.95, 0.12, 0.02]])
			for x in [-1.0, 1.0]:
				SFCarMesh.ellipsoid(s, "head", Vector3(x * 0.08, 0.86, z + 0.02), Vector3(0.055, 0.035, 0.06))
		else:
			var lamp := Vector3(0, head.y + 0.02, z - 0.14)
			SFCarMesh.ellipsoid(s, "chrome" if kind == "cruiser" else "paint", lamp, Vector3(0.11, 0.11, 0.12))
			SFCarMesh.ellipsoid(s, "head", lamp + Vector3(0, 0, 0.085), Vector3(0.085, 0.085, 0.045))
		if kind == "cruiser":
			SFCarMesh.guard(s, "paint", Vector3(0, r, -z), r + 0.05, 0.13, -1.5, 0.45)
		if kind == "adventure":
			SFCarMesh.loft(s, "paint", [[z - 0.2, 0.98, 0.1, 0.09], [z + 0.02, 0.98, 0.08, 0.06], [z + 0.24, 0.9, 0.025, 0.02]], 0.7)
			SFCarMesh.loft(s, "glass", [[z - 0.26, 1.36, 0.08, 0.01], [z - 0.2, 1.22, 0.14, 0.02], [z - 0.14, 1.06, 0.1, 0.02]])
			for x in [-1.0, 1.0]:
				SFCarMesh.box(s, "rim", Vector3(x * 0.28, seat - 0.12, -z - 0.02), Vector3(0.18, 0.34, 0.44))
	return s.commit()

@tool
class_name SFTreeGrower
extends RefCounted
## Space colonisation: branches grow step by step towards points scattered through the crown, then thicken
## from the tips back to the root (the pipe model). Returns the skeleton as positions, parents and radii.


static func grow(points: PackedVector3Array, fork: float, step: float, kill: float, reach: float, tip: float) -> Dictionary:
	var pos := PackedVector3Array([Vector3.ZERO])
	var parent := PackedInt32Array([-1])
	var height := 0.0
	while height < fork - 0.01:
		height = minf(height + step, fork)
		parent.append(pos.size() - 1)
		pos.append(Vector3(0, height, 0))

	var alive := PackedByteArray()
	var nearest := PackedInt32Array()
	var near_d := PackedFloat32Array()
	alive.resize(points.size())
	alive.fill(1)
	nearest.resize(points.size())
	near_d.resize(points.size())
	near_d.fill(1e18)
	var checked := 0
	for round_ in 80:
		# only the nodes added since the last round can be nearer than what each point already has
		for a in points.size():
			if not alive[a]:
				continue
			for i in range(checked, pos.size()):
				var d := points[a].distance_squared_to(pos[i])
				if d < near_d[a]:
					near_d[a] = d
					nearest[a] = i
			if near_d[a] < kill * kill:
				alive[a] = 0
		checked = pos.size()
		var pull := {}
		# branches look far for their first points and then only nearby
		var far := reach * (3.0 if pos.size() < fork / step + 4.0 else 1.0)
		for a in points.size():
			if alive[a] and near_d[a] < far * far:
				var i := nearest[a]
				pull[i] = pull.get(i, Vector3.ZERO) + (points[a] - pos[i]).normalized()
		var added := 0
		for i in pull:
			var dir: Vector3 = (pull[i].normalized() + Vector3(0, 0.12, 0)).normalized()
			var next: Vector3 = pos[i] + dir * step
			var taken := false
			for k in range(pos.size() - 1, -1, -1):
				if next.distance_squared_to(pos[k]) < step * step * 0.2:
					taken = true
					break
			if not taken:
				parent.append(i)
				pos.append(next)
				added += 1
		if added == 0:
			break

	var radius := PackedFloat32Array()
	radius.resize(pos.size())
	var sum := PackedFloat32Array()
	sum.resize(pos.size())
	for i in range(pos.size() - 1, -1, -1):
		radius[i] = tip if sum[i] == 0.0 else pow(sum[i], 1.0 / 2.3)
		if parent[i] >= 0:
			sum[parent[i]] += pow(radius[i], 2.3)
	return {"pos": pos, "parent": parent, "radius": radius}

extends Node3D
## Moving traffic for the concept island's play mode: each car runs the right-hand lane of its road, turning round at
## the road's ends. Set up by concept3d.gd's _initialize.

var lines: Array = []     # [at: PackedVector2Array (8 m samples), ys: PackedFloat32Array (road surface), half width]
var cars: Array = []      # [multimesh, instance, line, s (sample index, fractional), dir +1/-1, speed m/s]
var links := {}           # Vector2i(line, 0 = start / 1 = end) -> [[other line, sample], ...] within reach of that end


func _process(dt: float) -> void:
	for c: Array in cars:
		var line: Array = lines[c[2]]
		var at: PackedVector2Array = line[0]
		var ys: PackedFloat32Array = line[1]
		var s: float = c[3] + c[4] * c[5] * dt / 8.0
		if s >= at.size() - 1.001 or s <= 0.0:
			# At a road's end: turn onto a road that meets it, else turn round.
			var opts: Array = links.get(Vector2i(c[2], 1 if s > 0.0 else 0), [])
			if opts.is_empty():
				s = clampf(s, 0.0, at.size() - 1.001)
				c[4] = -c[4]
			else:
				var o: Array = opts[randi() % opts.size()]
				var n: int = (lines[o[0]][0] as PackedVector2Array).size()
				c[2] = o[0]
				s = clampf(float(o[1]), 0.0, n - 1.001)
				c[4] = 1 if o[1] == 0 else (-1 if o[1] >= n - 1 else (1 if randf() < 0.5 else -1))
				line = lines[c[2]]
				at = line[0]
				ys = line[1]
		c[3] = s
		var i := int(s)
		var f := s - i
		var d: Vector2 = (at[i + 1] - at[i]).normalized() * c[4]
		var p: Vector2 = at[i].lerp(at[i + 1], f) - d.orthogonal() * line[2] * 0.42
		var y := lerpf(ys[i], ys[i + 1], f)
		var fwd := Vector3(d.x, (ys[i + 1] - ys[i]) / 8.0 * c[4], d.y)
		(c[0] as MultiMesh).set_instance_transform(c[1], Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), Vector3(p.x, y, p.y)))

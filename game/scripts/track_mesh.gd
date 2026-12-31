class_name TrackMesh
extends RefCounted
## Baut aus den Streckendaten die sichtbare Geometrie, in Stücken von 64 m (Culling).

static func strip(st: Dictionary, t: Track, i0: int, i1: int, prof: Callable, mat: int, glow := 0.0) -> void:
	# prof(i) -> [Punkt a, Punkt b] in (x, h)
	var v: PackedVector3Array = st[mat].v; var n: PackedVector3Array = st[mat].n; var uv: PackedVector2Array = st[mat].uv
	var uv2: PackedVector2Array = st[mat].uv2; var c: PackedColorArray = st[mat].c; var ix: PackedInt32Array = st[mat].ix
	var b := v.size()
	for q in range(i0, i1 + 1):
		var i := posmod(q, t.N); var ab: Array = prof.call(i)
		var a: Vector2 = ab[0]; var d: Vector2 = ab[1]; var tn := (d - a).normalized()
		var nn := (t.R[i] * -tn.y + t.U[i] * tn.x).normalized()
		v.append(t.point(i, a.x, a.y)); v.append(t.point(i, d.x, d.y)); n.append(nn); n.append(nn)
		uv.append(Vector2(0, q)); uv.append(Vector2(a.distance_to(d), q))
		uv2.append(Vector2(glow, 0)); uv2.append(Vector2(glow, 0))
		var col: Color = Track.ZCOL[t.ZONE[i]]; c.append(col); c.append(col)
	for q in range(i1 - i0):
		var k := b + q * 2
		ix.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
	st[mat] = {v = v, n = n, uv = uv, uv2 = uv2, c = c, ix = ix}

static func road(st: Dictionary, t: Track, i0: int, i1: int) -> void:
	var d: Dictionary = st[0]; const M := 8
	var v: PackedVector3Array = d.v; var n: PackedVector3Array = d.n; var uv: PackedVector2Array = d.uv
	var uv2: PackedVector2Array = d.uv2; var c: PackedColorArray = d.c; var ix: PackedInt32Array = d.ix
	var b := v.size()
	for q in range(i0, i1 + 1):
		var i := posmod(q, t.N); var kind := 0.0
		if t.FL[i] & Track.MAG: kind = 1.0
		if t.FL[i] & Track.LIP: kind = 2.0
		if absi(i - t.start_i) <= 2: kind = 3.0
		for m in M + 1:
			var x := (float(m) / M * 2.0 - 1.0)
			v.append(t.point(i, x * t.W[i])); n.append(t.U[i]); uv.append(Vector2(x, q)); uv2.append(Vector2(t.W[i], kind)); c.append(Track.ZCOL[t.ZONE[i]])
	for q in range(i1 - i0):
		for m in M:
			var k := b + q * (M + 1) + m
			ix.append_array([k, k + M + 1, k + 1, k + 1, k + M + 1, k + M + 2])
	st[0] = {v = v, n = n, uv = uv, uv2 = uv2, c = c, ix = ix}

static func build(t: Track, mats: Array) -> void:
	var i := 0
	while i < t.N:
		if t.FL[i] & Track.GAP: i += 1; continue
		var e := i
		while e < t.N and e < i + 64 and not (t.FL[e] & Track.GAP): e += 1
		var last := e if not (t.fl(e) & Track.GAP) else e - 1
		if last > i: _chunk(t, i, last, mats)
		i = e

static func _chunk(t: Track, i0: int, i1: int, mats: Array) -> void:
	var st := {}
	for k in 2: st[k] = {v = PackedVector3Array(), n = PackedVector3Array(), uv = PackedVector2Array(), uv2 = PackedVector2Array(), c = PackedColorArray(), ix = PackedInt32Array()}
	road(st, t, i0, i1)
	var hw := func(i): return t.W[i]
	var und := -1.6
	strip(st, t, i0, i1, func(i): return [Vector2(hw.call(i) * .55, und), Vector2(-hw.call(i) * .55, und)], 1)
	strip(st, t, i0, i1, func(i): return [Vector2(-hw.call(i) * .55, und), Vector2(-hw.call(i) - .9, -.35)], 1)
	strip(st, t, i0, i1, func(i): return [Vector2(hw.call(i) + .9, -.35), Vector2(hw.call(i) * .55, und)], 1)
	# zusammenhängende Leitplanken-Abschnitte
	var a := i0
	while a < i1:
		var op := t.fl(a) & Track.OPEN; var b := a
		while b < i1 and (t.fl(b) & Track.OPEN) == op: b += 1
		for s in [-1.0, 1.0]:
			var prof: Array
			if op: prof = [[Vector2(0, 0), Vector2(.25, .12), 0.0], [Vector2(.25, .12), Vector2(.7, .12), 1.0], [Vector2(.7, .12), Vector2(.9, -.35), 0.0]]
			else: prof = [[Vector2(0, 0), Vector2(.18, .75), 0.0], [Vector2(.18, .75), Vector2(.2, .95), 1.0], [Vector2(.2, .95), Vector2(.42, 1.3), 0.0], [Vector2(.42, 1.3), Vector2(.8, 1.3), 0.0], [Vector2(.8, 1.3), Vector2(.9, -.35), 0.0]]
			for p in prof:
				var p0: Vector2 = p[0]; var p1: Vector2 = p[1]
				if s > 0: strip(st, t, a, b, func(i): return [Vector2(hw.call(i) + p0.x, p0.y), Vector2(hw.call(i) + p1.x, p1.y)], 1, p[2])
				else: strip(st, t, a, b, func(i): return [Vector2(-hw.call(i) - p1.x, p1.y), Vector2(-hw.call(i) - p0.x, p0.y)], 1, p[2])
		a = b
	var mesh := ArrayMesh.new()
	for k in 2:
		var arr := []; arr.resize(Mesh.ARRAY_MAX); var tg := PackedFloat32Array()
		for q in range(st[k].v.size()):
			var i := posmod(int(st[k].uv[q].y), t.N)
			if k == 0: tg.append_array([t.R[i].x, t.R[i].y, t.R[i].z, -1.0])
			else: tg.append_array([t.F[i].x, t.F[i].y, t.F[i].z, 1.0])
		arr[Mesh.ARRAY_VERTEX] = st[k].v; arr[Mesh.ARRAY_NORMAL] = st[k].n; arr[Mesh.ARRAY_TEX_UV] = st[k].uv; arr[Mesh.ARRAY_TEX_UV2] = st[k].uv2
		arr[Mesh.ARRAY_COLOR] = st[k].c; arr[Mesh.ARRAY_INDEX] = st[k].ix; arr[Mesh.ARRAY_TANGENT] = tg
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); mesh.surface_set_material(k, mats[k])
	var mi := MeshInstance3D.new(); mi.mesh = mesh; t.add_child(mi)

static func ribbon(t: Track, i0: int, i1: int, x: float, w: float, h: float, mat: Material) -> MeshInstance3D:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in range(i0, i1):
		var u0 := float(q - i0) / (i1 - i0); var u1 := float(q + 1 - i0) / (i1 - i0)
		var a := t.point(q, x - w, h); var b := t.point(q, x + w, h); var c := t.point(q + 1, x - w, h); var d := t.point(q + 1, x + w, h)
		for z in [[a, 0, u0], [c, 0, u1], [b, 1, u0], [b, 1, u0], [c, 0, u1], [d, 1, u1]]: s.set_uv(Vector2(z[1], z[2])); s.add_vertex(z[0])
	var mi := MeshInstance3D.new(); mi.mesh = s.commit(); mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(mi); return mi

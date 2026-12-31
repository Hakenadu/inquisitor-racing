class_name World
extends Node3D
## Schauplatz: gotische Makropolstadt über einem Lavameer. Alles prozedural, damit die Strecke frei änderbar bleibt.

var track: Track
var race: Node
var rng := RandomNumberGenerator.new()
var noi: NoiseTexture2D
var sky_mat: ShaderMaterial
var spin: Array = []
var beams: Array = []
var glass := {}               # Lip -> Knoten
var env: Environment
const LAVA := -45.0

func tex(n: String) -> Texture2D: return load("res://textures/%s.png" % n)

func mat(n: String, scale := 1.0, em := 0.0, tri := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_texture = tex(n); m.normal_enabled = true; m.normal_texture = tex(n + "_n"); m.roughness = .6; m.metallic = .45
	m.uv1_scale = Vector3.ONE * scale
	if em > 0: m.emission_enabled = true; m.emission_texture = tex(n + "_e"); m.emission_energy_multiplier = em; m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; m.emission = Color.WHITE
	if tri: m.uv1_triplanar = true; m.uv1_world_triplanar = true
	return m

func glow_mat(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color.BLACK; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e; return m

func build() -> void:
	rng.seed = 40404; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	noi = NoiseTexture2D.new(); noi.width = 512; noi.height = 512; noi.seamless = true; noi.generate_mipmaps = true
	var fn := FastNoiseLite.new(); fn.frequency = .012; fn.fractal_octaves = 5; noi.noise = fn
	_env(); _track(); _city(); _props(); _jumps(); _fire()

func _env() -> void:
	var q: int = G.quality
	if G.players.size() >= 3 and not race.attract and q == 2: q = 1      # drei und vier Ansichten: teure Effekte sparen
	env = Environment.new(); sky_mat = ShaderMaterial.new(); sky_mat.shader = load("res://shaders/sky.gdshader"); sky_mat.set_shader_parameter("noi", noi)
	var sk := Sky.new(); sk.sky_material = sky_mat; sk.radiance_size = Sky.RADIANCE_SIZE_128; sk.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sk; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.5; env.ambient_light_sky_contribution = .75; env.ambient_light_color = Color(.42, .3, .38)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 7.0; env.tonemap_exposure = 1.12
	env.glow_enabled = true; env.glow_intensity = .75; env.glow_bloom = .04; env.glow_hdr_threshold = 1.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true; env.fog_light_color = Color(.42, .13, .06); env.fog_density = .0011; env.fog_sky_affect = 0.0; env.fog_height = -20; env.fog_height_density = .012; env.fog_aerial_perspective = .25
	if q >= 2: env.volumetric_fog_enabled = true; env.volumetric_fog_density = .0045; env.volumetric_fog_albedo = Color(.9, .75, .65); env.volumetric_fog_emission = Color(.05, .014, .006); env.volumetric_fog_length = 160; env.volumetric_fog_sky_affect = 0.0; env.volumetric_fog_anisotropy = .5
	if q >= 1: env.ssao_enabled = true; env.ssao_intensity = 2.2; env.ssao_radius = 1.4
	if q >= 2: env.ssr_enabled = true; env.ssr_max_steps = 40; env.ssr_fade_out = 3.0
	if q >= 3: env.ssil_enabled = true
	env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1, .74, .5); sun.light_energy = 1.7; sun.rotation_degrees = Vector3(-38, 148, 0); sun.shadow_enabled = q >= 1
	sun.directional_shadow_max_distance = 170; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.shadow_blur = 1.4; sun.light_volumetric_fog_energy = .6; add_child(sun)
	var fill := DirectionalLight3D.new(); fill.light_color = Color(.38, .45, .95); fill.light_energy = .45; fill.rotation_degrees = Vector3(-25, -40, 0); fill.light_volumetric_fog_energy = 0; add_child(fill)
	var lv := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6000, 6000); lv.mesh = pm; lv.position = Vector3(200, LAVA, 100)
	var lm := ShaderMaterial.new(); lm.shader = load("res://shaders/lava.gdshader"); lm.set_shader_parameter("noi", noi); lv.material_override = lm; lv.cast_shadow = 0; add_child(lv)

func _track() -> void:
	var r := ShaderMaterial.new(); r.shader = load("res://shaders/road.gdshader"); r.set_shader_parameter("alb", tex("road")); r.set_shader_parameter("nrm", tex("road_n")); r.set_shader_parameter("noi", noi)
	var l := ShaderMaterial.new(); l.shader = load("res://shaders/rail.gdshader"); l.set_shader_parameter("alb", tex("hull")); l.set_shader_parameter("nrm", tex("hull_n"))
	TrackMesh.build(track, [r, l])
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/boost.gdshader")
	for b in track.boosts:
		TrackMesh.ribbon(track, b.i, b.i + b.len, b.x, b.w, .06, bm)

func far_from_track(p: Vector3, r: float, top: float) -> bool:
	for i in range(0, track.N, 7):
		var q := track.P[i]
		if absf(q.x - p.x) > r + 24 or absf(q.z - p.z) > r + 24: continue
		if Vector2(q.x - p.x, q.z - p.z).length() < r + track.W[i] + 5 and top > q.y - 9: return false
	return true

# Turm aus gestuften Prismen mit Strebepfeilern und Spitzen
func _tower(seed_: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new(); g.seed = seed_
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s2 := SurfaceTool.new(); s2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.0; var r := 22.0; var n := 4 if seed_ % 3 else 8; var tiers := g.randi_range(3, 5)
	for k in tiers:
		var h := g.randf_range(34, 62) * (1.0 - k * .1)
		_prism(s, n, r, r * .96, y, h)
		_prism(s2, n, r * 1.08, r * 1.04, y + h - 2.2, 2.6)
		for a in n:                      # Strebepfeiler mit Fialen
			var an := TAU * (a + .5) / n; var c := Vector3(cos(an), 0, sin(an)) * r * (1.0 if n == 4 else 1.02)
			_prism(s2, 4, 2.6, 1.9, y, h * 1.02, c); _prism(s2, 4, 1.9, 0.0, y + h * 1.02, 11, c)
		y += h; r *= g.randf_range(.62, .8)
	_prism(s2, n, r * 1.25, 0.0, y, r * g.randf_range(4, 6.5))
	if g.randf() < .6:
		for q in 4: var an := TAU * q / 4 + .4; _prism(s2, 6, 1.6, 1.5, y - 4, 30, Vector3(cos(an), 0, sin(an)) * r * 1.2)
	s.generate_tangents(); s2.generate_tangents()
	var m := s.commit(); s2.commit(m); return m

func _prism(s: SurfaceTool, n: int, r0: float, r1: float, y: float, h: float, c := Vector3.ZERO) -> void:
	for i in n:
		var a0 := TAU * (i + .5) / n; var a1 := TAU * (i + 1.5) / n
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		var p := [c + d0 * r0 + Vector3.UP * y, c + d1 * r0 + Vector3.UP * y, c + d0 * r1 + Vector3.UP * (y + h), c + d1 * r1 + Vector3.UP * (y + h)]
		var w: float = p[0].distance_to(p[1]); var nn := (d0 + d1 + Vector3.UP * (r0 - r1) / h * 1.5).normalized(); var u := i * w
		for v in [[p[0], u, y], [p[2], u, y + h], [p[1], u + w, y], [p[1], u + w, y], [p[2], u, y + h], [p[3], u + w, y + h]]:
			s.set_normal(nn); s.set_uv(Vector2(v[1] / 30.0, -v[2] / 45.0)); s.add_vertex(v[0])
	if r1 > .1:
		for i in range(1, n - 1):
			for k in [0, i, i + 1]:
				var a: float = TAU * (k + .5) / n; s.set_normal(Vector3.UP); s.set_uv(Vector2(cos(a), sin(a)) * r1 / 30); s.add_vertex(c + Vector3(cos(a) * r1, y + h, sin(a) * r1))

func multi(mesh: Mesh, xf: Array, mats: Array, shadow := true, vis := 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; add_child(mi)
	for i in mats.size(): mesh.surface_set_material(i, mats[i])
	mi.cast_shadow = 1 if shadow else 0; mi.visibility_range_end = vis; return mi

func _city() -> void:
	var fac := [mat("facade", 1, 3.0), mat("facade2", 1, 4.0)]; var hull := mat("hull", .9)
	hull.albedo_color = Color(.8, .72, .66)
	var sets := []
	for v in 6: sets.append([])
	var step := 74.0
	for gx in range(-13, 21):
		for gz in range(-17, 21):
			var p := Vector3(gx * step + rng.randf_range(-22, 22), LAVA - 4, gz * step + rng.randf_range(-22, 22))
			var ctr := Vector2(p.x - 215, p.z - 85); var out := maxf(absf(ctr.x) / 330.0, absf(ctr.y) / 540.0)
			var sc := rng.randf_range(.45, .85) if out < 1.0 else rng.randf_range(.7, 1.25) + clampf(out - 1.2, 0, 1.5) * .5
			var ht := 250.0 * sc
			var ok := far_from_track(p, 26 * sc, p.y + ht)
			if not ok: sc = .33; ok = far_from_track(p, 26 * sc, 95 + p.y) and rng.randf() < .7
			if ok: sets[rng.randi() % 6].append(Transform3D(Basis(Vector3.UP, (rng.randi() % 4) * PI / 4).scaled(Vector3(sc, sc * rng.randf_range(.85, 1.2), sc)), p))
	for v in 6: multi(_tower(100 + v * 7), sets[v], [fac[v % 2], hull])

func arch_mesh(w: float, h: float) -> ArrayMesh:
	# Spitzbogen über der Fahrbahn: Eisen + Leuchtband innen
	var path := []
	for i in 9: path.append(Vector2(-w, -2.0 + (h * .45 + 2) * i / 8.0))
	for i in range(1, 11): var a := i / 10.0; path.append(Vector2(-w * cos(a * PI * .5) , h * .45 + h * .55 * pow(sin(a * PI * .5), .8)))
	var full := path.duplicate()
	for i in range(path.size() - 2, -1, -1): full.append(Vector2(-path[i].x, path[i].y))
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var g := SurfaceTool.new(); g.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in full.size() - 1:
		var a: Vector2 = full[i]; var b: Vector2 = full[i + 1]; var na := (a - Vector2(0, h * .3)).normalized(); var nb := (b - Vector2(0, h * .3)).normalized()
		var a2 := a + na * 1.1; var b2 := b + nb * 1.1
		for q in [[a, b, -na], [b2, a2, na]]: _quad(s, Vector3(q[0].x, q[0].y, .7), Vector3(q[1].x, q[1].y, .7), Vector3(q[0].x, q[0].y, -.7), Vector3(q[1].x, q[1].y, -.7), Vector3(q[2].x, q[2].y, 0))
		for z: float in [.7, -.7]:
			if z > 0: _quad(s, Vector3(a2.x, a2.y, z), Vector3(b2.x, b2.y, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(0, 0, 1))
			else: _quad(s, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a2.x, a2.y, z), Vector3(b2.x, b2.y, z), Vector3(0, 0, -1))
		if i > 2 and i < full.size() - 4:
			var ia := a - na * .06; var ib := b - nb * .06; _quad(g, Vector3(ia.x, ia.y, .16), Vector3(ib.x, ib.y, .16), Vector3(ia.x, ia.y, -.16), Vector3(ib.x, ib.y, -.16), Vector3(-na.x, -na.y, 0))
	s.generate_tangents(); var m := s.commit(); g.commit(m); return m

func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for v in [[a, 0, 0], [b, 1, 0], [c, 0, 1], [c, 0, 1], [b, 1, 0], [d, 1, 1]]: s.set_normal(n); s.set_uv(Vector2(v[1], v[2]) * .3); s.add_vertex(v[0])

func cog_mesh(r: float, teeth: int, th: float) -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var o := []; var n := teeth * 4
	for i in n: var rr := r * (1.0 if i % 4 < 2 else .86); var a: float = TAU * i / n; o.append(Vector2(cos(a), sin(a)) * rr)
	var inn := r * .6
	for i in n:
		var a: Vector2 = o[i]; var b: Vector2 = o[(i + 1) % n]; var ia := a.normalized() * inn; var ib := b.normalized() * inn
		_quad(s, Vector3(a.x, a.y, th), Vector3(ia.x, ia.y, th), Vector3(b.x, b.y, th), Vector3(ib.x, ib.y, th), Vector3(0, 0, 1))
		_quad(s, Vector3(ia.x, ia.y, -th), Vector3(a.x, a.y, -th), Vector3(ib.x, ib.y, -th), Vector3(b.x, b.y, -th), Vector3(0, 0, -1))
		var no := Vector3((a + b).x, (a + b).y, 0).normalized()
		_quad(s, Vector3(a.x, a.y, -th), Vector3(a.x, a.y, th), Vector3(b.x, b.y, -th), Vector3(b.x, b.y, th), no)
		_quad(s, Vector3(ia.x, ia.y, th), Vector3(ia.x, ia.y, -th), Vector3(ib.x, ib.y, th), Vector3(ib.x, ib.y, -th), -no)
	for k in 6:
		var an := TAU * k / 6; var d := Vector2(cos(an), sin(an)); var pp := Vector2(-d.y, d.x) * r * .06; var e := d * inn * 1.02
		for z in [th * .7, -th * .7]:
			var q := [Vector3(pp.x, pp.y, z), Vector3(-pp.x, -pp.y, z), Vector3(e.x + pp.x, e.y + pp.y, z), Vector3(e.x - pp.x, e.y - pp.y, z)]
			if z > 0: _quad(s, q[0], q[1], q[2], q[3], Vector3(0, 0, 1))
			else: _quad(s, q[1], q[0], q[3], q[2], Vector3(0, 0, -1))
	s.generate_tangents(); return s.commit()

func _props() -> void:
	var iron := mat("hull", .12, 0, true); iron.albedo_color = Color(.85, .75, .68)
	var pil := []; var arches := {}; var N := track.N
	for i in range(0, N, 44):
		var p := track.P[i]
		if track.FL[i] & (Track.FREE | Track.GAP) or track.U[i].y < .75: continue
		var clear := true
		for j in range(0, N, 5):
			var q := track.P[j]
			if q.y < p.y - 6 and Vector2(q.x - p.x, q.z - p.z).length() < 17: clear = false; break
		if clear:
			var h := p.y - LAVA - 1.2; pil.append(Transform3D(Basis(track.R[i].slide(Vector3.UP).normalized() * 1.0, Vector3.UP * h, track.R[i].slide(Vector3.UP).normalized().cross(Vector3.UP)), Vector3(p.x, LAVA, p.z)))
	var pm := SurfaceTool.new(); pm.begin(Mesh.PRIMITIVE_TRIANGLES); _prism(pm, 8, 2.6, 2.2, 0, .93); _prism(pm, 8, 2.2, 6.5, .93, .07); _prism(pm, 8, 4.6, 2.6, 0, .06); pm.generate_tangents()
	multi(pm.commit(), pil, [iron])
	# Bögen + Licht
	var iz := {}
	for i in range(0, N, 4):
		var z := track.ZONE[i]; var every := 48
		if track.FL[i] & Track.MAG: every = 16 if z == 3 else 9999
		if z == 4: every = 64
		if track.FL[i] & Track.GAP or track.fl(i + 6) & Track.GAP or track.fl(i - 40) & Track.GAP or track.FL[i] & Track.OPEN: continue
		if (i / 4) % maxi(1, every / 4) != 0: continue
		if not iz.has(z): iz[z] = []
		iz[z].append(Transform3D(track.basis_at(i) * Basis.from_scale(Vector3((track.W[i] + 1.7) / 10.0, 1, 1)), track.P[i]))
		if G.quality >= 1:
			var l := OmniLight3D.new(); l.light_color = Track.ZCOL[z]; l.light_energy = 5.5; l.omni_range = 24; l.omni_attenuation = 1.2; l.position = track.point(i, 0, 7.5)
			l.distance_fade_enabled = true; l.distance_fade_begin = 130; l.distance_fade_length = 50; l.light_volumetric_fog_energy = 1.6; add_child(l)
	for z in iz: multi(arch_mesh(10.0, 11.0), iz[z], [iron, glow_mat(Track.ZCOL[z], 5.0)])
	# Startportal mit Fensterrose
	var si := track.start_i; var sb := track.basis_at(si); var sp := track.P[si]
	multi(arch_mesh(15.0, 27.0), [Transform3D(sb, sp), Transform3D(sb, sp - track.F[si] * 5), Transform3D(sb, sp + track.F[si] * 5)], [iron, glow_mat(Color(1, .5, .1), 6)])
	_rose(sp + Vector3.UP * 17.5 - track.F[si] * 5.8, sb, 15.0, 2.2)
	var tw := []
	for x in [-24.0, 24.0]: tw.append(Transform3D(Basis.from_scale(Vector3(.36, .62, .36)), Vector3(sp.x + x, LAVA, sp.z)))
	multi(_tower(107), tw, [mat("facade2", 1, 5), mat("hull", .9)])
	_flag_banners()
	# Zahnräder
	var brass := mat("hull", 1.0); brass.albedo_color = Color(1.5, 1.05, .55); brass.metallic = .85; brass.roughness = .35
	for c in [[Vector3(20, 20, 505), 34, 0], [Vector3(20, 62, 505), 30, 1], [Vector3(-105, 30, -330), 32, 2], [Vector3(560, -5, 40), 40, 3], [Vector3(-104, 48, 180), 28, 4], [Vector3(-16, 48, 180), 28, 4]]:
		var m := MeshInstance3D.new(); var cm := cog_mesh(c[1], 18, 3.0); cm.surface_set_material(0, brass); m.mesh = cm; add_child(m); m.position = c[0]
		if c[2] < 2: m.rotation.x = PI / 2
		elif c[2] == 3: m.rotation.y = PI / 2
		spin.append([m, .25 * (1 if spin.size() % 2 else -1)])
	# Luftverkehr und Kathedralschiffe
	var sh := SurfaceTool.new(); sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bx := func(a: Vector3, b: Vector3, e: float):
		var mm := BoxMesh.new(); mm.size = b; var ar := mm.get_mesh_arrays()
		for q in ar[Mesh.ARRAY_INDEX]: sh.set_uv2(Vector2(e, 0)); sh.set_normal(ar[Mesh.ARRAY_NORMAL][q]); sh.add_vertex(ar[Mesh.ARRAY_VERTEX][q] + a)
	bx.call(Vector3.ZERO, Vector3(2.4, 1.2, 7), 0.0); bx.call(Vector3(0, 0, 3.6), Vector3(1.8, .7, .3), 1.0); bx.call(Vector3(0, .8, .8), Vector3(1.2, .8, 3), 0.0)
	var fl := []
	for i in 70: fl.append(Transform3D(Basis(Vector3.UP, [0.3, 1.9, 3.6][i % 3]), Vector3(rng.randf_range(-200, 700), rng.randf_range(95, 190), rng.randf_range(-400, 600))))
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/ship.gdshader"); var mi := multi(sh.commit(), fl, [sm], false); mi.custom_aabb = AABB(Vector3(-3000, -100, -3000), Vector3(6000, 600, 6000))
	var hullm := mat("facade2", .7, 3.0, false)
	for c in [[Vector3(-420, 330, -900), .5, 2.6], [Vector3(900, 300, 200), 1.9, 2.0], [Vector3(100, 380, 1050), 2.8, 2.4]]:
		var n := Node3D.new(); add_child(n); n.position = c[0]; n.rotation.y = c[1]; n.scale = Vector3.ONE * c[2]
		var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _prism(s, 4, 18, 14, -60, 120); _prism(s, 4, 14, 0, 60, 46); _prism(s, 6, 9, 8, -66, 8)
		for q in 5: _prism(s, 4, 3.4, 0, -44 + q * 20, 16, Vector3(0, 0, 13 - q)); 
		s.generate_tangents(); var h := MeshInstance3D.new(); h.mesh = s.commit(); h.mesh.surface_set_material(0, hullm); h.rotation = Vector3(-PI / 2, 0, 0); h.cast_shadow = 0; n.add_child(h)
		var e := MeshInstance3D.new(); var em := SphereMesh.new(); em.radius = 7; em.height = 14; e.mesh = em; e.position = Vector3(0, 0, 66); e.material_override = glow_mat(Color(1, .45, .1), 9); n.add_child(e); spin.append([n, 0.0])
	# Suchscheinwerfer
	if G.quality >= 1:
		for i in 6:
			var s := SpotLight3D.new(); s.spot_range = 260; s.spot_angle = 5; s.light_energy = 60; s.light_color = Color(1, .85, .65); s.light_volumetric_fog_energy = 6; s.position = track.point(track.start_i + i * 610, 26, 6); add_child(s); beams.append(s)

func _rose(p: Vector3, b: Basis, size: float, e: float) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(size, size); m.mesh = q; var mt := StandardMaterial3D.new(); mt.albedo_texture = tex("rose"); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.emission_enabled = true; mt.emission_texture = tex("rose"); mt.emission_energy_multiplier = e; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; m.material_override = mt; add_child(m); m.basis = b; m.position = p; return m

func _flag_banners() -> void:
	var q := PlaneMesh.new(); q.size = Vector2(7, 14); q.subdivide_depth = 14; q.subdivide_width = 4; q.orientation = PlaneMesh.FACE_Z
	var ms := []
	for d in G.DRIVERS:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/banner.gdshader"); m.set_shader_parameter("art", load("res://ui/f_%s.png" % d.id)); m.set_shader_parameter("col", d.col.darkened(.62)); ms.append(m)
	var pole := CylinderMesh.new(); pole.top_radius = .25; pole.bottom_radius = .4; pole.height = 60; var pm := mat("hull", 1); var k := 0
	for i in range(10, track.N, 62):
		if track.FL[i] & (Track.GAP | Track.MAG) or track.U[i].y < .85 or track.ZONE[i] == 4: continue
		for sd in [-1.0, 1.0]:
			var x: float = sd * (track.W[i] + 7.0); var b := track.basis_at(i); var p := track.point(i, x, 0); p.y = track.P[i].y + 9.5
			if not far_from_track(Vector3(p.x, 0, p.z), -7.0, p.y + 8): continue
			var m := MeshInstance3D.new(); m.mesh = q; m.material_override = ms[k % 5]; add_child(m); m.position = p; m.rotation.y = atan2(-track.F[i].x, -track.F[i].z) - sd * .35; m.visibility_range_end = 420
			var o := MeshInstance3D.new(); o.mesh = pole; o.material_override = pm; add_child(o); o.position = p + track.R[i].slide(Vector3.UP).normalized() * sd * 4.2 + Vector3.UP * -21.5; o.visibility_range_end = 500
			k += 1

func _jumps() -> void:
	var tm := TorusMesh.new(); tm.inner_radius = 13.4; tm.outer_radius = 14.6; tm.rings = 48; tm.ring_segments = 8
	for gi in track.gaps.size():
		var g: Array = track.gaps[gi]; var z := track.ZONE[g[0]]
		for f in [.12, .82] if gi == 1 else [.15, .38, .62, .85]:
			var i := int(lerpf(g[0], g[1], f)); var m := MeshInstance3D.new(); m.mesh = tm; m.material_override = glow_mat(Track.ZCOL[z], 3.5); m.cast_shadow = 0; add_child(m)
			m.position = track.P[i]; m.basis = track.basis_at(i) * Basis(Vector3.RIGHT, PI / 2)
			var c := MeshInstance3D.new(); var cm := cog_mesh(18.5, 24, .8); cm.surface_set_material(0, mat("hull", 1)); c.mesh = cm; add_child(c); c.position = m.position; c.basis = track.basis_at(i); spin.append([c, .6 if gi % 2 else -.6])
		if gi == 1:
			var i := int(lerpf(g[0], g[1], .47)); var r := _rose(track.P[i] + Vector3.UP * 1.0, track.basis_at(i), 30, 2.6)
			glass[i] = r

func shatter(i: int, k: Kart) -> void:
	var r: Node3D = glass[i]
	if not r.visible: return
	r.visible = false; Sfx.play_at("glass", r.position)
	var bm := PrismMesh.new(); bm.size = Vector3(.9, .9, .06); var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.emission_enabled = true; mt.emission = Color(1, .35, .06); mt.emission_energy_multiplier = 2.2; bm.material = mt
	var e := KartFx.emitter(420, 2.6, bm, 4, 26, 60, k.vel.normalized(), Vector3(0, -20, 0), [Color(1, .7, .2), Color(1, .2, .05), Color(.6, .1, .05)])
	var pm := e.process_material as ParticleProcessMaterial; pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = 11; pm.angular_velocity_min = -500; pm.angular_velocity_max = 500; pm.angle_max = 360; pm.particle_flag_rotate_y = true
	e.one_shot = true; e.explosiveness = 1; add_child(e); e.position = r.position; e.emitting = true
	var tw := create_tween(); tw.tween_interval(6); tw.tween_callback(func(): r.visible = true; e.queue_free())

func _fire() -> void:
	if G.quality < 1: return
	for i in 9:
		var j := i * track.N / 9 + 90; var sd := 1.0 if i % 2 else -1.0; var p := track.point(j, sd * 60, 0); p.y = LAVA
		var e := KartFx.emitter(46, 9, KartFx.pmat(Vector2(34, 34), 1.0, false), 9, 15, 7, Vector3.UP, Vector3(1.2, 0, .5), [Color(1, .38, .08, 0), Color(.9, .28, .06, .35), Color(.12, .08, .08, .4), Color(.05, .04, .05, 0)], .6, 1.1)
		(e.process_material as ParticleProcessMaterial).scale_curve = null; e.visibility_aabb = AABB(Vector3(-80, -20, -80), Vector3(160, 220, 160)); e.position = p; e.preprocess = 9; e.emitting = true; add_child(e)
	await get_tree().process_frame
	for k in race.humans if race.humans.size() else race.karts.slice(0, 1):
		var e := KartFx.emitter(130 / maxi(1, race.humans.size()), 3.0, KartFx.pmat(Vector2(.07, .07), 2.2), .5, 3, 180, Vector3.UP, Vector3(0, 1.2, 0), [Color(1, .5, .1, 0), Color(1, .5, .1), Color(1, .2, .05, 0)])
		var pm := e.process_material as ParticleProcessMaterial; pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(26, 14, 36); pm.turbulence_enabled = G.quality >= 2
		e.position = Vector3(0, 6, -38); e.emitting = true; k.add_child(e)

func fireworks(p: Vector3) -> void:
	for i in 14:
		var e := KartFx.emitter(160, 1.7, KartFx.pmat(Vector2(.8, .8), 5), 16, 24, 180, Vector3.UP, Vector3(0, -9, 0), [Color.WHITE, Track.ZCOL[i % 6], Color(Track.ZCOL[i % 6], 0)])
		e.one_shot = true; e.explosiveness = 1; add_child(e); e.position = p + track.F[track.start_i] * (50 + (i % 5) * 25) + Vector3(rng.randf_range(-45, 45), rng.randf_range(28, 60), 0)
		var tw := create_tween(); tw.tween_interval(i * .35); tw.tween_callback(func(): e.emitting = true; Sfx.play_at("boom", e.position)); tw.tween_interval(3); tw.tween_callback(e.queue_free)

func lightning() -> void:
	var tw := create_tween()
	for v in [1.0, .1, .8, 0.0]: tw.tween_method(func(x): sky_mat.set_shader_parameter("bolt", x), v, v * .6, .09)
	tw.tween_callback(func(): sky_mat.set_shader_parameter("bolt", 0.0))

func _process(dt: float) -> void:
	var tm: float = Time.get_ticks_msec() * .001
	for s in spin: s[0].rotate_object_local(Vector3.BACK, s[1] * dt)
	for i in beams.size(): beams[i].rotation = Vector3(1.15 + .25 * sin(tm * .5 + i), tm * .3 + i * 1.7, 0)
	for i in glass:
		for k in race.karts:
			if not k.grounded and absi(k.idx - i) < 3: shatter(i, k)

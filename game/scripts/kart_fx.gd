class_name KartFx
extends Node3D
## Funken, Düsenflammen, Lichtspuren, Schild und Scheinwerfer eines Karts.

var kart: Kart
var sparks: Array = []
var flames: Array = []
var burst: GPUParticles3D
var scr: GPUParticles3D
var dust: GPUParticles3D
var shield: MeshInstance3D
var under: OmniLight3D
var trail: ImmediateMesh
var pts: Array = [[], []]
var tmat: StandardMaterial3D
static var _soft: GradientTexture2D

static func soft() -> GradientTexture2D:
	if _soft == null:
		_soft = GradientTexture2D.new(); _soft.width = 64; _soft.height = 64; _soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(.5, .5); _soft.fill_to = Vector2(1, .5)
		var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(.35, Color(1, 1, 1, .55)); _soft.gradient = g
	return _soft

static func pmat(size: Vector2, energy := 3.0, add := true, billboard := true) -> QuadMesh:
	var q := QuadMesh.new(); q.size = size; var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true; m.albedo_texture = soft(); m.albedo_color = Color(energy, energy, energy, 1)
	if billboard: m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	m.disable_receive_shadows = true; m.proximity_fade_enabled = true; m.proximity_fade_distance = .3
	q.material = m; return q

static func ramp(cols: Array) -> GradientTexture1D:
	var g := Gradient.new(); var t := GradientTexture1D.new(); var o := PackedFloat32Array(); var c := PackedColorArray()
	for i in cols.size(): o.append(float(i) / (cols.size() - 1)); c.append(cols[i])
	g.offsets = o; g.colors = c; t.gradient = g; return t

static func emitter(n: int, life: float, mesh: Mesh, v0: float, v1: float, spread: float, dirv: Vector3, grav: Vector3, cols: Array, s0 := .5, s1 := 1.0) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = n; p.lifetime = life; p.draw_pass_1 = mesh; p.emitting = false; p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var m := ParticleProcessMaterial.new(); m.direction = dirv; m.spread = spread; m.initial_velocity_min = v0; m.initial_velocity_max = v1; m.gravity = grav
	m.scale_min = s0; m.scale_max = s1; m.color_ramp = ramp(cols); p.process_material = m
	var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, .1)); var ct := CurveTexture.new(); ct.curve = c; m.scale_curve = ct
	return p

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	for s in [-1, 1]:
		var p := emitter(36, .32, pmat(Vector2(.12, .12), 3.5), 5, 12, 28, Vector3(s * .6, .7, 1), Vector3(0, -22, 0), [Color(1, 1, 1), Color(1, 1, 1, 0)])
		p.position = Vector3(s * 1.05, .15, .75); add_child(p); sparks.append(p)
		var f := emitter(28, .16, pmat(Vector2(.5, .5), 1.1), 6, 11, 7, Vector3(0, .05, 1), Vector3.ZERO, [Color(1, .95, .7), Color(1, .45, .08, .8), Color(.8, .1, .02, 0)])
		f.position = Vector3(s * .55, .95, 1.35); f.local_coords = true; add_child(f); flames.append(f)
	burst = emitter(70, .7, pmat(Vector2(.24, .24), 2), 5, 17, 180, Vector3.UP, Vector3(0, -8, 0), [Color(1, 1, 1), Color(1, 1, 1, .6), Color(1, 1, 1, 0)])
	burst.one_shot = true; burst.explosiveness = .95; add_child(burst)
	scr = emitter(40, .4, pmat(Vector2(.1, .1), 7), 5, 14, 35, Vector3(0, .6, 1), Vector3(0, -20, 0), [Color(1, .8, .4), Color(1, .35, .05, 0)])
	scr.one_shot = true; scr.explosiveness = .7; add_child(scr)
	dust = emitter(26, .55, pmat(Vector2(1.6, 1.6), .5, false), 4, 9, 85, Vector3.UP, Vector3.ZERO, [Color(.6, .55, .5, .35), Color(.5, .45, .4, 0)])
	dust.one_shot = true; dust.explosiveness = 1; add_child(dust)
	shield = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 1.9; sm.height = 3.2; shield.mesh = sm; shield.position.y = .9
	var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/shield.gdshader"); shield.material_override = mt; shield.visible = false; shield.cast_shadow = 0; add_child(shield)
	under = OmniLight3D.new(); under.light_color = kart.col; under.omni_range = 5; under.light_energy = 1.6; under.position = Vector3(0, .5, 0); under.distance_fade_enabled = true; under.distance_fade_begin = 60; add_child(under)
	var rim := OmniLight3D.new(); rim.position = Vector3(0, 3.0, 3.4); rim.omni_range = 7.5; rim.light_energy = 2.6; rim.light_color = Color(1, .9, .82); rim.light_specular = .4; rim.light_volumetric_fog_energy = 0; rim.distance_fade_enabled = true; rim.distance_fade_begin = 50; add_child(rim)   # hebt dunkle Karts vom Hintergrund ab
	if G.quality >= 1:
		var hl := SpotLight3D.new(); hl.spot_range = 38; hl.spot_angle = 32; hl.light_energy = 5; hl.light_color = Color(1, .93, .82); hl.position = Vector3(0, 1.1, -1.6); hl.rotation_degrees.x = -7
		hl.distance_fade_enabled = true; hl.distance_fade_begin = 90; add_child(hl)
	trail = ImmediateMesh.new(); var tm := MeshInstance3D.new(); tm.mesh = trail; tm.top_level = true; tm.cast_shadow = 0; tm.extra_cull_margin = 2000
	tmat = StandardMaterial3D.new(); tmat.shading_mode = 0; tmat.transparency = 1; tmat.blend_mode = 1; tmat.vertex_color_use_as_albedo = true; tmat.cull_mode = 2; tmat.albedo_color = Color(1.5, 1.5, 1.5)
	tm.material_override = tmat; tm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(tm); tm.global_transform = Transform3D.IDENTITY

func _fire(p: GPUParticles3D, c := Color.WHITE) -> void:
	(p.process_material as ParticleProcessMaterial).color = c; p.restart(); p.emitting = true

func pop(c: Color) -> void: _fire(burst, c)
func boost_burst() -> void: _fire(burst, Color(1, .55, .15))
func land() -> void: _fire(dust); scr.position = Vector3(0, .1, 0); _fire(scr)
func scrape(side: float) -> void:
	if scr.emitting: return
	scr.position = Vector3(side * 1.1, .4, -.3); _fire(scr)

func charge_color() -> Color:
	if kart.charge > 2.3: return Color(1, .2, .9)
	if kart.charge > 1.35: return Color(1, .5, .08)
	if kart.charge > .6: return Color(.25, .6, 1)
	return Color(.8, .8, .75)

func _process(dt: float) -> void:
	if kart == null or kart.t == null: return
	var alive := kart.dead_t <= 0
	var dr := kart.drift_dir != 0 and alive
	for p in sparks:
		p.emitting = dr and kart.charge > .15
		(p.process_material as ParticleProcessMaterial).color = charge_color()
	var b := kart.boost_t > 0 and alive
	for f in flames: f.emitting = b
	shield.visible = kart.shield_t > 0 and alive
	var c := charge_color() if dr else (Color(1, .5, .1) if b else kart.col)
	under.light_color = under.light_color.lerp(c, .2); under.light_energy = lerpf(under.light_energy, 5.0 if b or dr and kart.charge > .6 else 1.6, .15)
	# Lichtspuren
	var on := (b or dr and kart.charge > .6 or not kart.grounded and kart.air_t > .15) and alive
	var gt := kart.get_global_transform_interpolated()
	trail.clear_surfaces()
	for s in 2:
		var q: Array = pts[s]
		q.push_front([gt * Vector3((s * 2 - 1) * 1.0, .35, 1.0), gt.basis.y * .13, c if on else Color(0, 0, 0), 0.0])
		for e in q: e[3] += dt
		while q.size() > 2 and (q[-1][3] > .5 or q.size() > 90): q.pop_back()
		if q.size() > 3:
			trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for e in q:
				var a: float = clampf(1.0 - e[3] / .5, 0, 1); var k: Color = e[2] * a
				trail.surface_set_color(k); trail.surface_add_vertex(e[0] - e[1] * a); trail.surface_set_color(k); trail.surface_add_vertex(e[0] + e[1] * a)
			trail.surface_end()

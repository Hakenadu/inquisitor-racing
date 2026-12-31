class_name Race
extends Node3D
## Rennleitung: Startaufstellung, Runden, Rangfolge, Gegenstände, Splitscreen.

signal quit_race
signal again

var track: Track
var world: World
var karts: Array = []
var humans: Array = []
var mines: Array = []         # {i, x, node, owner, t}
var rockets: Array = []       # {i, x, node, owner, tgt, t}
var running := false
var attract := false
var bot := false              # Test: KI steuert auch Spieler
var count := 0.0
var clock := 0.0
var cams: Array = []
var huds: Array = []
var views: Array = []
var box_nodes: Array = []
var done_n := 0
var ended := false
var ui: CanvasLayer
var last_beep := 9
var intro := 0.0
var icam: Camera3D
var slow_n := 0.0

func start(att := false) -> void:
	attract = att
	track = Track.new(); add_child(track); track.build_data()
	world = World.new(); world.track = track; world.race = self; add_child(world); world.build()
	_spawn()
	for b in track.boxes: _box(b)
	if attract:
		icam = Camera3D.new(); icam.far = 2600; add_child(icam); icam.make_current(); icam.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
		running = true
		for k in karts: k.vel = k.dir * 45; k.lap = 1
	else:
		_views(); count = 7.0; intro = 3.8

func _spawn() -> void:
	var confs: Array = []
	if not attract:
		for i in G.players.size(): confs.append([G.players[i], i, G.players[i].dev])
	var rng := RandomNumberGenerator.new(); rng.randomize()
	var nd := []
	for i in G.DRIVERS.size(): nd.append(i)
	nd.shuffle(); nd.sort_custom(func(a, b): return int(_taken(a)) < int(_taken(b)))
	var n := maxi(G.field, confs.size()); var q := 0
	while confs.size() < n:
		var d: int = nd[q % nd.size()]
		confs.append([{d = d, k = d if q < 5 else rng.randi() % 5, w = d if q < 5 else rng.randi() % 5}, -1, -9]); q += 1
	for i in confs.size():
		var slot := confs.size() - 1 - i   # Menschen starten hinten
		var k := Kart.new(); add_child(k); k.setup(self, i, confs[i][0], confs[i][1], confs[i][2])
		k.place(track.start_i - 8 - slot * 5, -3.8 if slot % 2 else 3.8); karts.append(k)
		if k.pid >= 0: humans.append(k)

func _taken(d: int) -> bool:
	for p in G.players:
		if p.d == d: return true
	return false

func _box(b: Dictionary) -> void:
	var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3.ONE * 1.5; m.mesh = bm
	var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/box.gdshader"); m.material_override = mt; m.cast_shadow = 0
	m.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m); m.position = track.point(b.i, b.x, 1.4); m.basis = track.basis_at(b.i); b.node = m

# ---------- Splitscreen ----------
func _views() -> void:
	ui = CanvasLayer.new(); add_child(ui)
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); ui.add_child(root)
	var n := humans.size()
	var rects := [[Rect2(0, 0, 1, 1)], [Rect2(0, 0, 1, .5), Rect2(0, .5, 1, .5)], [Rect2(0, 0, .5, .5), Rect2(.5, 0, .5, .5), Rect2(0, .5, .5, .5)], [Rect2(0, 0, .5, .5), Rect2(.5, 0, .5, .5), Rect2(0, .5, .5, .5), Rect2(.5, .5, .5, .5)]][n - 1] as Array
	for i in n:
		var c := SubViewportContainer.new(); c.stretch = true; root.add_child(c); var r: Rect2 = rects[i]
		c.anchor_left = r.position.x; c.anchor_top = r.position.y; c.anchor_right = r.end.x; c.anchor_bottom = r.end.y
		for s in ["left", "top", "right", "bottom"]: c.set("offset_" + s, 0)
		if n > 1:
			c.offset_left = 2 if r.position.x > 0 else 0; c.offset_top = 2 if r.position.y > 0 else 0
			c.offset_right = -2 if r.end.x < 1 else 0; c.offset_bottom = -2 if r.end.y < 1 else 0
		var v := SubViewport.new(); v.world_3d = get_viewport().find_world_3d(); v.audio_listener_enable_3d = true; v.handle_input_locally = false
		G_view.apply(v, n); c.add_child(v); views.append(v)
		var cam := ChaseCam.new(); cam.kart = humans[i]; v.add_child(cam); cam.make_current(); cams.append(cam)
		var cl := CanvasLayer.new(); v.add_child(cl)
		if G.quality >= 1:
			var cr := ColorRect.new(); cr.set_anchors_preset(Control.PRESET_FULL_RECT); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/speed.gdshader")
			sm.set_shader_parameter("amt", 0.0); sm.set_shader_parameter("taps", 10 if G.quality >= 2 else 6); cr.material = sm; cl.add_child(cr); cam.fx = sm
		var hd := Hud.new(); hd.race = self; hd.kart = humans[i]; hd.small = n > 1; hd.set_anchors_preset(Control.PRESET_FULL_RECT); cl.add_child(hd); huds.append(hd)
	if n == 3:
		var mp := Hud.MapPanel.new(); mp.race = self; mp.anchor_left = .5; mp.anchor_top = .5; mp.anchor_right = 1; mp.anchor_bottom = 1; mp.big = true; root.add_child(mp)
	get_viewport().disable_3d = true

func _exit_tree() -> void: get_viewport().disable_3d = false

# ---------- Ablauf ----------
func _physics_process(dt: float) -> void:
	if track == null: return
	if not attract and not running and not ended:
		count -= dt
		var c := int(ceil(count))
		if c != last_beep and c <= 3 and c > 0: Sfx.play("count")
		last_beep = c
		if count <= 0:
			running = true; Sfx.play("go"); Sfx.music("race")
			for k in karts:
				if k.pid < 0: k.vel = k.dir * randf_range(4, 14)
				elif k.rev > .35 and k.rev < .98: k.give_boost(1.4)
				elif k.rev >= .98: k.slow_t = .8
				k.rev = 0.0
	if running: clock += dt
	for k in karts:
		k.lap_t += dt if running else 0.0
		k.step(dt)
	_collide(dt); _boxes(dt); _hazards(dt); _ranks(dt)

func _ranks(dt: float) -> void:
	var o := karts.duplicate()
	o.sort_custom(func(a, b):
		if a.finished != b.finished: return a.finished
		if a.finished: return a.time < b.time
		return a.progress() > b.progress())
	var best := -1e9
	for h in humans: best = maxf(best, h.progress())
	for i in o.size():
		var k: Kart = o[i]
		if not k.finished: k.rank = i + 1
		if k.pid < 0:
			var base: float = [.86, .95, 1.01][G.level] * k.ai_skill
			var gap := clampf((k.progress() - best) / 260.0, -1, 1) if humans.size() else 0.0
			k.vmul = base * (1.0 - gap * (.07 if gap > 0 else .1))
		# Windschatten
		var dr := false
		if k.speed > 40 and k.grounded:
			for q in karts:
				if q == k: continue
				var ds: float = q.progress() - k.progress()
				if ds > 3 and ds < 17 and absf(q.lat - k.lat) < 1.7: dr = true; break
		k.draft_t = minf(k.draft_t + dt, 1.6) if dr else maxf(0, k.draft_t - dt * 1.5)

func order() -> Array:
	var o := karts.duplicate(); o.sort_custom(func(a, b): return a.rank < b.rank); return o

func _collide(_dt: float) -> void:
	for i in karts.size():
		for j in range(i + 1, karts.size()):
			var a: Kart = karts[i]; var b: Kart = karts[j]
			if a.dead_t > 0 or b.dead_t > 0: continue
			var d := b.pos - a.pos; var l := d.length()
			if l > 2.15 or l < .01: continue
			d /= l; var wa: float = b.st.w / (a.st.w + b.st.w); var pen := 2.15 - l
			a.pos -= d * pen * wa; b.pos += d * pen * (1 - wa)
			var rv := (a.vel - b.vel).dot(d)
			if rv > 0:
				a.vel -= d * rv * 1.25 * wa; b.vel += d * rv * 1.25 * (1 - wa)
				if a.boost_t > .1 and rv > 12 and a.st.w > b.st.w + .4: b.hit(.6)
				if rv > 3:
					a.fx.scrape(0); a.shake = maxf(a.shake, .4); b.shake = maxf(b.shake, .4)
					for k in [a, b]:
						if k.pid >= 0: Sfx.play("bump", -4); G.buzz(k.dev, .5, .4, .12)

func _boxes(dt: float) -> void:
	for b in track.boxes:
		if b.t > 0:
			b.t -= dt
			if b.t <= 0: b.node.visible = true
			continue
		for k in karts:
			if k.finished: continue
			var di := posmod(k.idx - b.i + 3, track.N)
			if di < 6 and absf(k.lat - b.x) < 1.9 and k.h < 3 and k.dead_t <= 0:
				b.t = 3.0; b.node.visible = false; k.fx.pop(Color(1, .8, .3))
				if k.item == "":
					var f := float(k.rank - 1) / maxf(1, karts.size() - 1)
					var pool := ["mine", "shield", "mine", "nitro"] if f < .2 else (["nitro", "rocket", "shield", "mine", "rocket"] if f < .6 else ["nitro", "rocket", "nitro", "bolt", "nitro"])
					k.item = pool[randi() % pool.size()]; k.roll_t = 1.0
					if k.pid >= 0: Sfx.play("item")
				break

func use_item(k: Kart, it: String) -> void:
	match it:
		"nitro": k.give_boost(2.0)
		"shield": k.shield_t = 8.0; if k.pid >= 0: Sfx.play("shield")
		"mine":
			var m := _mesh_node(true); mines.append({i = posmod(k.idx - 5, track.N), x = k.lat, node = m, owner = k, t = 0.0})
			m.position = track.point(k.idx - 5, k.lat, .6); m.basis = track.basis_at(k.idx - 5)
			if track.fl(k.idx - 5) & Track.GAP: m.queue_free(); mines.pop_back()
		"rocket":
			var n := _mesh_node(false); var tg: Kart = null
			for o in karts:
				if o.rank == k.rank - 1: tg = o
			rockets.append({i = float(k.idx + 4), x = k.lat, node = n, owner = k, tgt = tg, t = 0.0}); n.position = k.pos
			if k.pid >= 0 or tg and tg.pid >= 0: Sfx.play("rocket")
		"bolt":
			Sfx.play("bolt"); world.lightning()
			for o in karts:
				if o != k and o.rank < k.rank:
					if o.shield_t > 0: o.shield_t = 0
					else: o.slow_t = 2.6; o.drift_dir = 0; o.boost_t = 0; o.fx.pop(Color(.7, .4, 1)); G.buzz(o.dev, .8, .3, .5)

func _mesh_node(mine: bool) -> Node3D:
	var n := MeshInstance3D.new(); n.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	var m := StandardMaterial3D.new(); m.metallic = .9; m.roughness = .3; m.albedo_color = Color(.12, .1, .1); m.emission_enabled = true; m.emission = Color(1, .3, .05)
	if mine:
		var s := SphereMesh.new(); s.radius = .65; s.height = 1.3; s.radial_segments = 10; s.rings = 5; n.mesh = s; m.emission_energy_multiplier = 1.0
		for v in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0; cm.bottom_radius = .16; cm.height = .5; c.mesh = cm; c.position = v * .75
			c.quaternion = Quaternion(Vector3.UP, v) if v != Vector3.UP else Quaternion.IDENTITY; n.add_child(c)
	else:
		var c := CapsuleMesh.new(); c.radius = .28; c.height = 1.8; n.mesh = c; m.emission_energy_multiplier = 2.0
		var p := KartFx.emitter(60, .5, KartFx.pmat(Vector2(.9, .9), 2.5), 1, 3, 25, Vector3.UP, Vector3.ZERO, [Color(1, .9, .6), Color(1, .4, .05, .7), Color(.2, .1, .1, 0)]); p.emitting = true; n.add_child(p)
	var l := OmniLight3D.new(); l.light_color = Color(1, .4, .1); l.light_energy = 4; l.omni_range = 8; n.add_child(l)
	n.material_override = m; add_child(n); return n

func boom(p: Vector3) -> void:
	var e := KartFx.emitter(90, .9, KartFx.pmat(Vector2(1.7, 1.7), 3), 4, 20, 180, Vector3.UP, Vector3(0, 5, 0), [Color(1, .95, .7), Color(1, .4, .05, .9), Color(.15, .1, .1, 0)])
	e.one_shot = true; e.explosiveness = .95; add_child(e); e.global_position = p; e.emitting = true
	var l := OmniLight3D.new(); l.light_color = Color(1, .5, .15); l.light_energy = 14; l.omni_range = 28; e.add_child(l)
	var tw := create_tween(); tw.tween_property(l, "light_energy", 0.0, .5); tw.tween_interval(1.2); tw.tween_callback(e.queue_free)
	Sfx.play_at("boom", p)

func _hazards(dt: float) -> void:
	for q in range(mines.size() - 1, -1, -1):
		var m: Dictionary = mines[q]; m.t += dt
		for k in karts:
			if m.t < .5 and k == m.owner: continue
			if k.grounded and posmod(k.idx - m.i + 2, track.N) < 5 and absf(k.lat - m.x) < 1.7 and k.dead_t <= 0:
				k.hit(); boom(m.node.position); m.node.queue_free(); mines.remove_at(q); break
	for q in range(rockets.size() - 1, -1, -1):
		var r: Dictionary = rockets[q]; r.t += dt; r.i += 112.0 * dt
		var i := posmod(int(r.i), track.N); var tg: Kart = r.tgt; var dead: bool = r.t > 7
		var hh := 1.0
		if tg and posmod(tg.idx - i, track.N) < 80: r.x = move_toward(r.x, tg.lat, 22 * dt); hh = lerpf(1.0, tg.h + .8, .8)
		else: r.x = lerpf(r.x, track.L[i], 1 - exp(-3 * dt))
		var np := track.point(i, r.x, hh) + track.F[i] * fposmod(r.i, 1.0); var f: Vector3 = np - r.node.position
		r.node.position = np
		if f.length() > .05: r.node.quaternion = Quaternion(Vector3.UP, f.normalized()) if f.normalized().dot(Vector3.DOWN) < .99 else Quaternion.IDENTITY
		for k in karts:
			if k != r.owner and k.pos.distance_to(np) < 2.9 and k.dead_t <= 0: k.hit(); dead = true; break
		if dead: boom(np); r.node.queue_free(); rockets.remove_at(q)

func lap_done(k: Kart) -> void:
	if attract: return
	if k.lap > G.laps and not k.finished:
		k.finished = true; done_n += 1; k.rank = done_n; k.boost_t = 0; k.item = ""
		if k.pid >= 0:
			Sfx.play("finish"); world.fireworks(k.pos)
			if humans.all(func(x): return x.finished): _finish()
	elif k.pid >= 0 and k.lap > 1: Sfx.play("final" if k.lap == G.laps else "lap")

func _finish() -> void:
	ended = true
	for k in karts:                       # Rest hochrechnen
		if not k.finished:
			var left: float = (G.laps + 1) * track.N - k.progress(); k.time = clock + left / 50.0
	Sfx.music("menu")
	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree(): return
	var rs := load("res://scripts/results.gd").new() as Control; rs.race = self; ui.add_child(rs)

## Senkt die Renderauflösung schrittweise, wenn die Bildrate dauerhaft unter 50 fällt
func _dynres(dt: float) -> void:
	if views.is_empty() or not running or clock < 3.0 or G.args.has("test"): return
	slow_n = maxf(0, slow_n + (dt if dt > .02 else -dt))
	if slow_n > 1.2 and views[0].scaling_3d_scale > .5:
		slow_n = 0
		for v in views: v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; v.scaling_3d_scale = maxf(.5, v.scaling_3d_scale - .12)

func _process(_dt: float) -> void:
	var tm: float = Time.get_ticks_msec() * .001
	_dynres(_dt)
	for b in track.boxes: b.node.basis = track.basis_at(b.i) * Basis(Vector3(.3, 1, .2).normalized(), tm * 1.8 + b.i); b.node.position = track.point(b.i, b.x, 1.4 + sin(tm * 2 + b.x) * .15)
	if attract and karts.size():
		var c := fmod(tm, 27.0); var k: Kart = order()[0]; var shot := int(c / 9.0)
		var gt := k.get_global_transform_interpolated(); var a := tm * .35; icam.fov = 62
		var off: Vector3 = [Vector3(cos(a) * 7, 2.4, sin(a) * 7), Vector3(3.2, 1.1, -5.5), Vector3(-2, 3.4, 9)][shot]
		icam.position = gt * off; icam.look_at(gt.origin + gt.basis.y, gt.basis.y)

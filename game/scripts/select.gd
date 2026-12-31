extends Control
## Auswahl von Fahrer, Fahrzeug und Reifen für 1-4 Spieler gleichzeitig.
var fb: Font = load("res://fonts/gothic.woff2")
var fu: Font = load("res://fonts/ui.woff2")
var ps: Array = []      # {dev, d, k, w, row, ready, model, view, pop}
var t := 0.0
var bg: TextureRect
const ROWS := ["Fahrer", "Fahrzeug", "Reifen"]
const LBL := {v = "Tempo", a = "Antritt", h = "Lenkung", w = "Gewicht", d = "Drift"}

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for p in G.players: _join(p.dev, p)

func _join(dev: int, old := {}) -> void:
	if ps.size() >= 4: return
	var i := ps.size(); var n := (i + 1) % 5
	var p := {dev = dev, d = old.get("d", n), k = old.get("k", n), w = old.get("w", n), row = 0, ready = false, pop = 1.0}
	var c := SubViewportContainer.new(); c.stretch = true; c.mouse_filter = MOUSE_FILTER_IGNORE; add_child(c)
	var v := SubViewport.new(); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; c.add_child(v)
	var cam := Camera3D.new(); cam.fov = 34; v.add_child(cam); cam.position = Vector3(0, 3.0, 8.4); cam.look_at_from_position(cam.position, Vector3(0, .95, 0))
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.75, .7, .8); e.ambient_light_energy = .7; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 1.2
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; var sk := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(.6, .5, .55); pm.sky_horizon_color = Color(1, .7, .45); pm.ground_bottom_color = Color(.1, .05, .05); sk.sky_material = pm; e.sky = sk; cam.environment = e
	for q in [[Vector3(-40, 35, 0), Color(1, .9, .78), 1.8], [Vector3(-15, 200, 0), G.PCOL[i], 2.4], [Vector3(-20, -70, 0), Color(.5, .65, 1), .8]]:
		var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_color = q[1]; l.light_energy = q[2]; l.shadow_enabled = q[2] == 1.8; l.directional_shadow_max_distance = 20; v.add_child(l)
	var ds := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 2.35; cy.bottom_radius = 2.6; cy.height = .3; ds.mesh = cy; ds.position.y = -.16; var dm := StandardMaterial3D.new(); dm.albedo_texture = load("res://textures/hull.png"); dm.uv1_scale = Vector3(3, 2, 1); dm.metallic = .7; dm.roughness = .35; ds.material_override = dm; v.add_child(ds)
	var rg := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 2.38; tm.outer_radius = 2.48; rg.mesh = tm; var gm := StandardMaterial3D.new(); gm.emission_enabled = true; gm.emission = G.PCOL[i]; gm.emission_energy_multiplier = 3; rg.material_override = gm; v.add_child(rg)
	p.model = KartModel.new(); v.add_child(p.model); p.box = c; ps.append(p); _build(p)

func _build(p: Dictionary) -> void: p.model.build(G.DRIVERS[p.d].id, G.KARTS[p.k].id, G.WHEELS[p.w].id); p.pop = 1.0

func _input(e: InputEvent) -> void:
	var m := G.menu_event(e)
	if m.is_empty(): return
	var p = null
	for q in ps:
		if q.dev == m[0]: p = q
	if p == null:
		if m[1] in ["ok", "start"] and m[0] != -3: _join(m[0]); Sfx.play("ok")
		elif m[1] == "back" or m[0] == -3: _back()
		return
	match m[1]:
		"up", "down":
			if not p.ready: p.row = posmod(p.row + (1 if m[1] == "down" else -1), 3); Sfx.play("move")
		"left", "right":
			if not p.ready:
				var key: String = ["d", "k", "w"][p.row]; p[key] = posmod(p[key] + (1 if m[1] == "right" else -1), 5); _build(p); Sfx.play("move")
		"rand":
			if not p.ready: p.d = randi() % 5; p.k = randi() % 5; p.w = randi() % 5; _build(p); Sfx.play("item")
		"ok", "start":
			if not p.ready: p.ready = true; p.pop = 1.0; Sfx.play("ok")
			elif ps.all(func(x): return x.ready): _start()
		"back":
			if p.ready: p.ready = false
			else:
				p.box.queue_free(); ps.erase(p)
				if ps.is_empty() : _back()
			Sfx.play("move")

func _back() -> void: _store(); set_process_input(false); get_tree().current_scene.go("title")
func _store() -> void:
	G.players = []
	for p in ps: G.players.append({dev = p.dev, d = p.d, k = p.k, w = p.w})
func _start() -> void: _store(); Sfx.play("go"); set_process_input(false); get_tree().current_scene.go("race")

func _process(dt: float) -> void:
	t += dt; var cw := size.x / 4.0
	for i in ps.size():
		var p: Dictionary = ps[i]; p.box.position = Vector2(cw * i + 8, 150); p.box.size = Vector2(cw - 16, 440); p.pop = maxf(0, p.pop - dt * 3.5)
		p.model.rotation.y = t * .7 + PI * .8 if not p.ready else lerp_angle(p.model.rotation.y, PI - .5, dt * 6); p.model.scale = Vector3.ONE * (1 + p.pop * .13); p.model.animate(dt, 6.0 if not p.ready else 40.0); p.model.steer = sin(t * 1.5) * .5
	queue_redraw()

func ctext(f: Font, x: float, w: float, y: float, s: String, sz: int, c: Color) -> void: draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, sz, c)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(.035, .02, .03)); var tx: Texture2D = G.tx("res://textures/rose.png")
	draw_set_transform(size * .5, t * .03); draw_texture_rect(tx, Rect2(-900, -900, 1800, 1800), false, Color(.22, .16, .16)); draw_set_transform(Vector2.ZERO)
	ctext(fb, 0, size.x, 96, "Wählt eure Streiter", 84, Color(1, .78, .35)); var cw := size.x / 4.0
	for i in 4:
		var x := cw * i + 8; var w := cw - 16; var pc: Color = G.PCOL[i]
		draw_rect(Rect2(x, 130, w, 850), Color(.02, .015, .025, .8)); draw_rect(Rect2(x, 130, w, 850), Color(pc, .9 if i < ps.size() else .25), false, 3)
		if i >= ps.size():
			ctext(fb, x, w, 500, "Spieler %d" % (i + 1), 60, Color(pc, .5)); ctext(fu, x, w, 560, "A drücken zum Beitreten", 30, Color(1, 1, 1, .5 + .3 * sin(t * 3)))
			if i == ps.size(): ctext(fu, x, w, 600, "Tastatur: Leertaste oder Enter", 22, Color(1, 1, 1, .35))
			continue
		var p: Dictionary = ps[i]; draw_string(fu, Vector2(x + 18, 172), "P%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, pc)
		ctext(fu, x, w, 170, "Controller %d" % (p.dev + 1) if p.dev >= 0 else "Tastatur (%s)" % ("WASD" if p.dev == -1 else "Pfeile"), 22, Color(1, 1, 1, .5))
		var cur := [G.DRIVERS[p.d], G.KARTS[p.k], G.WHEELS[p.w]]
		for r in 3:
			var y := 640 + r * 74; var on: bool = r == p.row and not p.ready
			if on: draw_rect(Rect2(x + 10, y - 38, w - 20, 68), Color(pc, .2)); draw_rect(Rect2(x + 10, y - 38, w - 20, 68), pc, false, 2)
			draw_string(fu, Vector2(x + 22, y - 14), ROWS[r], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 1, 1, .5)); ctext(fb, x, w, y + 18, ("◄  %s  ►" if on else "%s") % cur[r].name, 36, Color.WHITE if on else Color(.82, .78, .76))
		ctext(fu, x, w, 616 - 14, cur[p.row].sub, 22, Color(1, .8, .5, .85))
		if KartModel.missing(["driver", "kart", "wheel"][p.row], cur[p.row].id): ctext(fu, x, w, 200, "3D-Modell folgt (Platzhalter)", 24, Color(1, .35, .25))
		var st := G.stats(p.d, p.k, p.w); var j := 0
		for q in LBL:
			var y := 852 + j * 24; draw_string(fu, Vector2(x + 30, y), LBL[q], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 1, .75)); draw_rect(Rect2(x + 130, y - 13, w - 165, 11), Color(1, 1, 1, .1)); draw_rect(Rect2(x + 130, y - 13, (w - 165) * st[q] / 5.0, 11), pc); j += 1
		if p.ready: draw_rect(Rect2(x, 520, w, 62), Color(pc, .85)); ctext(fb, x, w, 566, "Bereit!", 52, Color(.03, .02, .03))
	var all: bool = ps.size() > 0 and ps.all(func(x): return x.ready)
	ctext(fu, 0, size.x, 1034, "A drücken: Rennen starten!" if all else "A bereit    B zurück    Y Zufall    ▲▼ Zeile    ◄► Auswahl", 34, Color(1, .75, .3, .6 + .4 * sin(t * 6)) if all else Color(1, 1, 1, .7))

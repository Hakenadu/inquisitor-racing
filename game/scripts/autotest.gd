extends Node
## Automatische Prüfung: --test=sim (Physik ohne Bild) oder --test=shot (Bilder). Nur für die Entwicklung.
var r: Race
var o := {}
func _ready() -> void:
	var a: Dictionary = G.args; var n := int(a.get("players", "1")); G.players = []
	if a.has("laps"): G.laps = int(a.laps)
	else: G.laps = 3
	G.field = 8; G.level = int(a.get("level", "1")); G.music = false
	for i in n: G.players.append({dev = -5, d = (i + int(a.get("d", "0"))) % 5, k = (i + int(a.get("k", a.get("d", "0")))) % 5, w = (i + int(a.get("w", a.get("d", "0")))) % 5})
	if a.test == "menu": _menu(); return
	if a.test == "flow": _flow(); return
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	r = Race.new(); get_parent().add_child.call_deferred(r); await r.ready; r.bot = true; r.start(a.has("attract"))
	if a.test == "sim": _sim()
	else: _shot()
func _sim() -> void:
	r.set_physics_process(false); r.count = .01; var dt := 1.0 / 120; var log := {}; var t0 := Time.get_ticks_msec(); var where := {}; var k0 := {}
	for s in range(120 * 400):
		r._physics_process(dt)
		for k in r.karts:
			if k.falls > k0.get(k.num, 0): k0[k.num] = k.falls; where[k.safe_i / 50 * 50] = where.get(k.safe_i / 50 * 50, 0) + 1
			if is_nan(k.pos.x): print("NAN"); get_tree().quit(); return
		if r.karts.all(func(q): return q.finished): break
	for k in r.order(): print("%d %s P%d Zeit %.1f beste %.1f Spitze %.0f Stürze %d fertig %s" % [k.rank, G.DRIVERS[k.info.d].id, k.pid, k.time, k.best_lap, k.top, k.falls, k.finished])
	print("Stürze bei ", where, " Rechenzeit ", Time.get_ticks_msec() - t0, " ms"); get_tree().quit()
func _shot() -> void:
	r.set_physics_process(false); r.count = .01; var at: Array = str(G.args.get("at", "100")).split(","); var k: Kart = r.humans[0]; var dt := 1.0 / 120
	var i := 0; var guard := 0
	while i < at.size():
		var tgt := int(at[i]) ; var n := 0
		while guard < 60000:
			guard += 1; n += 1; r._physics_process(dt)
			if posmod(k.idx - tgt, r.track.N) < 6 and n > 3: break
		for q in r.karts: q.reset_physics_interpolation()
		for c in r.cams: c.init = false
		for f in int(G.args.get("frames", "14")):
			for q in 2: r._physics_process(dt)
			for q in r.karts: q.reset_physics_interpolation()
			await RenderingServer.frame_post_draw
		get_window().get_texture().get_image().save_png("%s_%s.png" % [G.args.get("out", "/tmp/shot"), at[i]]); print("shot ", at[i], " v=", k.speed, " zeit=", k.time); i += 1
	if G.args.has("results"):
		for q in r.karts: q.finished = true; q.time = 170 + q.rank * 1.7; q.best_lap = 55 + q.num * .3
		r.ended = true; var c := load("res://scripts/results.gd").new() as Control; c.race = r; c.t = 3; r.ui.add_child(c)
		for f in 3: await RenderingServer.frame_post_draw
		get_window().get_texture().get_image().save_png("/tmp/res.png")
	get_tree().quit()
func _menu() -> void:
	var m := get_parent()
	if G.args.has("title"): G.players = []; m.go("title"); 
	else: m.go("select")
	for f in int(G.args.get("frames", "25")): await RenderingServer.frame_post_draw
	get_window().get_texture().get_image().save_png(G.args.get("out", "/tmp/menu") + ".png"); get_tree().quit()

func _btn(dev: int, b: int, down := true) -> void:
	var e := InputEventJoypadButton.new(); e.device = dev; e.button_index = b; e.pressed = down; Input.parse_input_event(e)
func _press(dev: int, b: int) -> void:
	_btn(dev, b); await get_tree().create_timer(.05).timeout; _btn(dev, b, false); await get_tree().create_timer(.05).timeout
func _wait(m: Node, s: String) -> void:
	var n := 0
	while m.state != s and n < 600: n += 1; await get_tree().process_frame
	print("Zustand ", m.state, " (erwartet ", s, ")")
## Kompletter Durchlauf mit vier simulierten Controllern
func _flow() -> void:
	var m := get_parent(); G.players = []; m.go("title"); await _wait(m, "title")
	await _press(0, JOY_BUTTON_A); await _wait(m, "select"); var s: Control
	for c in m.over.get_children(): if c.has_method("_join"): s = c
	for d in 4: await _press(d, JOY_BUTTON_A)
	print("beigetreten ", s.ps.size())
	await _press(1, JOY_BUTTON_DPAD_RIGHT); await _press(1, JOY_BUTTON_DPAD_DOWN); await _press(1, JOY_BUTTON_DPAD_LEFT); await _press(2, JOY_BUTTON_DPAD_UP); await _press(2, JOY_BUTTON_DPAD_RIGHT)
	for p in s.ps: print("Gerät ", p.dev, " Fahrer ", p.d, " Kart ", p.k, " Reifen ", p.w)
	for d in 4: await _press(d, JOY_BUTTON_A)
	await _press(0, JOY_BUTTON_A); await _wait(m, "race"); r = m.cur
	print("Karts ", r.karts.size(), " Ansichten ", r.views.size())
	for d in 3: _btn(d, JOY_BUTTON_A)
	r.count = .3; await get_tree().create_timer(3.0).timeout
	for h in r.humans: print("P", h.pid + 1, " Tempo ", snappedf(h.speed, .1))
	await _press(3, JOY_BUTTON_START); var t0 := r.clock; await get_tree().create_timer(.5).timeout; print("Pause hält Uhr an: ", r.clock == t0, " pausiert ", get_tree().paused)
	await _press(3, JOY_BUTTON_A); await get_tree().create_timer(.3).timeout; print("weiter: ", r.clock > t0)
	for h in r.humans: h.lap = G.laps; h.idx = posmod(r.track.start_i - 30, r.track.N); h.place(h.idx, 0); h.lap = G.laps; h.vel = h.dir * 60
	await get_tree().create_timer(5.5).timeout; print("beendet ", r.ended, " Plätze ", r.humans.map(func(h): return [h.pid, h.rank, h.finished]))
	if G.args.has("out"): await RenderingServer.frame_post_draw; get_window().get_texture().get_image().save_png(G.args.out)
	await _press(0, JOY_BUTTON_DPAD_DOWN); await _press(0, JOY_BUTTON_A); await _wait(m, "select"); await _press(0, JOY_BUTTON_B); await get_tree().create_timer(.5).timeout; print("Ende ohne Absturz"); get_tree().quit()

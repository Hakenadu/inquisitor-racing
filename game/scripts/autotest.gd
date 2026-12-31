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
	get_tree().quit()
func _menu() -> void:
	var m := get_parent()
	if G.args.has("title"): G.players = []; m.go("title"); 
	else: m.go("select")
	for f in int(G.args.get("frames", "25")): await RenderingServer.frame_post_draw
	get_window().get_texture().get_image().save_png(G.args.get("out", "/tmp/menu") + ".png"); get_tree().quit()

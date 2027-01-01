class_name Kart
extends Node3D
## Arcade-Fahrphysik auf dem Streckenband: Haftung im Looping, freie Flüge, Drift mit Funkenstufen, Tricks, Windschatten.

var race: Node
var t: Track
var pid := -1                 # Spielernummer oder -1 = KI
var dev := -9
var num := 0
var info := {}                # {d, k, w}
var st := {}
var col := Color.WHITE

var pos := Vector3.ZERO
var vel := Vector3.ZERO
var dir := Vector3.FORWARD
var up := Vector3.UP
var idx := 0
var lap := 0                  # 0 = vor der Startlinie
var grounded := true
var air_t := 0.0
var h := 0.0
var lat := 0.0
var speed := 0.0

var steer := 0.0
var gas := 0.0
var brake := 0.0
var drift := false
var drift_was := false
var item_was := false
var back := false

var drift_dir := 0
var charge := 0.0
var boost_t := 0.0
var boost_max := 1.0
var trick_t := 0.0
var trick_ok := false
var trick_axis := Vector3.RIGHT
var spin_t := 0.0
var shield_t := 0.0
var slow_t := 0.0
var safe_i := 0
var dead_t := 0.0
var draft_t := 0.0
var item := ""
var roll_t := 0.0
var vmul := 1.0
var rank := 1
var finished := false
var time := 0.0
var lap_t := 0.0
var best_lap := 0.0
var rev := 0.0
var shake := 0.0
var flash := 0.0
var falls := 0
var top := 0.0

var model: KartModel
var fx: KartFx
var ai_off := 0.0
var ai_skill := 1.0
var ai_item := 0.0
var ai_drift := false
var vis_yaw := 0.0
var vis_up := Vector3.UP
var land_v := 0.0
var eng: AudioStreamPlayer3D
var skid: AudioStreamPlayer3D
var wind: AudioStreamPlayer3D

func setup(r: Node, n: int, conf: Dictionary, player := -1, device := -9) -> void:
	race = r; t = r.track; num = n; info = conf; pid = player; dev = device
	st = G.stats(conf.d, conf.k, conf.w); col = G.DRIVERS[conf.d].col
	model = KartModel.new(); add_child(model); model.build(G.DRIVERS[conf.d].id, G.KARTS[conf.k].id, G.WHEELS[conf.w].id)
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fx = KartFx.new(); fx.kart = self; add_child(fx)
	eng = _loop("engine", 9.0 if pid >= 0 else 5.0)
	if pid >= 0: skid = _loop("skid", 6.0); wind = _loop("wind", 8.0)
	ai_off = randf_range(-.55, .55); ai_skill = randf_range(.93, 1.0)

func _loop(n: String, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.stream = Sfx.get_snd(n)
	if p.stream: (p.stream as AudioStreamOggVorbis).loop = true
	p.unit_size = unit; p.max_distance = 90; p.volume_db = -60; p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED; add_child(p); p.autoplay = true; p.play(randf()); return p

func _sound(dt: float) -> void:
	var on: bool = dead_t <= 0 and race.ended == false
	var rpm := .55 + speed / 62.0 + (.25 if boost_t > 0 else 0.0) + (.12 if not grounded else 0.0) + rev * .5
	eng.pitch_scale = lerpf(eng.pitch_scale, rpm + num * .015, 1 - exp(-9 * dt)); eng.volume_db = lerpf(eng.volume_db, (-13.0 if pid >= 0 else -15.0) if on else -60.0, .12)
	if skid: skid.volume_db = lerpf(skid.volume_db, -14.0 if drift_dir != 0 and on else -60.0, .2); skid.pitch_scale = .85 + charge * .12
	if wind: wind.volume_db = lerpf(wind.volume_db, linear_to_db(clampf(speed / 75, .001, 1.2) * (.9 if not grounded else .4)) - 9, .1); wind.pitch_scale = .7 + speed / 110

func place(i: int, x: float) -> void:
	idx = posmod(i, t.N); pos = t.point(idx, x); dir = t.F[idx]; up = t.U[idx]; vis_up = up; vel = Vector3.ZERO; safe_i = idx
	_apply(); reset_physics_interpolation()

func progress() -> float: return lap * t.N + posmod(idx - t.start_i, t.N) + (pos - t.P[idx]).dot(t.F[idx])

func give_boost(sec: float) -> void:
	if sec > boost_t: boost_max = sec
	boost_t = maxf(boost_t, sec); shake = maxf(shake, .5)
	fx.boost_burst()
	if pid >= 0: Sfx.play("boost"); G.buzz(dev, .5, .6, .25)

func hit(power := 1.0) -> void:
	if shield_t > 0.0: shield_t = 0.0; fx.pop(Color(.3, .8, 1)); return
	if spin_t > 0.0 or dead_t > 0.0 or finished: return
	spin_t = 1.1 * power; drift_dir = 0; charge = 0; boost_t = 0; vel *= .4 if grounded else 1.0; shake = 1.5; fx.pop(Color(1, .5, .1))
	if pid >= 0: Sfx.play("hit"); G.buzz(dev, 1, 1, .5)

func controls(dt: float) -> void:
	if pid >= 0 and not finished:
		var c: Dictionary = G.read(dev)
		if race.bot:
			_ai(dt)
			if G.args.has("sloppy"): drift = false; item = ""; steer = clampf(signf(steer) * float(absf(steer) > .35) + sin(time * 1.7 + num) * .5, -1, 1)
			return
		steer = move_toward(steer, c.steer, dt * 9.0); gas = c.gas; brake = c.brake; drift = c.drift; back = c.back
		if c.item and not item_was: use_item()
		item_was = c.item
	else: _ai(dt)

func _ai(dt: float) -> void:
	back = false
	var v := vel.length()
	var la := int(9 + v * .42)
	var i := posmod(idx + la, t.N)
	var x := t.L[i] * .8 + ai_off * (t.W[i] - 3.0)
	if grounded:
		for o in race.karts:            # ausweichen
			if o == self: continue
			var ds: float = o.progress() - progress()
			if ds > 0 and ds < 9 and absf(o.lat - lat) < 2.4 and o.speed < speed + 1: x += 3.4 * signf(lat - o.lat + .01)
		for m in race.mines:
			var ds2 := posmod(m.i - idx, t.N)
			if ds2 < 45 and absf(m.x - lat) < 2.5: x = m.x + 4.0 * signf(lat - m.x + .01)
	var lim: float = t.W[i] - 2.4
	x = clampf(x, -lim, lim)
	var to := t.point(i, x) - pos; to -= up * to.dot(up)
	var a := -dir.signed_angle_to(to.normalized(), up)
	steer = clampf(a * 3.6, -1, 1); gas = 1.0; brake = 0.0
	if finished: gas = .75
	var k := 0.0
	for q in range(0, 40, 8): k += t.K[posmod(idx + q, t.N)] / 5.0
	if not ai_drift and grounded and absf(k) > .0085 and v > 38 and absf(steer) > .18 and signf(steer) == signf(k): ai_drift = true
	if ai_drift and (absf(k) < .005 or not grounded or charge > 2.7): ai_drift = false
	drift = ai_drift or (not grounded and air_t > .5 and air_t < .6 and num % 2 == 0)
	if item != "" and roll_t <= 0:
		ai_item += dt
		if ai_item > 2.0 + float(num % 5) * .7: ai_item = 0; use_item()

func use_item() -> void:
	if item == "" or roll_t > 0 or spin_t > 0 or dead_t > 0: return
	var it := item; item = ""
	race.use_item(self, it)

func step(dt: float) -> void:
	time += 0.0 if finished or not race.running else dt
	for n in ["boost_t", "spin_t", "shield_t", "slow_t", "roll_t", "flash"]: set(n, maxf(0.0, get(n) - dt))
	shake = lerpf(shake, 0, 1 - exp(-5 * dt))
	if dead_t > 0.0:
		dead_t -= dt
		if dead_t <= 0.0: _respawn()
		return
	controls(dt)
	if not race.running:
		rev = clampf(rev + dt * 1.2, 0, 1) if gas > .5 else 0.0; vel = Vector3.ZERO; _apply(); return
	var old := idx
	idx = t.nearest(pos, idx)
	var delta := idx - old
	if delta < -t.N / 2: delta += t.N
	elif delta > t.N / 2: delta -= t.N
	var rel := posmod(old - t.start_i, t.N)
	if delta > 0 and rel + delta >= t.N: _cross(1)
	elif delta < 0 and rel + delta < 0: lap -= 1
	var fr := t.frame(idx, pos)
	var fwd: Vector3 = fr[1]; var u: Vector3 = fr[2]; var r: Vector3 = fr[3]; var w: float = fr[4]
	var rp: Vector3 = pos - fr[0]; lat = rp.dot(r); var ph := h; h = rp.dot(u)
	var flg := t.FL[idx]
	var steer_in := 0.0 if spin_t > 0 else steer
	if grounded:
		if flg & Track.GAP: _launch(fwd, r)
		elif absf(lat) > w + .7: grounded = false; air_t = 0
		elif not (flg & Track.MAG) and _crest(): grounded = false; air_t = 0
	if grounded: _ground(dt, fwd, u, r, w, flg, steer_in)
	else: _air(dt, fwd, u, r, w, flg, steer_in, ph)
	pos += vel * dt
	speed = vel.length(); top = maxf(top, speed)
	_apply()

func _crest() -> bool:
	var i2 := posmod(idx + 3, t.N); var i0 := posmod(idx - 3, t.N)
	return (t.F[i2] - t.F[i0]).dot(t.U[idx]) / 6.0 * speed * speed < -78.0

func _cross(_d: int) -> void:
	lap += 1
	if lap > 1 and not finished:
		best_lap = lap_t if best_lap == 0 else minf(best_lap, lap_t)
	lap_t = 0.0
	race.lap_done(self)

func _launch(fwd: Vector3, r: Vector3) -> void:
	var want := 60.0
	for g in t.jump_v:
		if posmod(idx - int(g), t.N) < 6: want = t.jump_v[g]
	var v := clampf(vel.dot(fwd), want * .985, want * 1.13)
	vel = fwd * v + r * vel.dot(r) * .4
	grounded = false; air_t = 0; charge = 0; drift_dir = 0; trick_t = 0; trick_ok = false
	fx.boost_burst()
	if pid >= 0: Sfx.play("jump"); G.buzz(dev, .4, .8, .3)

func _ground(dt: float, fwd: Vector3, u: Vector3, r: Vector3, w: float, flg: int, s: float) -> void:
	var sp := vel.length()
	pos -= u * h; h = 0; up = u
	var tv := vel - u * vel.dot(u)
	vel = tv.normalized() * sp if tv.length() > .1 and sp > 1 else tv
	dir = (dir - u * dir.dot(u)).normalized()
	var fs := vel.dot(dir)
	# Drift
	if drift and not drift_was and drift_dir == 0 and absf(s) > .25 and fs > 22:
		drift_dir = int(signf(s)); charge = 0
		if pid >= 0: Sfx.play("hop")
	if drift_dir != 0 and (not drift or fs < 16 or spin_t > 0):
		if spin_t <= 0:
			if charge > 2.3: give_boost(1.7)
			elif charge > 1.35: give_boost(1.05)
			elif charge > .6: give_boost(.55)
		drift_dir = 0; charge = 0
	drift_was = drift
	var hs: float = .82 + st.h * .06
	var yaw := s * lerpf(2.5, 1.12, clampf(sp / 60, 0, 1)) * hs * clampf(sp / 8, 0, 1)
	var grip := 8.5
	if drift_dir != 0:
		yaw = drift_dir * (.92 + .62 * s * drift_dir) * (.92 + st.d * .03); grip = 3.6
		charge += dt * (.72 + .38 * maxf(0, s * drift_dir)) * (.8 + st.d * .07)
	if fs < -1: yaw = -yaw
	dir = dir.rotated(u, -yaw * dt)
	# Antrieb
	var vmax: float = (54.5 + st.v * 1.5) * vmul
	var acc: float = 19.0 + st.a * 3.2
	if boost_t > 0: vmax *= 1.27; acc = 85.0
	if slow_t > 0: vmax *= .62
	if draft_t > .6: vmax *= 1.07
	fs = vel.dot(dir); var side := vel - dir * fs
	side *= exp(-grip * dt)
	if spin_t > 0: fs *= exp(-1.4 * dt)
	elif gas > .05 and brake < .5 or boost_t > 0:
		if fs < vmax: fs = minf(fs + acc * maxf(gas, float(boost_t > 0)) * (1.05 - pow(clampf(fs / vmax, 0, 1), 2.2)) * dt, vmax)
		else: fs = lerpf(fs, vmax, 1 - exp(-1.1 * dt))
	else: fs *= exp(-.55 * dt)
	if brake > .1 and spin_t <= 0 and boost_t <= 0: fs = maxf(fs - 62 * brake * dt, -14.0) if gas < .5 or fs > 25 else fs
	if drift_dir != 0: fs *= exp(-.045 * dt)
	vel = dir * fs + side
	if not (flg & Track.MAG): vel += (Vector3.DOWN - u * -u.y) * 27.0 * .3 * dt
	# Leitplanken
	if not (flg & Track.OPEN): _rail(r, fwd, w, 1.0)
	# Markierte Felder
	for b in t.boosts:
		var di := posmod(idx - b.i, t.N)
		if di < b.len and absf(lat - b.x) < b.w + .8 and boost_t < .8: give_boost(1.15)
	if not (flg & (Track.LIP | Track.OPEN)) and spin_t <= 0 and absf(lat) < w: safe_i = idx

func _rail(r: Vector3, fwd: Vector3, w: float, k: float) -> void:
	var lim := w - 1.15
	if absf(lat) <= lim: return
	var sg := signf(lat); pos -= r * (lat - sg * lim); lat = sg * lim
	var vn := vel.dot(r) * sg
	if vn > 0:
		vel -= r * sg * vn * 1.12
		if vn > 4:
			vel *= 1.0 - .16 * minf(vn / 25, 1) * k; fx.scrape(sg); shake = maxf(shake, minf(vn / 18, 1))
			if pid >= 0 and vn > 7: Sfx.play("bump", -6); G.buzz(dev, .6, .3, .12)
	var dn := dir.dot(r) * sg
	if dn > 0 and dir.dot(fwd) > 0: dir = (dir - r * sg * dn * .22).normalized()

func _air(dt: float, fwd: Vector3, u: Vector3, r: Vector3, w: float, flg: int, s: float, ph: float) -> void:
	air_t += dt
	var gdir := -u if flg & Track.MAG else Vector3.DOWN
	vel += gdir * Track.G_AIR * dt
	var over := absf(lat) < w + 12
	if over and h > -6:
		# Lenken in der Luft und sanfte Rückführung über die Landezone
		var lv := vel.dot(r)
		var want := s * 17.0
		if absf(lat) > w * .72: want -= signf(lat) * 13.0
		vel += r * (want - lv) * (1 - exp(-2.6 * dt))
	var flat := vel - u * vel.dot(u)
	if flat.length() > 3: dir = dir.slerp(flat.normalized(), 1 - exp(-3 * dt)).normalized()
	up = up.slerp(u if over else Vector3.UP, 1 - exp(-3.5 * dt)).normalized()
	dir = (dir - up * dir.dot(up)).normalized()
	if drift and not drift_was and air_t > .12 and trick_t <= 0 and over:
		trick_t = .62; trick_axis = [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT][num % 3 if pid < 0 else (0 if absf(s) > .4 else 2 if gas > .5 else 1)] * (signf(s) if s != 0 else 1.0)
		if pid >= 0: Sfx.play("trick")
	drift_was = drift
	if trick_t > 0:
		trick_t -= dt
		if trick_t <= 0: trick_ok = true
	var solid := not (flg & Track.GAP)
	if solid and not (flg & Track.OPEN) and absf(h) < 14: _rail(r, fwd, w, .3)
	if solid and absf(lat) <= w + .7 and h <= .02 and (ph > -2.6 or h > -2.6):
		var vn := -vel.dot(u); grounded = true; land_v = clampf(vn, 0, 30); shake = maxf(shake, clampf(vn / 22, 0, 1.2))
		var sp := vel.length(); pos -= u * h; h = 0
		vel = (vel - u * vel.dot(u)).normalized() * maxf(sp * .97, 20)
		if air_t > .35:
			fx.land()
			if pid >= 0: Sfx.play("land"); G.buzz(dev, .3, .9, .2)
		if trick_ok: give_boost(1.2)
		trick_ok = false; trick_t = 0; air_t = 0
	elif pos.y < -43 or h < -45 or absf(lat) > 70 or air_t > 7: die()

func die() -> void:
	falls += 1; dead_t = 1.15; vel = Vector3.ZERO; boost_t = 0; fx.pop(Color(1, .3, .05)); flash = 1.6; drift_dir = 0; charge = 0
	if pid >= 0: Sfx.play("fall"); G.buzz(dev, 1, 1, .4)

func _respawn() -> void:
	idx = safe_i; pos = t.point(idx, 0, 2.5); dir = t.F[idx]; up = t.U[idx]; vis_up = up; vel = dir * 30; grounded = false; h = 2.5; air_t = 0; spin_t = 0
	trick_t = 0; trick_ok = false; _apply(); reset_physics_interpolation()

func _apply() -> void:
	vis_up = vis_up.slerp(up, .16).normalized()
	var d := (dir - vis_up * dir.dot(vis_up)).normalized()
	global_transform = Transform3D(Basis(d.cross(vis_up), vis_up, -d), pos)

func _process(dt: float) -> void:
	if model == null: return
	_sound(dt)
	model.visible = dead_t <= 0
	var tgt := 0.0
	if drift_dir != 0: tgt = -drift_dir * (.42 + .12 * steer * drift_dir)
	vis_yaw = lerpf(vis_yaw, tgt, 1 - exp(-9 * dt))
	model.rotation = Vector3(0, vis_yaw, 0)
	if spin_t > 0: model.rotation.y += spin_t * TAU * 1.6
	model.rotation.z = lerpf(model.rotation.z, 0, .1) - steer * .05 * clampf(speed / 40, 0, 1)
	if trick_t > 0: model.basis = model.basis * Basis(trick_axis.normalized(), (1 - trick_t / .62) * TAU)
	model.position.y = .55 * sin((1 - trick_t / .62) * PI) if trick_t > 0 else 0.0
	model.steer = steer; model.lean = -vis_yaw * .3
	land_v = lerpf(land_v, 0, 1 - exp(-7 * dt))
	model.bounce = sin(Time.get_ticks_msec() * .034 + num) * .008 * clampf(speed / 30, .4, 1) - land_v * .008
	model.animate(dt, vel.dot(dir) if race.running else rev * 25)

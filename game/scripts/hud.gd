class_name Hud
extends Control
## Anzeige pro Spieler, komplett gezeichnet und mit der Fenstergröße skaliert.

var race: Race
var kart: Kart
var small := false
var fb: Font = load("res://fonts/gothic.woff2")
var fu: Font = load("res://fonts/ui.woff2")
var msg := ""
var msg_t := 0.0
var last_rank := 0
var rank_pop := 0.0
var last_lap := 0
const GOLD := Color(1, .78, .35)

func _ready() -> void: mouse_filter = MOUSE_FILTER_IGNORE

static func ftime(t: float) -> String: return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]

func say(s: String, t := 1.6) -> void: msg = s; msg_t = t

func _process(dt: float) -> void:
	msg_t = maxf(0, msg_t - dt); rank_pop = maxf(0, rank_pop - dt * 3)
	if kart.rank != last_rank: rank_pop = 1.0; last_rank = kart.rank
	if kart.lap != last_lap:
		if kart.lap == G.laps and G.laps > 1: say("LETZTE RUNDE!", 2.2)
		elif kart.lap > 1 and kart.lap < G.laps: say("Runde %d" % kart.lap)
		last_lap = kart.lap
	queue_redraw()

func txt(f: Font, p: Vector2, s: String, sz: float, c: Color, al := 0, ol := .16) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
	if al == 1: p.x -= w * .5
	elif al == 2: p.x -= w
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), int(sz * ol), Color(0, 0, 0, .8 * c.a)); draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), c)

func _draw() -> void:
	if kart == null or size.y < 80: return
	var S := size; var k := S.y / (1080.0 if not small else 640.0); k = minf(k, S.x / (1500.0 if not small else 900.0))
	var pc: Color = G.PCOL[kart.pid]
	# Rang
	var rs := 150.0 * k * (1 + rank_pop * .25)
	if not kart.finished:
		var rc: Color = [Color(1, .85, .3), Color(.85, .9, 1), Color(1, .6, .35)][kart.rank - 1] if kart.rank <= 3 else Color(.8, .75, .75)
		txt(fb, Vector2(34 * k, S.y - 34 * k), str(kart.rank), rs, rc); txt(fu, Vector2((44 + 70 * (1 + rank_pop * .25)) * k, S.y - 36 * k), "/ %d" % race.karts.size(), 38 * k, Color(1, 1, 1, .8))
	# Runde und Zeit
	txt(fb, Vector2(34 * k, 62 * k), "Runde %d/%d" % [clampi(kart.lap, 1, G.laps), G.laps], 50 * k, GOLD)
	txt(fu, Vector2(36 * k, 102 * k), ftime(kart.time), 34 * k, Color.WHITE)
	if kart.best_lap > 0: txt(fu, Vector2(36 * k, 134 * k), "Beste " + ftime(kart.best_lap), 24 * k, Color(.7, .85, 1))
	if small: txt(fu, Vector2(S.x - 26 * k, 40 * k), "P%d" % (kart.pid + 1), 34 * k, pc, 2)
	# Gegenstand
	var ic := Vector2(S.x * .5, 78 * k); var rr := 52.0 * k; var pts := PackedVector2Array()
	for i in 9: pts.append(ic + Vector2.from_angle(TAU * i / 8 + PI / 8) * rr)
	draw_colored_polygon(pts.slice(0, 8), Color(.03, .02, .04, .6)); draw_polyline(pts, GOLD if kart.item != "" else Color(.6, .5, .4, .7), 4 * k, true)
	if kart.item != "":
		var id: String = kart.item if kart.roll_t <= 0 else G.ITEMS.keys()[int(Time.get_ticks_msec() / 70) % 5]
		_icon(id, ic, rr * .62)
		if kart.roll_t <= 0: txt(fu, ic + Vector2(0, rr + 28 * k), G.ITEMS[id][0], 26 * k, G.ITEMS[id][2], 1)
	# Tacho
	var tc := Vector2(S.x - 150 * k, S.y - 118 * k); var tr := 92 * k; var v := kart.speed / 78.0
	draw_arc(tc, tr, PI * .78, PI * 2.22, 48, Color(0, 0, 0, .5), 16 * k, true)
	draw_arc(tc, tr, PI * .78, PI * .78 + PI * 1.44 * clampf(v, 0.01, 1), 48, Color(1, .8, .3).lerp(Color(1, .2, .05), clampf(v * 1.2 - .3, 0, 1)), 12 * k, true)
	txt(fu, tc + Vector2(0, 18 * k), str(int(kart.speed * 6.2)), 64 * k, Color.WHITE, 1); txt(fu, tc + Vector2(0, 48 * k), "km/h", 22 * k, Color(1, 1, 1, .7), 1)
	# Driftladung und Boost
	if kart.drift_dir != 0 or kart.boost_t > 0:
		var f := clampf(kart.charge / 2.3, 0, 1) if kart.drift_dir != 0 else kart.boost_t / kart.boost_max
		var c := kart.fx.charge_color() if kart.drift_dir != 0 else Color(1, .55, .1)
		draw_arc(tc, tr + 17 * k, PI * .78, PI * 2.22, 40, Color(0, 0, 0, .4), 7 * k, true); draw_arc(tc, tr + 17 * k, PI * .78, PI * .78 + PI * 1.44 * maxf(f, .01), 40, c, 7 * k, true)
	if race.humans.size() != 3 : _map(k, S)
	# Meldungen
	var mid := Vector2(S.x * .5, S.y * .34)
	if not race.running and not race.ended:
		var c := int(ceil(race.count))
		if c > 0 and c <= 3:
			var fr: float = 1.0 - (race.count - floorf(race.count)); txt(fb, mid + Vector2(0, 60 * k), str(c), (260 - 90 * minf(fr * 2, 1)) * k, [Color(1, .3, .1), Color(1, .6, .1), Color(1, .85, .2)][c - 1], 1)
		elif c > 3: txt(fb, mid, "Kathedralenring", 96 * k, GOLD, 1); txt(fu, mid + Vector2(0, 46 * k), "Bei „2“ Gas geben und halten = Raketenstart", 28 * k, Color.WHITE, 1)
	elif race.clock < 1.1 and race.running: txt(fb, mid + Vector2(0, 40 * k), "LOS!", 200 * k, Color(.5, 1, .3, 1.1 - race.clock), 1)
	elif kart.finished: txt(fb, mid, "Platz %d" % kart.rank, 150 * k, GOLD, 1); txt(fu, mid + Vector2(0, 54 * k), ftime(kart.time), 44 * k, Color.WHITE, 1)
	elif msg_t > 0: txt(fb, mid, msg, 92 * k, Color(1, .8, .3, minf(1, msg_t * 2)), 1)
	elif kart.vel.dot(race.track.F[kart.idx]) < -4: txt(fb, mid, "Falsche Richtung!", 80 * k, Color(1, .2, .1), 1)
	elif not kart.grounded and kart.air_t > .3 and kart.trick_t <= 0 and not kart.trick_ok and kart.dead_t <= 0: txt(fu, Vector2(S.x * .5, S.y * .82), "RB/R1: Trick!" if kart.dev >= 0 else "Driften = Trick!", 34 * k, Color(1, .9, .5), 1)
	elif kart.trick_ok: txt(fb, Vector2(S.x * .5, S.y * .8), "Trick!", 70 * k, Color(.4, 1, .9), 1)
	for r in race.rockets:
		if r.tgt == kart and int(Time.get_ticks_msec() / 120) % 2: txt(fu, Vector2(S.x * .5, S.y * .9), "▲ RAKETE ▲", 40 * k, Color(1, .15, .1), 1)

func _icon(id: String, c: Vector2, r: float) -> void:
	var col: Color = G.ITEMS[id][2]
	match id:
		"nitro":
			for q in 3: var o := Vector2((q - 1) * r * .55, 0); draw_polyline([c + o + Vector2(-r * .3, -r * .7), c + o + Vector2(r * .3, 0), c + o + Vector2(-r * .3, r * .7)], col, r * .22, true)
		"rocket": draw_colored_polygon([c + Vector2(0, -r), c + Vector2(r * .35, -r * .3), c + Vector2(r * .35, r * .5), c + Vector2(r * .7, r), c + Vector2(-r * .7, r), c + Vector2(-r * .35, r * .5), c + Vector2(-r * .35, -r * .3)], col)
		"mine":
			draw_circle(c, r * .55, col)
			for q in 8: draw_line(c, c + Vector2.from_angle(TAU * q / 8) * r, col, r * .16, true)
		"shield": draw_colored_polygon([c + Vector2(-r * .75, -r * .75), c + Vector2(0, -r), c + Vector2(r * .75, -r * .75), c + Vector2(r * .65, r * .3), c + Vector2(0, r), c + Vector2(-r * .65, r * .3)], col)
		"bolt": draw_colored_polygon([c + Vector2(r * .25, -r), c + Vector2(-r * .6, r * .15), c + Vector2(-r * .05, r * .15)], col); draw_colored_polygon([c + Vector2(-r * .25, r), c + Vector2(r * .6, -r * .15), c + Vector2(r * .05, -r * .15)], col)

func _map(k: float, S: Vector2) -> void:
	draw_map(self, race, Rect2(S.x - 215 * k, 50 * k, 180 * k, 300 * k), k)

static func draw_map(ci: CanvasItem, rc: Race, r: Rect2, k: float) -> void:
	var t := rc.track; var mn := Vector2(1e9, 1e9); var mx := -mn; var pl := PackedVector2Array()
	for i in range(0, t.N, 12): var p := Vector2(t.P[i].x, t.P[i].z); mn = mn.min(p); mx = mx.max(p); pl.append(p)
	pl.append(pl[0]); var sc := minf(r.size.x / (mx.x - mn.x), r.size.y / (mx.y - mn.y)); var o := r.get_center() - (mn + mx) * .5 * sc
	for i in pl.size(): pl[i] = o + pl[i] * sc
	ci.draw_polyline(pl, Color(0, 0, 0, .55), 11 * k, true); ci.draw_polyline(pl, Color(.95, .9, .85, .9), 4.5 * k, true)
	for q in rc.karts:
		if q.pid < 0: ci.draw_circle(o + Vector2(q.pos.x, q.pos.z) * sc, 5.5 * k, q.col.darkened(.15))
	for q in rc.humans: var p := o + Vector2(q.pos.x, q.pos.z) * sc; ci.draw_circle(p, 10 * k, Color.BLACK); ci.draw_circle(p, 8 * k, G.PCOL[q.pid])

class MapPanel extends Control:
	var race: Race
	var big := false
	var fu: Font = load("res://fonts/ui.woff2")
	func _process(_d: float) -> void: queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(.03, .02, .03)); var k := size.y / 540.0
		Hud.draw_map(self, race, Rect2(size.x * .52, 40 * k, size.x * .42, size.y - 80 * k), k * 1.3)
		var o := race.order()
		for i in o.size():
			var q: Kart = o[i]; var c: Color = G.PCOL[q.pid] if q.pid >= 0 else Color(.8, .77, .75)
			draw_string(fu, Vector2(40 * k, (70 + i * 54) * k), "%d   %s" % [i + 1, ("P%d  " % (q.pid + 1) if q.pid >= 0 else "") + G.DRIVERS[q.info.d].name], HORIZONTAL_ALIGNMENT_LEFT, -1, int(32 * k), c)

extends Control
## Ergebnistafel nach dem Rennen.
var race: Race
var fb: Font = load("res://fonts/gothic.woff2")
var fu: Font = load("res://fonts/ui.woff2")
var t := 0.0
var sel := 0
const OPT := ["Revanche", "Fahrer wechseln", "Hauptmenü"]
func _ready() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func _process(dt: float) -> void: t += dt; queue_redraw()
func _input(e: InputEvent) -> void:
	var m := G.menu_event(e)
	if m.is_empty() or t < .6: return
	match m[1]:
		"up": sel = posmod(sel - 1, 3); Sfx.play("move")
		"down": sel = posmod(sel + 1, 3); Sfx.play("move")
		"ok", "start": Sfx.play("ok"); set_process_input(false); get_tree().current_scene.go(["race", "select", "title"][sel])
func _draw() -> void:
	var k := size.y / 1080.0; draw_rect(Rect2(Vector2.ZERO, size), Color(.02, .01, .02, .78 * minf(t * 2, 1)))
	draw_string(fb, Vector2(0, 130 * k), "Ergebnis", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(104 * k), Color(1, .78, .35))
	var o := race.karts.duplicate(); o.sort_custom(func(a, b): return a.time < b.time if a.finished == b.finished else a.finished)
	for i in o.size():
		if t < .25 + i * .09: continue
		var q: Kart = o[i]; var y := (178 + i * 80) * k; var x := size.x * .5 - 560 * k; var hum := q.pid >= 0
		draw_rect(Rect2(x, y, 1120 * k, 72 * k), Color(G.PCOL[q.pid], .28) if hum else Color(1, 1, 1, .06))
		draw_string(fb, Vector2(x + 20 * k, y + 54 * k), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(56 * k), Color(1, .8, .35))
		draw_texture_rect(G.tx("res://ui/p_%s.png" % G.DRIVERS[q.info.d].id), Rect2(x + 80 * k, y + 2 * k, 68 * k, 68 * k), false)
		draw_string(fu, Vector2(x + 170 * k, y + 48 * k), ("P%d  " % (q.pid + 1) if hum else "") + G.DRIVERS[q.info.d].name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(36 * k), Color.WHITE)
		draw_string(fu, Vector2(x + 640 * k, y + 48 * k), "Beste " + Hud.ftime(q.best_lap) if q.best_lap > 0 else "", HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * k), Color(.7, .85, 1))
		draw_string(fu, Vector2(x + 900 * k, y + 48 * k), Hud.ftime(q.time), HORIZONTAL_ALIGNMENT_RIGHT, 200 * k, int(36 * k), Color.WHITE)
	for i in 3: draw_string(fb, Vector2(0, (890 + i * 62) * k), ("» %s «" if i == sel else "%s") % OPT[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, int(52 * k), Color(1, .6, .15) if i == sel else Color(.75, .7, .68))

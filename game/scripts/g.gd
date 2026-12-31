extends Node
## Globale Daten: Fahrer, Fahrzeuge, Reifen, Spieler, Einstellungen.

# Werte 1..5: v = Tempo, a = Antritt, h = Lenkung, w = Gewicht, d = Drift
const DRIVERS := [
	{id = "novacorp", name = "Novacorp-Veteran", sub = "Lacht über jeden Crash", col = Color(.2, .9, 1), v = 3, a = 3, h = 3, w = 4, d = 3},
	{id = "navigator", name = "Der Navigator", sub = "Kapitän im Frottee-Ornat", col = Color(1, .5, .15), v = 3, a = 4, h = 4, w = 2, d = 3},
	{id = "thron", name = "Die Thronherrin", sub = "Regiert auch die Überholspur", col = Color(1, .12, .2), v = 5, a = 2, h = 2, w = 4, d = 3},
	{id = "hammer", name = "Die Hammerträgerin", sub = "Bremst nur für Einschläge", col = Color(1, .72, .3), v = 4, a = 2, h = 2, w = 5, d = 3},
	{id = "maschine", name = "Der Maschinenpriester", sub = "Schmiert seine Tentakel selbst", col = Color(.25, 1, .4), v = 3, a = 3, h = 5, w = 3, d = 5},
]
const KARTS := [
	{id = "novacorp", name = "Novacorp-Kart", sub = "Ausgewogenes Serienmodell", v = 3, a = 3, h = 3, w = 3, d = 3},
	{id = "navigator", name = "Kommandobrücke", sub = "Plasmaantrieb mit Ledersessel", v = 4, a = 4, h = 2, w = 3, d = 3},
	{id = "thron", name = "Rollender Thron", sub = "Endtempo mit Teppich", v = 5, a = 1, h = 3, w = 4, d = 2},
	{id = "hammer", name = "Rammbock", sub = "Schwer und rücksichtslos", v = 4, a = 2, h = 2, w = 5, d = 3},
	{id = "maschine", name = "Dampfaltar", sub = "Driftet auf Zahnrädern", v = 2, a = 4, h = 4, w = 3, d = 5},
]
const WHEELS := [
	{id = "novacorp", name = "Novacorp-Stollen", sub = "Zuverlässig", v = 3, a = 3, h = 3, w = 3, d = 3},
	{id = "navigator", name = "Plasma-Slicks", sub = "Schnell, wenig Grip", v = 5, a = 3, h = 2, w = 2, d = 3},
	{id = "thron", name = "Rosettenfelgen", sub = "Laufruhig bei Tempo", v = 4, a = 2, h = 3, w = 4, d = 3},
	{id = "hammer", name = "Belagerungsreifen", sub = "Grip und Masse", v = 2, a = 3, h = 5, w = 5, d = 2},
	{id = "maschine", name = "Zahnradräder", sub = "Drift-Spezialisten", v = 3, a = 4, h = 3, w = 2, d = 5},
]
const ITEMS := {
	nitro = ["Nitro", "»", Color(1, .55, .1)], rocket = ["Sucher", "➤", Color(1, .2, .15)], mine = ["Mine", "✹", Color(1, .8, .2)],
	shield = ["Schild", "◆", Color(.3, .8, 1)], bolt = ["Bannstrahl", "ϟ", Color(.8, .5, 1)]}
const PCOL := [Color(1, .55, .1), Color(.2, .8, 1), Color(1, .25, .45), Color(.45, 1, .35)]

var players: Array = []       # {dev, d, k, w} ; dev >= 0 Controller, -1 / -2 Tastatur
var laps := 3
var field := 8
var level := 1                # 0 leicht, 1 normal, 2 schwer
var quality := 2              # 0 niedrig, 1 mittel, 2 hoch, 3 ultra
var music := true
var rumble := true
var setup := {}
var args := {}

func _ready() -> void:
	setup = JSON.parse_string(FileAccess.get_file_as_string("res://models/setup.json"))
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		for k in ["laps", "field", "level", "quality", "music", "rumble"]: set(k, c.get_value("s", k, get(k)))
	if args.has("quality"): quality = int(args.quality)

func save() -> void:
	var c := ConfigFile.new()
	for k in ["laps", "field", "level", "quality", "music", "rumble"]: c.set_value("s", k, get(k))
	c.save("user://settings.cfg")

static func stats(d: int, k: int, w: int) -> Dictionary:
	var o := {}
	for q in ["v", "a", "h", "w", "d"]: o[q] = (DRIVERS[d][q] * .35 + KARTS[k][q] * .4 + WHEELS[w][q] * .25)
	return o

# ---------- Eingabe je Gerät ----------
const DZ := .18
static func axis(v: float) -> float:
	return 0.0 if absf(v) < DZ else signf(v) * pow((absf(v) - DZ) / (1.0 - DZ), 1.35)

func read(dev: int) -> Dictionary:
	if dev >= 0:
		var j := func(b): return Input.is_joy_button_pressed(dev, b)
		var s := axis(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X))
		if j.call(JOY_BUTTON_DPAD_LEFT): s = -1.0
		if j.call(JOY_BUTTON_DPAD_RIGHT): s = 1.0
		return {steer = s,
			gas = maxf(1.0 if j.call(JOY_BUTTON_A) else 0.0, Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT)),
			brake = maxf(1.0 if j.call(JOY_BUTTON_B) else 0.0, Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT)),
			drift = j.call(JOY_BUTTON_RIGHT_SHOULDER), item = j.call(JOY_BUTTON_X) or j.call(JOY_BUTTON_LEFT_SHOULDER), back = j.call(JOY_BUTTON_Y)}
	var k := func(c): return Input.is_physical_key_pressed(c)
	if dev == -1:
		return {steer = float(k.call(KEY_D)) - float(k.call(KEY_A)), gas = float(k.call(KEY_W)), brake = float(k.call(KEY_S)), drift = k.call(KEY_SPACE), item = k.call(KEY_E), back = k.call(KEY_Q)}
	return {steer = float(k.call(KEY_RIGHT)) - float(k.call(KEY_LEFT)), gas = float(k.call(KEY_UP)), brake = float(k.call(KEY_DOWN)), drift = k.call(KEY_SHIFT), item = k.call(KEY_ENTER), back = k.call(KEY_BACKSPACE)}

## Übersetzt ein Ereignis in [Gerät, Aktion] für Menüs
var _ax := {}
func menu_event(e: InputEvent) -> Array:
	if e is InputEventJoypadButton and e.pressed:
		var m := {JOY_BUTTON_A: "ok", JOY_BUTTON_B: "back", JOY_BUTTON_START: "start", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right", JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_Y: "rand", JOY_BUTTON_X: "opt"}
		if m.has(e.button_index): return [e.device, m[e.button_index]]
	elif e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var key := "%d_%d" % [e.device, e.axis]; var old: int = _ax.get(key, 0)
		var now := old
		if absf(e.axis_value) > .6: now = int(signf(e.axis_value))
		elif absf(e.axis_value) < .35: now = 0
		_ax[key] = now
		if now != old and now != 0:
			if e.axis == JOY_AXIS_LEFT_X: return [e.device, "right" if now > 0 else "left"]
			return [e.device, "down" if now > 0 else "up"]
	elif e is InputEventKey and e.pressed and not e.echo:
		var m := {KEY_A: [-1, "left"], KEY_D: [-1, "right"], KEY_W: [-1, "up"], KEY_S: [-1, "down"], KEY_SPACE: [-1, "ok"], KEY_Q: [-1, "back"], KEY_R: [-1, "rand"], KEY_E: [-1, "opt"],
			KEY_LEFT: [-2, "left"], KEY_RIGHT: [-2, "right"], KEY_UP: [-2, "up"], KEY_DOWN: [-2, "down"], KEY_ENTER: [-2, "ok"], KEY_BACKSPACE: [-2, "back"], KEY_ESCAPE: [-3, "start"]}
		if m.has(e.physical_keycode): return m[e.physical_keycode]
	return []

func buzz(dev: int, weak: float, strong: float, t: float) -> void:
	if rumble and dev >= 0: Input.start_joy_vibration(dev, weak, strong, t)

var _tx := {}
func tx(p: String) -> Texture2D:
	if not _tx.has(p): _tx[p] = load(p)
	return _tx[p]

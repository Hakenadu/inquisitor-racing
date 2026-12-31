class_name KartModel
extends Node3D
## Setzt Fahrer, Fahrzeug und vier Reifen frei kombinierbar zusammen.

const S := 1.55
static var cache := {}
var body: Node3D
var driver: Node3D
var wheels: Array = []        # {steer, spin, r, front, base}
var steer := 0.0
var spin_v := 0.0
var bounce := 0.0
var lean := 0.0

static func scene(kind: String, id: String) -> PackedScene:
	var p := "res://models/%s_%s.glb" % [id, kind]
	if not ResourceLoader.exists(p): p = "res://models/novacorp_%s.glb" % kind
	if not cache.has(p): cache[p] = load(p)
	return cache[p]

static func missing(kind: String, id: String) -> bool: return not ResourceLoader.exists("res://models/%s_%s.glb" % [id, kind])

static func conf(kind: String, id: String) -> Dictionary:
	var c: Dictionary = G.setup[kind]; return c.get(id, c.novacorp)

func build(d: String, k: String, w: String) -> void:
	for c in get_children(): c.queue_free()
	wheels.clear()
	var kc := conf("karts", k); var dc := conf("drivers", d); var wc := conf("wheels", w)
	var root := Node3D.new(); add_child(root); root.rotation.y = PI; root.scale = Vector3.ONE * S
	var low := 0.0
	for q in kc.wheels: low = minf(low, q[1] - q[3] * wc.s)
	root.position.y = -low * S
	body = Node3D.new(); root.add_child(body)
	var kn: Node3D = scene("kart", k).instantiate(); kn.rotation.y = deg_to_rad(kc.yaw); body.add_child(kn)
	driver = Node3D.new(); body.add_child(driver)
	driver.position = Vector3(kc.seat[0], kc.seat[1], kc.seat[2])
	var dn: Node3D = scene("driver", d).instantiate(); driver.add_child(dn)
	dn.rotation = Vector3(deg_to_rad(kc.rx), deg_to_rad(dc.yaw), 0); dn.scale = Vector3.ONE * kc.s * dc.s
	for q in kc.wheels:
		var st := Node3D.new(); root.add_child(st); st.position = Vector3(q[0], q[1], q[2])
		var sp := Node3D.new(); st.add_child(sp)
		var m: Node3D = scene("wheel", w).instantiate(); sp.add_child(m)
		m.rotation.y = (PI / 2 if q[0] > 0 else -PI / 2) + deg_to_rad(wc.yaw); m.scale = Vector3.ONE * q[3] * wc.s
		wheels.append({steer = st, spin = sp, r = q[3] * wc.s * S, front = q[2] > 0, base = q[1]})

func animate(dt: float, speed: float) -> void:
	for w in wheels:
		w.spin.rotation.x = fmod(w.spin.rotation.x + speed / w.r * dt * .6, TAU)
		if w.front: w.steer.rotation.y = lerp_angle(w.steer.rotation.y, -steer * .45, 1 - exp(-14 * dt))
	body.position.y = bounce / S
	driver.rotation.z = lerpf(driver.rotation.z, steer * .22 + lean, 1 - exp(-8 * dt))
	driver.rotation.y = lerpf(driver.rotation.y, -steer * .18, 1 - exp(-8 * dt))

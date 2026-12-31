class_name Track
extends Node3D
## Strecke als dichtes Band aus Stützpunkten (1 m Abstand). Physik, KI, Meshes und Deko lesen alle dieselben Daten.

const GAP := 1      # keine Fahrbahn (Flugphase)
const MAG := 2      # magnetische Fahrbahn: Schwerkraft zeigt zur Strecke
const OPEN := 4     # keine Leitplanken
const LIP := 8      # Absprungrampe
const FREE := 16    # Deko (Laternen/Pfeiler) hier weglassen

const G_AIR := 27.0

var P := PackedVector3Array()
var F := PackedVector3Array()
var U := PackedVector3Array()
var R := PackedVector3Array()
var W := PackedFloat32Array()   # halbe Breite
var K := PackedFloat32Array()   # Krümmung, + = rechts
var L := PackedFloat32Array()   # Ideallinie (seitlicher Versatz)
var FL := PackedInt32Array()
var ZONE := PackedInt32Array()
var jump_v := {}                # Lip-Index -> Mindesttempo
var gaps: Array = []            # [start, ende]
var N := 0
var boosts: Array = []          # {i, x, w, len}
var boxes: Array = []           # {i, x, t}
var start_i := 0

var _p := PackedVector3Array()
var _u := PackedVector3Array()
var _b := PackedFloat32Array()
var _w := PackedFloat32Array()
var _f := PackedInt32Array()
var _z := PackedInt32Array()
var _pos: Vector3
var _dir: Vector3
var _marks: Array = []
var _jumps: Array = []
var zone := 0

const ZCOL := [Color(1.0, .48, .1), Color(.15, .75, 1.0), Color(1.0, .16, .05), Color(.75, .2, 1.0), Color(.2, 1.0, .35), Color(1.0, .7, .2)]

static func ydir(yaw: float, pitch: float) -> Vector3:
	var a := deg_to_rad(yaw); var b := deg_to_rad(pitch)
	return Vector3(sin(a) * cos(b), sin(b), -cos(a) * cos(b))

func _add(p: Vector3, u: Vector3, bank: float, w: float, fl: int) -> void:
	_p.append(p); _u.append(u); _b.append(bank); _w.append(w); _f.append(fl); _z.append(zone)

static func flat_up(d: Vector3) -> Vector3:
	return (Vector3.UP - d * d.y).normalized()

func curve_to(pos: Vector3, yaw: float, pitch := 0.0, bank := 1.0, w := 9.0, fl := 0, ten := 1.0) -> void:
	var d1 := ydir(yaw, pitch)
	var dist := _pos.distance_to(pos)
	var ang := _dir.angle_to(d1)
	# Kreisbogen-Näherung für die Tangentenlänge
	var h := dist * ten
	if ang > 0.05: h = ten * 4.0 / 3.0 * tan(ang / 4.0) * dist / (2.0 * sin(ang / 2.0)) * 3.0
	var m0 := _dir * h; var m1 := d1 * h
	var n := int(dist * 5.0)
	for i in n:
		var t := float(i) / n
		var t2 := t * t; var t3 := t2 * t
		var p := _pos * (2*t3 - 3*t2 + 1) + m0 * (t3 - 2*t2 + t) + pos * (-2*t3 + 3*t2) + m1 * (t3 - t2)
		var d := (_pos * (6*t2 - 6*t) + m0 * (3*t2 - 4*t + 1) + pos * (-6*t2 + 6*t) + m1 * (3*t2 - 2*t)).normalized()
		_add(p, flat_up(d), bank, w, fl)
	_pos = pos; _dir = d1

func loop(r: float, shift: float, w := 7.5) -> void:
	# Tropfenform wie bei echten Achterbahnen: unten weit, oben eng
	var f := Vector3(_dir.x, 0, _dir.z).normalized()
	var right := f.cross(Vector3.UP)
	var kmax := 1.0 / r; var kmin := kmax * 0.42
	var a := 0.0; var x := 0.0; var y := 0.0; var ds := 0.2
	while a < TAU:
		var s := sin(a * .5); s *= s
		var sh := shift * smoothstep(0.0, 1.0, a / TAU)
		_add(_pos + f * x + Vector3.UP * y + right * sh, -f * sin(a) + Vector3.UP * cos(a), 0.0, w, MAG | FREE)
		x += cos(a) * ds; y += sin(a) * ds
		a += (kmin + (kmax - kmin) * s) * ds
	_pos += f * x + right * shift; _dir = f

func corkscrew(len: float, h: float, turns := 1.0, w := 7.0) -> void:
	var f := _dir; var up := flat_up(f); var axis := _pos + up * h
	var n := int(len * 5)
	for i in n:
		var t := float(i) / n
		var a := TAU * turns * smoothstep(0.0, 1.0, t)
		var u := up.rotated(f, a)
		_add(axis + f * len * t - u * h, u, 0.0, w, MAG | FREE)
	_pos += f * len

func jump(v: float, time: float, land_frac := .7, w := 9.0) -> void:
	# Die Mittellinie folgt der Wurfparabel, dadurch ist die Landung immer tangential
	_jumps.append([_p.size(), v])
	var vel := _dir * v; var p := _pos; var dt := 0.2 / v; var t := 0.0
	while t < time:
		var g := t < time * land_frac
		_add(p, flat_up(vel.normalized()), 0.0, w + (3.0 if t > time * .5 else 0.0), (GAP if g else 0) | FREE)
		vel.y -= G_AIR * dt; p += vel * dt; t += dt
	_pos = p; _dir = vel.normalized()

func mark(name: String, x := 0.0) -> void:
	_marks.append([name, _p.size(), x])

func layout() -> void:
	_pos = Vector3(-60, 20, -60); _dir = ydir(0, 0)
	zone = 0
	mark("start"); curve_to(Vector3(-60, 20, -210), 0, 0, 1, 11)
	mark("box"); curve_to(Vector3(-60, 20, -280), 0, 0, 1, 11)
	curve_to(Vector3(70, 34, -410), 90, 0, 1.3, 10)
	zone = 1
	mark("boost", 0); curve_to(Vector3(170, 34, -410), 90, 0, 1, 9)
	loop(17, 21)
	mark("boost", 0); curve_to(_pos + Vector3(30, 0, 0), 90, 0, 1, 8)
	loop(21, 21)
	var q := _pos
	curve_to(q + Vector3(70, 0, 0), 90, 0, 1, 9)
	zone = 2
	mark("box"); curve_to(Vector3(490, 6, -230), 180, -4, 1.2, 10)
	mark("boost", -4); curve_to(Vector3(440, 4, -110), 205, 0, 1.2, 10, OPEN)
	curve_to(Vector3(470, 4, 10), 150, 0, 1.2, 10, OPEN)
	curve_to(Vector3(490, 4, 90), 180, 0, 1.0, 9)
	mark("boost", 0); mark("boost2", 45); curve_to(Vector3(490, 32, 170), 180, 21, 1, 8)
	jump(66, 2.45)
	zone = 3
	curve_to(Vector3(490, -12, 440), 180, 0, 1, 10)
	mark("box")
	curve_to(Vector3(390, 22, 580), 270, 0, 2.6, 9, MAG)
	mark("boost", 0); curve_to(Vector3(330, 22, 580), 270, 0, 1, 8)
	corkscrew(150, 8)
	curve_to(_pos + Vector3(-50, 0, 0), 270, 0, 1, 9)
	zone = 4
	mark("boost", 3)
	var c := Vector3(20, 0, 505); var rr := 75.0; var y := 24.0
	curve_to(c + Vector3(0, y, rr), 270, 3, 1.2, 9)
	for q2 in [[Vector3(-1, 0, 0), 0], [Vector3(0, 0, -1), 90], [Vector3(1, 0, 0), 180], [Vector3(0, 0, 1), 270], [Vector3(-1, 0, 0), 0]]:
		y += 12.0
		if q2[1] == 180: mark("box")
		curve_to(c + q2[0] * rr + Vector3(0, y, 0), q2[1], 5.5, 1.5, 9)
	zone = 5
	mark("box"); curve_to(Vector3(-60, 92, 440), 0, 0, 1, 9)
	mark("boost", 0); curve_to(Vector3(-60, 36, 320), 0, -16, 1, 9)
	mark("boost2", 30); curve_to(Vector3(-60, 42, 240), 0, 20, 1, 8)
	jump(64, 2.35)
	curve_to(Vector3(-60, 20, -60), 0, 0, 1, 11)

func build_data() -> void:
	layout()
	var m := _p.size(); var cum := PackedFloat64Array(); cum.resize(m + 1); cum[0] = 0.0
	for i in m: cum[i + 1] = cum[i] + _p[i].distance_to(_p[(i + 1) % m])
	N = int(round(cum[m])); var ds := cum[m] / N
	var j := 0; var bank := PackedFloat32Array(); var src := PackedInt32Array()
	for i in N:
		var s := i * ds
		while cum[j + 1] < s: j += 1
		var t := (s - cum[j]) / maxf(cum[j + 1] - cum[j], 1e-6)
		P.append(_p[j].lerp(_p[(j + 1) % m], t)); U.append(_u[j].lerp(_u[(j + 1) % m], t))
		W.append(_w[j]); FL.append(_f[j]); ZONE.append(_z[j]); bank.append(_b[j]); src.append(j)
	for i in N: F.append((P[(i + 1) % N] - P[(i - 1 + N) % N]).normalized())
	F = _smooth_v(F, 2)
	for i in N: U[i] = (U[i] - F[i] * U[i].dot(F[i])).normalized()
	var roll := PackedFloat32Array()
	for i in N:
		var k := -F[i].cross(F[(i + 1) % N]).dot(U[i])
		K.append(k)
		roll.append(clampf(k * 38.0 * bank[i], -1.35, 1.35) if bank[i] > 0.0 else 0.0)
	K = _smooth(K, 5)
	roll = _smooth(_smooth(roll, 14), 14); W = _smooth(W, 12)
	for i in N:
		U[i] = U[i].rotated(F[i], roll[i])
		R.append(F[i].cross(U[i]).normalized()); U[i] = R[i].cross(F[i]).normalized()
	for i in N: L.append(clampf(K[i] * 420.0, -1, 1) * (W[i] - 3.5))
	L = _smooth(_smooth(L, 22), 22)
	for i in N:
		if FL[i] & GAP and not (FL[i - 1] & GAP):
			var e := i
			while FL[e % N] & GAP: e += 1
			gaps.append([i, e])
			for jj in range(i - 16, i): FL[jj] |= LIP
	for g in gaps:
		var best := 1e9
		for jm in _jumps:
			var dd: float = absf(cum[jm[0]] / ds - g[0])
			if dd < best: best = dd; jump_v[g[0]] = jm[1]
	for mk in _marks:
		var i := int(cum[mk[1]] / ds)
		match mk[0]:
			"start": start_i = (i + 60) % N
			"boost": boosts.append({i = i + 6, x = mk[2], w = 2.6, len = 9})
			"boost2": boosts.append({i = i + int(mk[2]), x = 0.0, w = 5.0, len = 9})
			"box":
				for x in [-.66, -.33, 0.0, .33, .66]: boxes.append({i = i + 12, x = x * W[i], t = 0.0})
	_p.clear(); _u.clear(); _b.clear(); _w.clear(); _f.clear(); _z.clear()

func _smooth(a: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(N); var s := 0.0
	for j in range(-r, r + 1): s += a[posmod(j, N)]
	for i in N:
		o[i] = s / (2 * r + 1)
		s += a[(i + r + 1) % N] - a[posmod(i - r, N)]
	return o

func _smooth_v(a: PackedVector3Array, r: int) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in N:
		var s := Vector3.ZERO
		for j in range(-r, r + 1): s += a[posmod(i + j, N)]
		o.append(s.normalized())
	return o

# ---------- Abfragen ----------
func wrap_i(i: int) -> int: return posmod(i, N)

func nearest(pos: Vector3, hint: int, win := 6) -> int:
	var b := hint; var bd := 1e18
	for k in range(-win, win + 1):
		var i := posmod(hint + k, N); var d := pos.distance_squared_to(P[i])
		if d < bd: bd = d; b = i
	return b

## Liefert [Position, F, U, R, Breite] interpoliert
func frame(i: int, pos: Vector3) -> Array:
	var t := clampf((pos - P[i]).dot(F[i]), -.6, .6)
	var j := posmod(i + (1 if t > 0 else -1), N); t = absf(t)
	var u := U[i].lerp(U[j], t).normalized(); var f := F[i].lerp(F[j], t).normalized()
	return [P[i].lerp(P[j], t), f, u, f.cross(u), W[i]]

func point(i: int, x := 0.0, h := 0.0) -> Vector3:
	i = posmod(i, N); return P[i] + R[i] * x + U[i] * h

func basis_at(i: int) -> Basis:
	i = posmod(i, N); return Basis(R[i], U[i], -F[i])

func fl(i: int) -> int: return FL[posmod(i, N)]

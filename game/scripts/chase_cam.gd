class_name ChaseCam
extends Camera3D
## Verfolgerkamera: folgt der Streckenneigung, zieht bei Tempo auf und wackelt bei Treffern.

var kart: Kart
var cup := Vector3.UP
var cdir := Vector3.FORWARD
var cpos := Vector3.ZERO
var ctgt := Vector3.ZERO
var fx: ShaderMaterial
var noise := FastNoiseLite.new()
var init := false
var orbit := 0.0

func _ready() -> void:
	near = .15; far = 2600; fov = 72; noise.frequency = 1.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _process(dt: float) -> void:
	if kart == null: return
	if not init: cup = kart.up; cdir = kart.dir; init = true
	var gt := kart.get_global_transform_interpolated(); var p := gt.origin
	var sp := clampf(kart.speed / 70.0, 0, 1.35)
	if kart.dead_t > 0:
		look_at(p, cup); return
	var air := not kart.grounded and kart.air_t > .1
	cup = cup.slerp(kart.up, 1 - exp(-(4.0 if air else 9.0) * dt)).normalized()
	var want := kart.dir
	if not kart.grounded and kart.speed > 5: want = (kart.dir + kart.vel.normalized() * .6).normalized()
	cdir = cdir.slerp(want, 1 - exp(-(6.5 if kart.drift_dir == 0 else 4.5) * dt)).normalized()
	var f := (cdir - cup * cdir.dot(cup) * (0.0 if air else 1.0)).normalized()
	var b := kart.boost_t > 0
	var dist := lerpf(5.0, 5.9, sp) + (1.3 if air else 0.0) + (.5 if b else 0.0)
	var hh := 2.25 + (.7 if air else 0.0)
	var sgn := -1.0 if kart.back else 1.0
	if kart.finished:
		orbit += dt * .5; f = f.rotated(cup, 2.6 + sin(orbit) * .6); dist = 6.0; hh = 1.9; sgn = 1.0
	var o := p - f * dist * sgn + cup * hh
	var l := p + f * 7.0 * sgn + cup * .9
	if kart.finished: l = p + cup * .8
	position = o
	var s := kart.shake * .22 + (sp - .95) * .05 * float(sp > .95); var tm: float = Time.get_ticks_msec() * .02
	var off := Vector3(noise.get_noise_2d(tm, 0), noise.get_noise_2d(0, tm), 0) * s
	look_at(l, cup); translate_object_local(off)
	rotate_object_local(Vector3.FORWARD, kart.steer * .035 * sp + off.x * .1)
	fov = lerpf(fov, 70 + 18 * sp + (12.0 if b else 0.0), 1 - exp(-5 * dt))
	if fx: 
		fx.set_shader_parameter("amt", lerpf(fx.get_shader_parameter("amt"), clampf((sp - .72) * .55, 0, .25) + (.5 if b else 0.0), 1 - exp(-6 * dt)))
		fx.set_shader_parameter("flash", clampf(kart.flash, 0, 1))
		fx.set_shader_parameter("zap", clampf(kart.slow_t, 0, 1))

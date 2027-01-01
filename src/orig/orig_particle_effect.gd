class_name OrigParticleEffect
extends Node3D
## Simulation und Darstellung eines Original-Effekts, übertragen aus dem rekonstruierten Engine-Quelltext
## (github.com/RellHaiser/HD2_SabreSquadron, src/game/particles.cpp: S_Particle, C_ParticleEmitter).
## Jede Teilchenart stößt einen Schwall und/oder dauerhaft aus. Ein Teilchen durchläuft seine Bewegungsphasen, wächst,
## verblasst und dreht sich auf die Endwerte jeder Phase zu, während seine Texturbilder ablaufen.
## Vektoren der Tabelle nutzen die Achsen des Originals (z nach vorn); _v() spiegelt sie wie der Missionskonverter.

const MAX_PARTICLES := 500

const SHADER := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, %s;
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
varying flat vec4 rect;
void vertex() {
	rect = INSTANCE_CUSTOM;
}
void fragment() {
	// the original's quads: texture u runs down the screen, v to the right
	vec4 t = texture(tex, vec2(mix(rect.x, rect.z, UV.y), mix(rect.y, rect.w, UV.x)));
	// texture x vertex colour x 2 (D3DTOP_MODULATE2X), computed on the stored values like Direct3D 8 did
	vec3 c = clamp(t.rgb * COLOR.rgb * 2.0, 0.0, 1.0);
	ALBEDO = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	ALPHA = t.a * COLOR.a;
}
"

static var _shaders := {}
static var _white: Texture2D = null


class Particle:
	var def: Dictionary
	var pos: Vector3
	var dir: Vector3
	var world := false
	var phase := 0
	var left := 0            ## ms Rest in der Phase, 0 = tot
	var frame := 0
	var frame_timer := -1    ## -1 = nicht animiert
	var size := 0.0
	var size_speed := 0.0    ## je ms
	var rot := 0.0
	var rot_speed := 0.0
	var alpha := 0.0
	var alpha_speed := 0.0
	var speed := 0.0         ## m/s
	var accel := 0.0
	var gravity := 0.0
	var color := Color.WHITE


class Kind:
	var def: Dictionary
	var delay := 0
	var timer := 0
	var age := 0
	var interval := 0        ## ms zwischen Teilchen, 0 = keine
	var rate := 0.0
	var repeat := 0


var particles: Array[Particle] = []
var emitting := true
var follow: Node3D = null    ## der Effekt wandert mit diesem Knoten
var _offset := Vector3.ZERO
var _kinds: Array[Kind] = []
var _mm: MultiMesh
var _ms_rest := 0.0


## def: ein Eintrag aus particles.json. frame_basis: Ausrichtung des Frames, an dem der Effekt beginnt.
func setup(def: Dictionary, tex: Texture2D, frame_basis: Basis, follow_node: Node3D = null) -> void:
	basis = frame_basis.orthonormalized()
	follow = follow_node
	if follow != null:
		_offset = follow.global_transform.affine_inverse() * global_position
	_build_mesh(tex, int(def.get("blend", 1)) == 2)
	for d: Dictionary in def.get("emitters", []):
		var k := Kind.new()
		k.def = d
		k.repeat = int(d.get("repeat", 0))
		_restart_cycle(k)
		_kinds.append(k)
	for k in _kinds:
		var lo := int(k.def.get("burst_min", 0))
		var hi := int(k.def.get("burst_max", 0))
		for i in (int(randf() * hi + lo) if lo != 0 or hi != 0 else 0):
			_emit(k.def, 0)


## Ausstoß beenden; der Knoten entfernt sich, sobald die übrigen Teilchen verschwunden sind.
func finish() -> void:
	emitting = false
	follow = null


func is_over() -> bool:
	if not particles.is_empty():
		return false
	return not emitting or _kinds.all(func(k: Kind): return k.interval <= 0 or k.delay > 0)


## Um ms Millisekunden weiterrechnen (auch von den Tests genutzt).
func step(ms: int) -> void:
	if follow != null:
		if is_instance_valid(follow) and follow.is_inside_tree():
			global_position = follow.global_transform * _offset
			basis = follow.global_transform.basis.orthonormalized()
		else:
			follow = null
	for p in particles:
		_tick(p, ms)
		if p.left == 0:
			p.phase += 1
			_start_phase(p)
	if emitting:
		_emit_continuous(ms)
	_draw()
	particles = particles.filter(func(p: Particle): return p.left != 0)


func _process(delta: float) -> void:
	_ms_rest += delta * 1000.0
	var ms := int(_ms_rest)
	if ms <= 0:
		return
	_ms_rest -= ms
	step(ms)
	if is_over():
		queue_free()


static func _v(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), -float(a[2])) if a is Array and a.size() == 3 else Vector3.ZERO


static func _vary(base: float, variance: float) -> float:
	return base + (randf() - 0.5) * 2.0 * variance


static func _vary3(base: Vector3, variance: Vector3) -> Vector3:
	return Vector3(_vary(base.x, variance.x), _vary(base.y, variance.y), _vary(base.z, variance.z))


func _restart_cycle(k: Kind) -> void:
	k.rate = float(k.def.get("rate", 0))
	k.interval = int(1000.0 / k.rate) if k.rate != 0.0 else 0
	k.age = 0
	k.timer = 0


func _emit(d: Dictionary, age_ms: int) -> void:
	var p := Particle.new()
	p.def = d
	p.world = bool(d.get("world", false))
	p.pos = _vary3(_v(d.get("pos", [])), _v(d.get("pos_var", [])))
	if p.world:
		p.pos += global_position
	p.frame_timer = int(d.get("frame_time", 100)) if (d.get("frames", []) as Array).size() > 1 else -1
	p.rot = _vary(float(d.get("rot", 0.0)), float(d.get("rot_var", 0.0)))
	p.size = _vary(float(d.get("size", 1.0)), float(d.get("size_var", 0.0)))
	p.alpha = _vary(float(d.get("alpha", 1.0)), float(d.get("alpha_var", 0.0)))
	if not _start_phase(p):
		return
	p.speed = _vary(float(d.get("speed", 1.0)), float(d.get("speed_var", 0.0)))
	if age_ms != 0:
		_tick(p, age_ms)
	particles.append(p)


func _start_phase(p: Particle) -> bool:
	var phases: Array = p.def.get("phases", [])
	if p.phase >= phases.size():
		return false
	var f: Dictionary = phases[p.phase]
	var dir := _v(f.get("dir", []))
	if dir.length_squared() < 1e-16:
		dir = Vector3.FORWARD      # +z des Originals
	var spread := _v(f.get("dir_var", []))
	if spread.length_squared() >= 1e-16:
		dir = _vary3(dir, spread)
	if not p.world:
		dir = basis * dir
	p.dir = dir.normalized()
	p.gravity = float(f.get("gravity", 0.0)) * 0.001
	p.left = maxi(1, int(_vary(float(f.get("duration", 1000)), float(f.get("duration_var", 0)))))
	p.size_speed = (_vary(float(f.get("end_size", 1.0)), float(f.get("end_size_var", 0.0))) - p.size) / p.left
	var end_alpha := clampf(_vary(float(f.get("end_alpha", 0.0)), float(f.get("end_alpha_var", 0.0))), 0.0, 1.0)
	p.alpha_speed = (end_alpha - p.alpha) / p.left
	p.accel = _vary(float(f.get("accel", 0.0)), float(f.get("accel_var", 0.0))) * 0.001
	p.rot_speed = _vary(float(f.get("rot_speed", 0.0)), float(f.get("rot_speed_var", 0.0))) * 0.001
	var c: Array = f.get("color", [0.5, 0.5, 0.5])
	var cv: Array = f.get("color_var", [0.0, 0.0, 0.0])
	var r := randf()
	p.color = Color(float(c[0]) + float(cv[0]) * r, float(c[1]) + float(cv[1]) * r, float(c[2]) + float(cv[2]) * r)
	return true


func _tick(p: Particle, ms: int) -> void:
	p.left -= ms
	if p.left < 0:
		ms += p.left
		p.left = 0
	if p.gravity != 0.0:
		p.dir = (p.dir + Vector3.DOWN * (ms * p.gravity)).normalized()
	p.speed += ms * p.accel
	p.pos += p.dir * (p.speed * ms * 0.001)
	p.rot = fposmod(p.rot + ms * p.rot_speed, TAU)
	p.size += ms * p.size_speed
	p.alpha = clampf(p.alpha + ms * p.alpha_speed, 0.0, 1.0)
	if p.frame_timer > -1:
		p.frame_timer += ms
		if p.frame_timer > int(p.def.get("frame_time", 100)):
			p.frame_timer = 0
			p.frame += 1
			if p.frame >= (p.def["frames"] as Array).size():
				p.frame = int(p.def.get("loop_frame", 0))


func _emit_continuous(ms: int) -> void:
	if particles.size() >= MAX_PARTICLES:
		return
	for k in _kinds:
		if k.delay >= 1:
			k.delay -= ms
			if k.delay >= 1:
				continue
		if k.interval <= 0:
			continue
		k.age += ms
		var fade := int(k.def.get("fade_rate", 0))
		if fade != 0 and k.age > int(k.def.get("fade_start", 0)):
			k.rate -= fade * ms * 0.001
			k.interval = int(1000.0 / k.rate) if k.rate != 0.0 else 0
		if k.interval < 1:
			# Zyklus vorbei: nach der Pause wiederholen oder aufhören
			if k.repeat >= 2:
				k.repeat -= 1
			elif k.repeat != -1:
				continue
			k.delay = int(k.def.get("delay", 0))
			_restart_cycle(k)
		else:
			k.timer += ms
			# jedes Teilchen beginnt so alt wie die Zeit seit seinem Ausstoßpunkt
			for i in k.timer / k.interval:
				_emit(k.def, k.timer)
				k.timer -= k.interval


func _build_mesh(tex: Texture2D, additive: bool) -> void:
	var mode := "blend_add" if additive else "blend_mix"
	if not _shaders.has(mode):
		var sh := Shader.new()
		sh.code = SHADER % mode
		_shaders[mode] = sh
	if tex == null:
		if _white == null:
			var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			img.fill(Color.WHITE)
			_white = ImageTexture.create_from_image(img)
		tex = _white
	var mat := ShaderMaterial.new()
	mat.shader = _shaders[mode]
	mat.set_shader_parameter("tex", tex)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = q
	_mm.instance_count = MAX_PARTICLES
	_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.top_level = true          # Instanz-Transformationen gelten im Weltraum
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -10000.0, Vector3.ONE * 20000.0)
	add_child(mi)


## Zur Kamera gedrehte Flächen, von hinten nach vorn.
func _draw() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var face := cam.global_transform.basis.orthonormalized() if cam else Basis.IDENTITY
	var eye := cam.global_position if cam else Vector3.ZERO
	var order: Array = []
	for p in particles:
		var at := p.pos if p.world else p.pos + global_position
		order.append([(at - eye).dot(-face.z), at, p])
	order.sort_custom(func(a, b): return a[0] > b[0])
	var n := mini(order.size(), MAX_PARTICLES)
	var first := order.size() - n      # zu viele: die fernsten weglassen
	for i in n:
		var p: Particle = order[first + i][2]
		var turn := face * Basis(Vector3.BACK, p.rot)
		_mm.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3.ONE * p.size), order[first + i][1]))
		_mm.set_instance_color(i, Color(p.color, p.alpha))
		var frames: Array = p.def.get("frames", [])
		var f: Array = frames[p.frame] if p.frame < frames.size() else [0.0, 0.0, 1.0, 1.0]
		_mm.set_instance_custom_data(i, Color(float(f[0]), float(f[1]), float(f[2]), float(f[3])))
	_mm.visible_instance_count = n

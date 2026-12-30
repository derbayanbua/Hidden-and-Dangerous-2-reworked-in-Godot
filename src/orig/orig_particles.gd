class_name OrigParticles
extends RefCounted
## Original-Partikeleffekte (B-028/O-007): TABLES\effects.def → tools/fmt_particles.py → orig_cache/effects/particles.json
## (+ Texturen effects/particles/d_*.png). Index = FRM_CreateParticle/FRM_CreateIndexedParticle-Nummer = Eintrag in der
## Tabelle (Name „NN - …“, Zuordnung über Skriptverwendung belegt, docs/status/b028.md).
## Zahlenformat und Bewegung wie im rekonstruierten Original: Simulation in orig_particle_effect.gd.
## Ohne Cache: Platzhalter (Rauch/Feuer). Ein älterer Export (ohne "format": 2) zählt wie kein Cache.

static var _table: Array = []
static var _loaded := false
static var _tex := {}
static var created: Array = []      ## Diagnose/Tests: [id, kind, emitter_count]


static func table() -> Array:
	if not _loaded:
		_loaded = true
		var p := OrigLevel.cache_root() + "/effects/particles.json"
		if FileAccess.file_exists(p):
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if typeof(d) == TYPE_DICTIONARY and int(d.get("format", 1)) >= 2:
				_table = d.get("effects", [])
			else:
				push_warning("particles.json ist veraltet: pipeline/fmt_particles.py erneut ausführen")
	return _table


static func definition(id: int) -> Dictionary:
	var t := table()
	return t[id] if id >= 0 and id < t.size() else {}


static func kind_of(id: int) -> String:
	var d := definition(id)
	return String(d.get("kind", "fire" if id in [43, 53] else "smoke"))


## Dauereffekt (mindestens ein Emitter mit Ausstoßrate) – sonst endet der Effekt nach dem Stoß
static func is_continuous(id: int) -> bool:
	var d := definition(id)
	if d.is_empty():
		return true
	for e in d.get("emitters", []):
		if int(e.get("rate", 0)) > 0:
			return true
	return false


static func _texture(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var p := OrigLevel.cache_root() + "/effects/particles/" + name.get_basename() + ".png"
	var t: Texture2D = null
	if FileAccess.file_exists(p):
		var img := Image.load_from_file(p)
		if img:
			t = ImageTexture.create_from_image(img)
	_tex[name] = t
	return t


## Ausrichtung ohne Frame: die z-Achse des Originals zeigt nach oben (wie CreateAt mit Richtung (0, 1, 0)).
const UPWARDS := Basis(Vector3.RIGHT, PI / 2.0)


## Erzeugt den Effekt an pos unter parent. basis = Ausrichtung des Frames, follow = der Effekt wandert mit.
static func spawn(id: int, pos: Vector3, parent: Node, basis := UPWARDS, follow: Node3D = null) -> Node3D:
	var d := definition(id)
	var root := OrigParticleEffect.new()
	root.name = "OrigParticle_%d" % id
	root.set_meta("particle_id", id)
	root.set_meta("particle_kind", kind_of(id))
	parent.add_child(root)
	root.global_position = pos
	if (d.get("emitters", []) as Array).is_empty():
		d = _placeholder(kind_of(id) == "fire")
		basis = UPWARDS
	var max_life := 0.0
	for e in d["emitters"]:
		var life := 0.0
		for f in e.get("phases", []):
			life += float(f.get("duration", 0) + f.get("duration_var", 0)) / 1000.0
		max_life = maxf(max_life, life)
	root.setup(d, _texture(String(d.get("texture", ""))), basis, follow)
	var k := kind_of(id)
	if k in ["fire", "explosion"]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.3)
		l.omni_range = 12.0 if k == "explosion" else 8.0
		l.light_energy = 3.0 if k == "explosion" else 1.6
		root.add_child(l)
		if not is_continuous(id):
			var tw := root.create_tween()
			tw.tween_property(l, "light_energy", 0.0, maxf(max_life, 0.5))
	root.set_meta("max_life", max_life)
	created.append([id, k, (d["emitters"] as Array).size()])
	return root


static func _placeholder(fire: bool) -> Dictionary:
	var color := [0.5, 0.28, 0.08] if fire else [0.1, 0.1, 0.1]
	return {"emitters": [{"rate": 15, "size": 0.6, "speed": 2.0, "alpha": 0.6,
		"phases": [{"dir": [0.0, 0.0, 1.0], "duration": 3000, "end_size": 1.6, "color": color, "end_alpha": 0.0}]}]}


## Effekt beenden: Ausstoß aus, der Knoten entfernt sich nach dem letzten Partikel
static func stop(n: Node) -> void:
	if is_instance_valid(n) and n is OrigParticleEffect:
		(n as OrigParticleEffect).finish()

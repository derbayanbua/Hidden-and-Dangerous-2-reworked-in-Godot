extends "res://tests/lan_ui_base.gd"
## Zweiter Karten-/Rundenwechsel, während der Server die vorige Karte noch lädt (zwei Prozesse).
## Server: kopflos --dedicated=<cfg>, Deathmatch, bots 4. Client = dieser Prozess, bleibt über alle Wechsel verbunden.
## Auslösung: Sobald der Server die Karte aufgebaut hat („Spawnpunkte“), aber noch nicht „Mission bereit“ meldet, kommt
## der zweite Befehl. Wege: nextmap+nextmap, restart+restart (gleiche Karte), Rundenende+nextmap, je --sw_n Versuche.
## Danach: 0 Skriptfehler am Server, genau 8 KI-Soldaten angemeldet und in der Welt, eigener Soldat gespawnt.
##   tools\godot.cmd --headless -- --autoplay=test_dedicated_mapswitch --setup_gate=0 --profiles_dir=user://test_ded_sw --noimport

const DPORT := 11071
const MAPS := ["mp_arctic2_mp", "mp_arctic1_mp"]
const BOTS := 8

var _stdio: FileAccess
var _stderr: FileAccess
var _pid := 0
var _thread := Thread.new()       ## liest den Server mit, auch während dieser Prozess selbst lädt
var _mutex := Mutex.new()
var _stop := false
var _out := ""
var _armed := ""                  ## Befehl, der beim nächsten „Spawnpunkte“ gesendet wird
var _fired := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(2200.0, true, false, true).timeout.connect(func():
		check(false, "Zeitüberschreitung des Testlaufs")
		_end())
	_run.call_deferred()


func _read_loop() -> void:
	while not _stop:
		for pipe in [_stdio, _stderr]:
			var b: PackedByteArray = pipe.get_buffer(4096)
			if b.is_empty():
				continue
			var t := b.get_string_from_utf8()
			_mutex.lock()
			_out += t
			if _armed != "" and t.contains("Spawnpunkte"):
				_console(_armed)
				_armed = ""
				_fired += 1
			_mutex.unlock()
		OS.delay_msec(2)


func _console(line: String) -> void:
	_stdio.store_string(line + "\n")
	_stdio.flush()


func _log_from(pos: int) -> String:
	_mutex.lock()
	var t := _out.substr(pos)
	_mutex.unlock()
	return t


func _end() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		_console("quit")
		await get_tree().create_timer(5.0, true, false, true).timeout
	_stop = true
	if _thread.is_started():
		_thread.wait_to_finish()
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	var f := FileAccess.open("res://test_output/test_dedicated_mapswitch_server.txt", FileAccess.WRITE)
	if f:
		f.store_string(_out)
		f.close()
	_finish()


## [angemeldete KI, KI in der Welt, eigener Soldat] aus Sicht des Clients
func _state() -> Array:
	var bots := Net.players.keys().filter(func(k): return int(k) < 0).size()
	var world := Net._soldiers.keys().filter(func(k): return int(k) < 0 and is_instance_valid(Net._soldiers[k])).size()
	var me: bool = Game.current_mission() != null and is_instance_valid(Net._soldiers.get(Net.my_id()))
	return [bots, world, me]


func _good() -> bool:
	return Net.is_online and _state() == [BOTS, BOTS, true]


## Erster Wechsel per Befehl (leer = Rundenende abwarten), zweiter während des Ladens
func _double(label: String, first: String, second: String) -> void:
	var pos := _log_from(0).length()
	var n := _fired
	_mutex.lock()
	_armed = second
	_mutex.unlock()
	if first != "":
		_console(first)
	if not await wait_for(func() -> bool: return _fired > n, 150.0):
		_mutex.lock()
		_armed = ""
		_mutex.unlock()
		check(false, "%s: zweiter Wechsel ausgelöst" % label)
		return
	await get_tree().create_timer(1.0, true, false, true).timeout
	await wait_for(_good, 60.0)
	await get_tree().create_timer(5.0, true, false, true).timeout      # Folgefehler sammeln
	var errs := _log_from(pos).count("SCRIPT ERROR")
	check(errs == 0 and _good(), "%s: 0 Skriptfehler, %d KI-Soldaten, eigener Soldat gespawnt" % [label, BOTS],
		"Skriptfehler %d, [KI angemeldet, in der Welt, ich] %s" % [errs, str(_state())])


func _run() -> void:
	await frames(10)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_output"))
	var cfg := ProjectSettings.globalize_path("res://test_output/test_dedicated_mapswitch.cfg")
	var f := FileAccess.open(cfg, FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray(["sessionname \"Ded-Switch\"", "style deathmatch", "mapname " + MAPS[0],
		"mapname " + MAPS[1], "port %d" % DPORT, "warmup 0", "pointlimit 0", "roundlimit 30", "roundcount 1",
		"respawntime 3", "bots 4", "server"])) + "\n")
	f.close()
	var pargs := [] if OS.has_feature("template") else ["--path", ProjectSettings.globalize_path("res://")]
	var r := OS.execute_with_pipe(OS.get_executable_path(), ["--headless"] + pargs + ["--", "--dedicated=" + cfg,
		"--setup_gate=0", "--test_god=1"], false)
	_stdio = r.get("stdio")
	_stderr = r.get("stderr")
	_pid = int(r.get("pid", 0))
	check(_pid > 0 and _stdio != null, "Dedizierter Server gestartet", str(_pid))
	if _pid <= 0:
		_end()
		return
	_thread.start(_read_loop)
	check(await wait_for(func() -> bool: return _log_from(0).contains("LADEN:"), 300.0), "Server hat die erste Karte geladen")
	Net.local_name = "Wechsler"
	Net.join("127.0.0.1", DPORT)
	check(await wait_for(_good, 200.0), "Beitritt: %d KI-Soldaten, eigener Soldat gespawnt" % BOTS, str(_state()))
	var n := int(Game.cli.get("sw_n", "1"))
	for i in n:
		await _double("nextmap + nextmap %d" % (i + 1), "nextmap", "nextmap")
	for i in n:
		await _double("restart + restart %d" % (i + 1), "restart", "restart")
	_console("roundlimit 1")
	for i in n:
		await _double("Rundenende + nextmap %d" % (i + 1), "", "nextmap")
	_console("roundlimit 30")
	# Bereitmeldung, solange der Server noch lädt (schneller Client bzw. noch zur alten Karte): Server holt den Spawn nach
	# und nimmt die echte Meldung danach trotzdem an
	var p0 := _log_from(0).length()
	_console("nextmap")
	await wait_for(func() -> bool: return _log_from(p0).contains("nextmap: "), 10.0)
	Net._client_ready.rpc_id(1)
	await get_tree().create_timer(2.0, true, false, true).timeout
	var early: bool = await wait_for(_good, 60.0)
	var spawns := _log_from(p0).count("NET: Spawn für %d " % Net.my_id())
	check(early, "Zu frühe Bereitmeldung: nachgeholt und echte Meldung angenommen", "Spawns %d, %s" % [spawns, str(_state())])
	# einzelner Wechsel bleibt in Ordnung
	var pos := _log_from(0).length()
	_console("nextmap")
	await get_tree().create_timer(2.0, true, false, true).timeout
	check(await wait_for(_good, 120.0) and _log_from(pos).count("SCRIPT ERROR") == 0, "Einzelner nextmap: ohne Skriptfehler, alle gespawnt",
		str(_state()))
	# neuer Beitritt nach allen Wechseln
	Net.leave(true)
	await wait_for(func() -> bool: return Game.current_mission() == null and not Net.is_online, 60.0)
	Net.join("127.0.0.1", DPORT)
	check(await wait_for(_good, 200.0), "Neuer Beitritt nach den Wechseln: eigener Soldat gespawnt", str(_state()))
	Net.leave(true)
	await wait_for(func() -> bool: return Game.current_mission() == null, 60.0)
	_end()

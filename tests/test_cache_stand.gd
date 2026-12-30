extends Node
## Stand des Exports (orig_cache/cache_stand.json): Hinweis vor dem Spielstart, wenn ein neuer Export nötig ist.
##   tools\godot.cmd --headless -- --autoplay=test_cache_stand

const DIR := "user://test_cache_stand"

var passed := 0
var failed := 0


func _check(what: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("  %s %s" % ["OK    " if ok else "FEHLER", what])


func _hint(text: String) -> String:
	var f := FileAccess.open(DIR + "/cache_stand.json", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	return Game.cache_hint(DIR)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	DirAccess.remove_absolute(DIR + "/cache_stand.json")
	_check("ohne orig_cache kein Hinweis", Game.cache_hint(DIR + "/fehlt") == "")
	_check("Export ohne Stand-Datei: Hinweis", Game.cache_hint(DIR).contains(tr("unbekannt")))
	_check("alter Stand: Hinweis mit Datum",
		_hint('{"stand": %d, "datum": "2026-01-02 03:04"}' % (Game.CACHE_STAND - 1)).contains("2026-01-02 03:04"))
	_check("aktueller Stand: kein Hinweis", _hint('{"stand": %d, "datum": "x"}' % Game.CACHE_STAND) == "")
	_check("beschädigte Datei: Hinweis", _hint("{kaputt") != "")
	DirAccess.remove_absolute(DIR + "/cache_stand.json")
	DirAccess.remove_absolute(DIR)
	var py := FileAccess.get_file_as_string("res://pipeline/cache_stand.py")
	_check("Konverter und Spiel nennen denselben Stand", py.contains("\nSTAND = %d\n" % Game.CACHE_STAND))
	print("ERGEBNIS: %d bestanden, %d fehlgeschlagen" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

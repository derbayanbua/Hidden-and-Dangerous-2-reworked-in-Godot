extends Node
## Prüft locale/ui_texts.csv gegen den Code: Hat jeder mit tr("…") markierte Text eine Zeile mit deutscher und
## englischer Fassung? Schlägt fehl, wenn bei einem neuen Text der Eintrag vergessen wurde.
##   tools\godot.cmd --headless -- --autoplay=test_translations --noimport
## Neuer Text: Zeile „Schlüssel,de,en,fr,it,es,cs“ anhängen; die letzten vier Spalten dürfen leer bleiben (dann
## erscheint der deutsche Text). Zellen mit Komma in Anführungszeichen. Danach tools\godot.cmd --headless --import.

const CSV := "res://locale/ui_texts.csv"
const SRC := "res://src"
## Fehlende Texte, die der Code ohne tr("…") anzeigt, werden nur aufgelistet (nicht jeder davon muss übersetzt werden).
const LIST_MAX := 40

var passed := 0
var failed := 0
var table := {}          ## Schlüssel -> Zeile


func check(ok: bool, what: String, detail := "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", what, "  (%s)" % detail if detail != "" else ""])


func _ready() -> void:
	_check_table()
	_check_code()
	print("\nERGEBNIS: %d bestanden, %d fehlgeschlagen" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


## Platzhalter in Reihenfolge, z. B. ["%s", "%d"]; „50 %“ im Fließtext zählt nicht.
func _placeholders(re: RegEx, text: String) -> Array:
	return re.search_all(text).map(func(m): return m.get_string())


func _check_table() -> void:
	var f := FileAccess.open(CSV, FileAccess.READ)
	check(f != null, "Tabelle lesbar")
	if f == null:
		return
	var re := RegEx.create_from_string("%(%|[-+0-9.]*[sdf])")
	var head := f.get_csv_line()
	var columns: Array = []
	var base: Array = []
	var broken: Array = []
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() == 1 and row[0] == "":
			continue
		table[row[0].c_unescape()] = row
		if row.size() != head.size():
			columns.append(row[0].left(60))
			continue
		var want := _placeholders(re, row[0])
		for i in range(1, head.size()):
			if row[i] == "":
				if head[i] in ["de", "en"]:
					base.append("%s: %s" % [head[i], row[0].left(60)])
			elif _placeholders(re, row[i]) != want:
				broken.append("%s: %s" % [head[i], row[0].left(60)])
	check(not table.is_empty() and columns.is_empty(), "Jede Zeile hat alle Spalten (Komma im Text → Anführungszeichen)", str(columns) if columns else "")
	check(base.is_empty(), "Deutsch und Englisch überall ausgefüllt", str(base) if base else "")
	check(broken.is_empty(), "Platzhalter wie im Schlüssel", str(broken) if broken else "")


func _check_code() -> void:
	var marked := RegEx.create_from_string("(?<![A-Za-z0-9_])(?:tr|TranslationServer\\.translate)\\(\"((?:[^\"\\\\]|\\\\.)*)\"")
	var shown := RegEx.create_from_string("\\.(?:text|title|dialog_text|tooltip_text|placeholder_text)\\s*=[^=](.*)")
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var word := RegEx.create_from_string("[A-Za-zÄÖÜäöüß]{3}")
	var missing := {}
	var unmarked := {}
	var files := _scripts(SRC)
	for path in files:
		var n := 0
		for line in FileAccess.get_file_as_string(path).split("\n"):
			n += 1
			if line.strip_edges().begins_with("#"):
				continue
			var at := "%s:%d" % [path.trim_prefix("res://"), n]
			for m in marked.search_all(line):
				var key := m.get_string(1).c_unescape()
				if not table.has(key):
					missing[key] = at
			var s := shown.search(line)
			if s:
				for m in literal.search_all(s.get_string(1)):
					var key := m.get_string(1).c_unescape()
					if word.search(key) and not table.has(key) and not missing.has(key):
						unmarked[key] = at
	for t in MpClasses.NAMES + MpClasses.DESCS:
		if not table.has(t):
			missing[t] = "src/campaign/mp_classes.gd"
	check(files.size() > 0, "Skripte durchsucht", str(files.size()))
	check(missing.is_empty(), "Jeder mit tr() markierte Text steht in ui_texts.csv", "%d fehlen" % missing.size() if missing else "")
	for k in missing:
		print("      %s  „%s“" % [missing[k], k.left(90).c_escape()])
	print("INFO  %d angezeigte Texte ohne tr() und ohne Tabellenzeile (nur Hinweis)" % unmarked.size())
	for k in unmarked.keys().slice(0, LIST_MAX):
		print("      %s  „%s“" % [unmarked[k], k.left(90).c_escape()])


func _scripts(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out

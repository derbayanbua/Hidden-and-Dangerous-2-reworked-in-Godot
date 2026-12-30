"""Stand der exportierten Spieldaten: <orig_cache>/cache_stand.json {"stand": n, "datum": "JJJJ-MM-TT hh:mm"}.
Das Spiel vergleicht "stand" beim Start mit Game.CACHE_STAND und weist auf einen nötigen Export hin.

Ändert ein Konverter die Daten, die das Spiel braucht: STAND und Game.CACHE_STAND (src/autoload/game.gd) um 1 erhöhen
und in GEAENDERT die Exportschritte eintragen, die dafür neu laufen müssen.

Aufruf (Cache aus DH2_CACHE):
  cache_stand.py                 letzten Export anzeigen
  cache_stand.py status [neu]    noch gültige Zeilen des Export-Status ausgeben (neu = keine übernehmen)
  cache_stand.py fertig [voll]   Datum eintragen; voll = alle Schritte liefen fehlerfrei, Stand gilt als erreicht
  cache_stand.py test            Selbsttest
"""
import datetime
import json
import os
import sys

STAND = 1
GEAENDERT = {1: None}   # Stand -> Skripte der Exportschritte; None = alles neu (Exporte ohne Stand sind beliebig alt)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.environ.get("DH2_CACHE") or os.path.join(ROOT, "DangerousHidden2", "orig_cache")
DATEI = os.path.join(CACHE, "cache_stand.json")
STATUS = os.path.join(CACHE, ".dh2_export_status.txt")


def gueltig(zeilen, stand=STAND, geaendert=GEAENDERT):
    """Zeilen "<job>#<nr>:<skript>" und "<job>" ohne die Schritte, die sich seit dem Stand der Datei geändert haben."""
    alt = max([int(z[6:]) for z in zeilen if z.startswith("stand:")], default=0)
    rest = [z for z in zeilen if z and not z.startswith("stand:")]
    neu = [geaendert[n] for n in range(alt + 1, stand + 1)]
    if None in neu:
        rest = []
    skripte = {s for liste in neu if liste for s in liste}
    weg = {z for z in rest if "#" in z and z.rsplit(":", 1)[1] in skripte}
    jobs = {z.split("#")[0] for z in weg}
    return ["stand:%d" % stand] + [z for z in rest if z not in weg and z not in jobs]


def lesen():
    try:
        with open(DATEI, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def selbsttest():
    z = ["stand:1", "mission:A#1:x.py", "mission:A#2:y.py", "mission:A", "global:g#1:x.py", "global:g"]
    assert gueltig(z, 1, {1: None}) == z
    assert gueltig(z, 2, {1: None, 2: ["y.py"]}) == ["stand:2", "mission:A#1:x.py", "global:g#1:x.py", "global:g"]
    assert gueltig(z[1:], 2, {1: None, 2: ["y.py"]}) == ["stand:2"]   # Export von früher, ohne Stand
    assert gueltig([], 1, {1: None}) == ["stand:1"]
    assert sorted(GEAENDERT) == list(range(1, STAND + 1))
    print("OK")


def main(argv):
    was = argv[0] if argv else ""
    if was == "test":
        selbsttest()
    elif was == "status":
        zeilen = []
        if "neu" not in argv and os.path.exists(STATUS):
            with open(STATUS, encoding="utf-8-sig") as f:
                zeilen = f.read().splitlines()
        print("\n".join(gueltig(zeilen)))
    elif was == "fertig":
        stand = STAND if "voll" in argv else lesen().get("stand", 0)
        with open(DATEI, "w", encoding="utf-8") as f:
            json.dump({"stand": stand, "datum": datetime.datetime.now().strftime("%Y-%m-%d %H:%M")}, f)
    else:
        d = lesen()
        print("%s (%s/%d)" % (d.get("datum", "?"), d.get("stand", 0), STAND))


if __name__ == "__main__":
    main(sys.argv[1:])

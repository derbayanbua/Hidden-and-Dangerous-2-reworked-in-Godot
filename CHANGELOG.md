# Changelog

## 0.13.3 (30.12.2026)

**DE**
- **Flucht im Kampf wie im Original:** Gegner fliehen nur noch bei Moral unter 20 oder ohne Schusswaffe, und nur vor einem
  Feind, den sie sehen. Ein leeres Gewehr ist kein Fluchtgrund mehr; vorher liefen Karabinerschützen nach vier Ladestreifen
  weg (AFRICA1). Der Fluchtweg führt über das Wegenetz etwa 40 m von allen gesehenen Feinden weg. Danach wartet der Gegner
  6 s und flieht nur weiter, wenn ein Feind näher als 20 m kommt oder dann noch zu sehen ist. Die Panik endet erst bei
  Moral über 40 mit Waffe. Gibt es keinen Fluchtweg, ergibt er sich.
- **Leeres Gewehr (eigene Ergänzung):** Der Gegner holt sich passende Munition von einem Toten in der Nähe, sonst geht er in
  Deckung oder zurück zu seinem Posten. Dokumente und Schlüssel bleiben bei der Leiche.
- `--flee1=0` stellt den Stand davor her. Neuer Test `test_flee1`.
- **Eisschollen in ARCTIC4:** Die drei Schollen, die beim Näherkommen abbrechen, gehören nicht mehr zum Wegenetz. Vorher
  führten Wege nach dem Abbruch über Eis, das nicht mehr da war, und Kameraden blieben dort zurück. Auch das Original-Wegenetz führt nicht über die Schollen.
  Als Mehrspieler-Arena bleibt die Karte unverändert, weil dort nichts abbricht. `--nav_floes=1` stellt den Stand davor her.
  Neuer Test `test_nav2`.
- **Hinweis auf nötigen Export:** Der Export schreibt jetzt Datum und Stand nach `orig_cache/cache_stand.json`. Braucht eine
  Spielversion neuere Daten, meldet das Spiel das beim Start mit dem Datum des letzten Exports. Menüpunkt 3 wiederholt dann
  nur die Schritte, die sich geändert haben. **Vorhandene Exporte haben noch keinen Stand und müssen einmal vollständig neu
  erstellt werden.** Neuer Test `test_cache_stand`.
- **Vollständiger Export:** Das Werkzeug für Spieler (Windows und Linux) erzeugt jetzt auch Partikeleffekte, Leuchteffekte,
  Lichtdaten, Helme und Mützen, die Gesichter der Skriptfiguren sowie Vögel und Fische. Diese Daten fehlten bisher in
  selbst erstellten Exporten. Scheitern Leuchteffekte oder Lichtdaten einer Mission, gilt der Schritt nicht mehr als erledigt.
- **Export mit Maps_U.dta:** Ausgaben des Spiels mit `Maps_U.dta` statt `Maps_C.dta` lassen sich jetzt exportieren (PR #1).
  Groß- und Kleinschreibung der Dateinamen spielt dabei auch unter Linux keine Rolle.
- **Inventar im Spielstand:** Aufgehobene Dokumente, Schlüssel und Waffen, Sprengstoff, Minen und die Rückenwaffe bleiben nach
  dem Laden erhalten, ebenso abgelegte Gegenstände. Vorher hatte jeder wieder seine Startausrüstung; aufgehobene Dokumente
  waren dann verloren und das Ziel nicht mehr erfüllbar (etwa in ARCTIC4). Ältere Spielstände laden wie bisher.
- **Leistung auf Originalkarten:** Kleine Levelteile werden wieder richtig zusammengefasst, die Grafikkarte bekommt deutlich
  weniger Einzelobjekte. Bei der Sichtweite CLASSIC griff das Zusammenfassen vorher kaum, vor allem in Operation
  Schwerttänzer.
- **Leistung bei vielen Soldaten:** Stehende KI-Soldaten kosten nur noch einen Bruchteil der Rechenzeit. In Einsätzen mit
  vielen Figuren (Operation Schwerttänzer: rund 80) kam die Berechnung vorher nicht nach und das Spiel ruckelte.
- **Taktische Karte als 3D-Ansicht in Echtzeit:** Die Karte (M) zeigt das Gelände jetzt räumlich, das Spiel läuft weiter. Die
  Kamera lässt sich drehen und neigen (Ziffernblock 4/6/8/2 oder mittlere Maustaste). Auch der aktive Soldat nimmt Befehle an.
  Ein Klick auf einen bekannten Gegner ist ein Angriffsbefehl. P oder „Echtzeit“ hält das Spiel an und setzt es fort.
- **Kameraden schieben sich nicht mehr vom Deck:** Beim Folgen weichen sich Kameraden nur noch dorthin aus, wo Boden ist. In
  ARCTIC3 fiel vorher fast immer einer vom U-Boot oder Kai ins Wasser und kam nicht mehr mit.
- **Aus dem Wasser an Land:** Wer an einen niedrigen Kai oder an eine Treppe schwimmt, klettert mit der Leertaste heraus. Vorher
  ging das nur, wo der Grund flach auslief. Neuer Test `test_wat1`.
- **Klettern an vorkragenden Kanten:** Die Leertaste erkennt jetzt auch Kanten, unter denen nichts ist. Am U-Boot in ARCTIC4
  gelang der Schritt aufs Deck vorher nur aus wenigen Winkeln. `--kante=0` = vorher.
- **Falltempo:** Es ist auf 55 m/s begrenzt. Eine eingeklemmte Figur wurde vorher immer schneller und stürzte durch den Boden.
- **Einsatzziele beim Tod eines Gegners:** Starb ein Gegner durch einen einzigen Treffer aus der Nähe, zählte sein Tod für das
  Einsatzziel manchmal nicht. In ARCTIC4 blieb so "Verhindern Sie, dass das U-Boot untertaucht" für immer offen.
  Ein Gefangener, der nach dem Laden eines Spielstands erschossen wird, zählt nicht mehr doppelt. Test: `test_ondeath`.
- **Gegner nach dem Originalskript (alle Originaleinsätze):** Solange ein Skript einen Gegner führt, kämpft er nicht mehr von
  sich aus. Erst wenn das Skript endet, übernimmt die KI: Sie kämpft, wenn sie den Feind sieht, sonst sucht sie am Alarmort.
  `--r7=0` stellt den Stand davor her.
- **Ruhende Gegner:** Gegner, die laut Originalskript noch ruhen, wachen nicht mehr auf, wenn in der Nähe ein Kamerad stirbt.
- **Suche wie im Original:** Suchende warten 15 bis 25 s am Suchpunkt, gehen dann zurück und ruhen 2 bis 5 s. `--r6=0` stellt
  den Stand davor her.
- **Arktis:** Fünf Soldaten in ARCTIC3 laufen nach dem Wecken nicht mehr an ihren Startplatz zurück. Drei Schlafende in ARCTIC4
  schlafen in der Hocke. Blickrichtung und Liegen aus dem Skript gelten auch in Ruhe (`--arc3=0` = vorher).
- **Kamera in Zwischensequenzen:** Sie schwenkt mit dem Drehtempo aus dem Skript. Neuer Test `test_ark1`.
- **Skriptbefehle wie im Original:** Der Befehl zum Absitzen wirkt jetzt immer. Figuren hängen ihre Waffe auf Skriptbefehl weg
  und nehmen sie wieder in die Hand. Zufallswege führen über das Original-Wegenetz statt quer über das Gelände; in ARCTIC3
  kehren die sechs Fahrzeugsoldaten nach dem Alarm an ihren Platz zurück. Führer drehen sich beim Warten zum Spieler.
  Gehanimationen aus Skripten laufen unterwegs weiter (Wissenschaftler in ARCTIC2). Neuer Test `test_ark2`.
- **Formationen (AFRICA4, ALPS1, ARCTIC3, CZECH3, CZECH5):** Gruppen aus dem Skript laufen in der Aufstellung und mit den
  Abständen des Originals (2,5 bis 45 m). Ist ein Platz nicht erreichbar oder liegt er im Wasser, rückt der Mann näher an den
  Führer. `--form2=0` stellt den Stand davor her.
- **Freie MG- und Flak-Stellungen:** Ein Gegner in der Nähe besetzt sie von sich aus, wenn er von dort auf einen gesehenen Feind
  schießen kann (`--post2=0` = vorher).
- **Mehrspieler-Server:** Kam ein zweiter Karten- oder Rundenwechsel, während der Server noch lud, konnte danach niemand mehr beitreten. Neuer Test `test_dedicated_mapswitch`.
- **Wachgang:** Skriptwachen gehen mit der Wachanimation des Originals und haben dabei eine eigene Sichtbarkeitsstufe
  (`--guard2=0` = vorher). Neuer Test `test_ark2b`.

**EN**
- **Fleeing in combat as in the original:** enemies now flee only with morale below 20 or without a firearm, and only from an
  enemy they can see. An empty rifle is no longer a reason to flee; previously riflemen ran away after four clips (AFRICA1).
  The escape route follows the path network to about 40 m from all enemies in sight. The enemy then waits 6 s and keeps
  fleeing only if an enemy comes closer than 20 m or is still in sight afterwards. Panic ends only at morale above 40 with
  a weapon. If there is no escape route, he surrenders.
- **Empty rifle (own addition):** the enemy takes matching ammunition from a dead soldier nearby, otherwise he takes cover or
  returns to his post. Documents and keys stay with the body.
- `--flee1=0` restores the previous behaviour. New test `test_flee1`.
- **Ice floes in ARCTIC4:** the three floes that break away as you approach are no longer part of the path network. Previously,
  paths still led across ice that was gone, and comrades were left behind there. The original path network does not cross the floes either. As a multiplayer arena
  the map is unchanged, because nothing breaks away there. `--nav_floes=1` restores the previous behaviour. New test
  `test_nav2`.
- **Notice when a new export is needed:** the export now writes its date and level to `orig_cache/cache_stand.json`. If a game
  version needs newer data, the game says so at start with the date of the last export. Menu item 3 then repeats only the
  steps that have changed. **Existing exports have no level yet and must be recreated in full once.** New test
  `test_cache_stand`.
- **Complete export:** the player tool (Windows and Linux) now also creates particle effects, glow effects, light data,
  helmets and caps, the faces of scripted characters, and birds and fish. Until now this data was missing from exports
  players made themselves. If glow effects or light data fail for a mission, the step no longer counts as done.
- **Export with Maps_U.dta:** editions of the game that ship `Maps_U.dta` instead of `Maps_C.dta` can now be exported (PR #1).
  Letter case of the file names does not matter, on Linux either.
- **Inventory in saved games:** picked-up documents, keys and weapons, explosives, mines and the weapon on the back are kept
  after loading, as are dropped items. Previously everyone had their starting equipment again; picked-up documents were then
  lost and the objective could no longer be completed (for example in ARCTIC4). Older saved games load as before.
- **Performance on original maps:** small level parts are properly combined again, so the graphics card receives far fewer
  separate objects. With the CLASSIC view distance, combining barely worked before, above all in Operation Sword Dancer.
- **Performance with many soldiers:** standing AI soldiers now use only a fraction of the computing time. In missions with
  many characters (Operation Sword Dancer: around 80) the calculation could not keep up before and the game stuttered.
- **Tactical map as a 3D view in real time:** the map (M) now shows the terrain in 3D while the game keeps running. The camera
  can be rotated and tilted (numpad 4/6/8/2 or middle mouse button). The active soldier takes orders as well. Clicking a known
  enemy is an attack order. P or "real time" pauses and resumes the game.
- **Comrades no longer push each other off the deck:** while following, comrades now only step aside to where there is ground. In
  ARCTIC3, one of them used to fall off the submarine or quay into the water almost every time and was left behind.
- **Out of the water:** swim up to a low quay or a staircase and press the space bar to climb out. Previously this only worked
  where the bottom sloped gently. New test `test_wat1`.
- **Climbing overhanging edges:** the space bar now also detects edges with nothing underneath. On the submarine in ARCTIC4
  the step onto the deck previously worked only from a few angles. `--kante=0` = previous.
- **Fall speed:** it is limited to 55 m/s. Previously a wedged character kept getting faster and fell through the ground.
- **Objectives when an enemy dies:** if an enemy was killed by a single hit at close range, his death sometimes did not count
  for the objective. In ARCTIC4 this left the goal of stopping the submarine from diving open forever.
  A prisoner shot after loading a save no longer counts twice. Test: `test_ondeath`.
- **Enemies follow the original script (all original missions):** while a script controls an enemy, he no longer fights on his
  own. The AI takes over only when the script ends: it fights if it can see the enemy, otherwise it searches the place of the
  alarm. `--r7=0` restores the previous behaviour.
- **Dormant enemies:** enemies the original script still keeps dormant no longer wake up when a comrade dies nearby.
- **Searching as in the original:** searching enemies wait at the search point for 15 to 25 s, then walk back and rest for 2 to
  5 s. `--r6=0` restores the previous behaviour.
- **Arctic:** five soldiers in ARCTIC3 no longer run back to their starting place after waking up. Three sleepers in ARCTIC4
  sleep in a crouch. View direction and lying down from the script now also apply at rest (`--arc3=0` = previous).
- **Camera in cutscenes:** it turns at the speed given in the script. New test `test_ark1`.
- **Script commands as in the original:** the command to dismount now always works. Characters sling their weapon on a script
  command and take it in hand again. Random walks follow the original path network instead of cutting across the terrain; in
  ARCTIC3 the six vehicle soldiers return to their place after the alarm. Guides turn to the player while waiting. Walking
  animations from scripts keep playing on the way (scientist in ARCTIC2). New test `test_ark2`.
- **Formations (AFRICA4, ALPS1, ARCTIC3, CZECH3, CZECH5):** groups set up by the script move in the original arrangement and
  spacing (2.5 to 45 m). If a place cannot be reached or lies in water, the man moves closer to the leader. `--form2=0`
  restores the previous behaviour.
- **Unmanned machine gun and flak positions:** a nearby enemy mans them on his own if he can fire from there at an enemy he has
  seen (`--post2=0` = previous).
- **Multiplayer server:** if a second map or round change came while the server was still loading, nobody could join afterwards. New test `test_dedicated_mapswitch`.
- **Guard walk:** script guards use the original guard animation and have their own visibility level while doing so
  (`--guard2=0` = previous). New test `test_ark2b`.

## 0.13.2 (25.12.2026)

**DE**
- **Zum Alarmort laufen wie im Original (`HUMAN_MoveToAlarm`):** Der Alarm ist mit dem Befehl freigegeben, ein neuer Reiz
  unterwegs löst also wieder `OnAlarm` aus. Das Skript wartet bis zur Ankunft, danach sieht sich der Gegner um.
- **Untersuchen (`HUMAN_Investigate`):** Die Figur spielt am Ziel die Originalbewegung (Hantieren), und das Skript wartet bis
  zu deren Ende. Vorher sah sie sich nur vier Sekunden um (Arzt in AFRICA3, Wachen im Archiv in AFRICA5).
- **Drehen ohne Wartezeit (`HUMAN_TurnAt`, `HUMAN_TurnAtNearestPlayer`):** Das Skript läuft wie im Original sofort weiter;
  die zusätzlichen 0,4 s je Aufruf entfallen.
- **Truppfunk wie im Original:** Kameraden melden jetzt auch „Feindkontakt“ (Feind unter 20 m), „Feind verloren“, „Unter
  Beschuss“, „Getroffen“ und „Das war knapp“, jeweils mit den Sperrzeiten des Originals. Bei leisen Befehlen flüstern sie.
  „Feind getötet“ ist nur noch 0,3 s gesperrt (vorher 3 s), „In meiner Schusslinie“ 7 s (vorher 8 s).
- **Moral der Gegner:** Ein Abschuss hebt die Moral um 10, ein eigener Treffer senkt sie um 15, eine entdeckte Leiche oder
  ein gehörter Todesschrei um je 5. Knapper Beschuss senkt sie um 2, und der Gegner ruft „Was ist los?“. Die Moral steigt
  nie über den Grundwert der Figur, auch nicht am Alarmende.
- **Alarmort wie im Original:** Der Reiz, der den Alarm auslöst (Sicht, Geräusch, Treffer, Leiche, Todesschrei), legt den
  Alarmort fest. Weitere Reize während des Alarms verschieben ihn nicht mehr, gesperrte Alarmarten setzen ihn nicht.
- **Treffer und Tote wie im Original:** Wer in den ersten 50 s die Leiche eines Kameraden sieht oder dessen Todesschrei
  hört, kennt den Schützen und eröffnet den Kampf. Ein Treffer in eine bestimmte Armzone schlägt dem Gegner in 1 von
  20 Fällen die Waffe aus der Hand; sie bleibt aufhebbar liegen.
- **Suche am Alarmort:** Holt ein Alarm einen Gegner von seinem Skriptweg, sucht er um den Alarmort. Vorher zog es ihn
  dabei zu seinem Ausgangsposten zurück (etwa die Verstärkung in AFRICA1).
- **Befehle bestätigen wie im Original:** Jeder Kamerad, der den Befehl annimmt, antwortet einzeln: der erste sofort, jeder
  weitere 0,3 bis 0,5 s nach dem vorigen. Vorher antwortete nur einer nach der Ansage. Formationswechsel, Signale und
  „Halten“/„Weiter“/„Befehl aufheben“ im Taktik-Modus bleiben ohne Antwort, ebenso Kameraden mit laufendem Taktik-Plan.
- **Wegenetz der KI in der Normandie:** Auf NORMANDY (Leuchtturm) und NORMANDY_MP fehlte der KI seit 0.13.0 beim ersten Laden
  minutenlang das fertige Wegenetz, danach war es teilweise fehlerhaft. Es ist jetzt wieder kurz nach dem Laden fertig, und
  die KI findet alle Treppen. Andere Karten sind unverändert.
- `--re1=0`, `--snd1=0` (Truppfunk, Bestätigungen, Moral) bzw. `--hit1=0` (Alarmort, Suche, Treffer, Tote) stellt den Stand
  davor her. Neue Tests `test_re1`, `test_snd1` und `test_hit1`.

**EN**
- **Running to the alarm location as in the original (`HUMAN_MoveToAlarm`):** the alarm is released with the command, so a
  new stimulus on the way triggers `OnAlarm` again. The script waits until arrival, then the enemy looks around.
- **Investigating (`HUMAN_Investigate`):** the figure plays the original handling animation at the target and the script
  waits until it ends. Previously it only looked around for four seconds (doctor in AFRICA3, archive guards in AFRICA5).
- **Turning without a pause (`HUMAN_TurnAt`, `HUMAN_TurnAtNearestPlayer`):** the script continues at once as in the
  original; the extra 0.4 s per call are gone.
- **Squad radio calls as in the original:** squad mates now also report "enemy contact" (enemy within 20 m), "enemy lost",
  "under fire", "I'm hit" and "that was close", each with the original lock times. They whisper under quiet orders.
  "Enemy killed" is now locked for only 0.3 s (was 3 s), "in my line of fire" for 7 s (was 8 s).
- **Enemy morale:** a kill raises morale by 10, being hit lowers it by 15, spotting a body or hearing a death cry lowers it
  by 5 each. A near miss lowers it by 2 and the enemy calls out "What's going on?". Morale never exceeds the figure's base
  value, not even when an alarm ends.
- **Alarm location as in the original:** the stimulus that triggers the alarm (sight, noise, hit, body, death cry) sets the
  alarm location. Further stimuli during the alarm no longer move it, and blocked alarm types do not set it.
- **Hits and casualties as in the original:** anyone who sees a comrade's body or hears his death cry within the first 50 s
  knows the shooter and opens the fight. A hit to a specific arm zone knocks the weapon out of the enemy's hand in 1 of 20
  cases; it stays on the ground and can be picked up.
- **Searching at the alarm location:** when an alarm pulls an enemy off his scripted route, he searches around the alarm
  location. Previously he was drawn back to his starting post (such as the reinforcements in AFRICA1).
- **Orders are acknowledged as in the original:** every squad mate who accepts the order answers individually: the first one
  at once, each further one 0.3 to 0.5 s after the previous. Previously only one answered, after the announcement. Formation
  changes, signals and "hold"/"continue"/"cancel order" in tactical mode get no answer, nor do mates with a running tactical
  plan reply.
- **AI walk mesh in Normandy:** on NORMANDY (lighthouse) and NORMANDY_MP the AI had no finished walk mesh for several minutes
  on first load since 0.13.0, and the mesh was partly broken afterwards. It is now ready shortly after loading again and the
  AI finds all stairs. Other maps are unchanged.
- `--re1=0`, `--snd1=0` (squad radio, acknowledgements, morale) and `--hit1=0` (alarm location, search, hits, casualties)
  restore the previous behaviour. New tests `test_re1`, `test_snd1` and `test_hit1`.

## 0.13.1 (23.12.2026)

**DE**
- **Testkarte Castle – Gebäude:** Kapelle ocker verputzt mit geschlossenem, schlankem Turm, ein Haus im dritten Hof mit
  Treppengiebel, Rundtürme mit Kegeldach. Hecken und Obstbäume im Garten, Prellsteine am Weg. Das Haupttor der Hauptburg
  ist ein einzelner Durchgang.
- **Castle – Bildfehler:** Dächer und Fenster werden über Durchgängen nicht mehr aufgeschnitten, Fassaden sind auf ganze
  Fensterachsen eingepasst. Von außen unsichtbare Wände sind sichtbar, Nachbarhäuser ragen nicht mehr in Durchfahrten.
  Gras, Weg und Fels gehen weich ineinander über (neuer Bodenshader).
- **Castle – Wege:** Durchgänge der Hauptburg haben gleichmäßig geneigte Böden ohne Buckel. Gut 90 % der freien Hofflächen
  der Hauptburg sind erreichbar.
- **Castle – Startpunkte:** 48 im Deathmatch und 32 im Team-Deathmatch, abwechselnd offen und geschützt, mit Blick ins
  Freie; in der Eroberung bis zu 10 je Zone.
- **Mehrspieler – Wahl des Startpunkts (alle Karten):** Besetzte und vom Spieler zuletzt benutzte Punkte werden gemieden.
  In den Team-Spielarten wird zufällig unter den Punkten mit genug Abstand zu Gegnern gewählt statt immer der entfernteste;
  im Deathmatch zählt der Gegnerabstand wie bisher nicht. In der Eroberung gilt das für den Platz innerhalb der Zone, die
  Wahl der Zone ist unverändert. Koop ist unverändert.
- `test_castle_map` prüft zusätzlich Durchgangsböden und Erreichbarkeit der Hauptburg. In `test_mp_bots_online` bestätigt
  der Spieler das Setup über den Bildschirm und läuft zu den Bots, statt am Startpunkt zu warten.

**EN**
- **Test map Castle – buildings:** chapel with ochre plaster and a closed, slender tower, a house in the third court with a
  stepped gable, round towers with conical roofs. Hedges and fruit trees in the garden, guard stones along the path. The
  main gate of the inner castle is a single passage.
- **Castle – visual errors:** roofs and windows are no longer cut open above passages, facades are fitted to whole window
  bays. Walls that were invisible from outside are visible, neighbouring houses no longer reach into passages. Grass, path
  and rock blend softly (new ground shader).
- **Castle – paths:** passages of the inner castle have evenly sloped floors without humps. More than 90 % of the inner
  castle's open court area can be reached.
- **Castle – spawn points:** 48 in deathmatch and 32 in team deathmatch, alternating between open and sheltered, facing open
  ground; up to 10 per zone in conquest.
- **Multiplayer – spawn selection (all maps):** occupied points and points the player used recently are avoided. Team modes
  pick at random among the points far enough from enemies instead of always the farthest one; in deathmatch enemy distance
  is not considered, as before. In conquest this applies to the spot within the zone, the choice of zone is unchanged.
  Co-op is unchanged.
- `test_castle_map` also checks passage floors and access to the inner castle. In `test_mp_bots_online` the player accepts
  the setup on screen and walks to the bots instead of waiting at the spawn point.

## 0.13.0 (21.12.2026)

**DE**
- **Sprechsperren wie im Original:** Jeder Ruf sperrt jetzt nur sein eigenes Ereignis für die angegebene Zeit; dazu
  schweigt der Sprecher nach jeder Ansage mindestens 1 s bzw. bis die Aufnahme zu Ende ist.
- **Schmerz- und Todeslaute:** Schmerzlaut höchstens alle 0,2 s (vorher 1,5 s); ein tödlicher Kopftreffer bleibt stumm.
  Der Kehlschnitt mit dem Messer von hinten spielt den Sterbelaut des Originals statt des Todesschreis; Ertrinken bleibt
  stumm.
- **Gegnerrufe:** „Ich sehe ihn“ alle 10 s, „Erwischt“ alle 8 s, „Verdächtig“ alle 5 s je Gegner. Die Rufe „Los, drauf“,
  „Abbruch“ und „Nichts“ ruft das Original nicht auf; sie entfallen und lassen sich mit `--enemy_calls=old` wieder
  einschalten.
- Tests für Sperren, Schmerz-/Todeslaute und Gegnerrufe ergänzt.
- **Gefechtsablauf der Gegner wie im Original:** In Originalmissionen kämpfen Gegner mit Feind in Sicht nach dem
  Original-Ablauf. Defensive Gegner und Zombies bewachen ihren Posten: Deckung im Postenbereich, Halten 6 s (Feind näher
  als 10 m: 3 s), Feuern, dann neue Stellung. Aggressive Gegner greifen an: in den ersten 2 s mit Feind in Sicht bleiben
  sie stehen und feuern, danach wählen sie einen Kampfpunkt nach dem Entfernungsband ihrer Waffe (Rückzug,
  Annäherung oder Deckung im Band) oder marschieren direkt auf das Ziel zu. Deckungspunkte kommen aus den
  Deckungsmasken des Original-Wegenetzes.
- Gangart wie im Original: außerhalb der Waffenreichweite gehen die Gegner, statt zu rennen.
- Feuerstöße und Pausen je Waffenart und Entfernung nach den Originaltabellen. Defensive Gegner feuern nur, wenn der
  Feind in der Alarmweite ist oder auf sie zielt (Feuerfenster 7–12 s, Zombie 5–9 s); auch Granaten nur dann.
- Postenradius und Alarmweite getrennt: Der Postenradius (defensiv 20–30 m, Zombie 7–12 m, aggressiv unbegrenzt)
  begrenzt Stellungen und Suche, die Alarmweite (defensiv mindestens 50 m, Zombie mindestens 25 m) nur das Feuerfenster.
- Hinlegen hängt nicht mehr davon ab, ob das Ziel die Spielerfigur ist, sondern von Waffenart (nicht Nahkampf,
  Pistole, Werfer, Wurfwaffe) und davon, ob der Gegner im Freien steht.
- Ohne Feind in Sicht sucht der Gegner wie bisher. `--orig_fight=0` stellt den Stand von 0.12.10 her.
- Neue Testphase `test_ai --phase=fight`; bestehende KI-Tests angepasst.
- Kampfpunkte ohne Wegenetz-Knoten, die mehr als 0,8 m über oder unter dem Gegner liegen oder vom Navmesh aus nicht
  erreichbar sind; vorher blieben Gegner auf unerreichbaren Dachknoten hängen.
- Ein abgeschaltetes Gegnergehirn hinterlässt keine Laufabsicht und keinen gedrückten Abzug mehr; vorher konnte ein
  Gegner mit der letzten Absicht quer über die Karte weiterlaufen.
- Gegner, die mehr als 50 m unter den tiefsten Punkt der Karte fallen, sterben wie bei einem Sturz, statt endlos zu
  fallen. Im Mehrspielermodus gilt das für alle Figuren; der eigene Trupp und Begleiter sind im Einzelspieler ausgenommen.
- **Alarmende wie im Original:** Gegnerskripte laufen nach `EndScript` am Alarmende wieder an (`OnAlarmDone`, ebenso
  `OnCutscene`/`OnCutsceneDone`). Damit greifen Rückweg, neue Sicht-/Hörwerte und Modus nach dem Alarm, in ARCTIC2 auch der
  Globalalarm. Die Moral steigt dabei um 100. `HUMAN_SetAlarm(False)` aus dem Skript löst kein `OnAlarmDone` mehr aus.
- Schlafende (suspendierte) Gegner: `EndScript` weckt sie, nach `HUMAN_SETEVENTS(True)` erreichen Reize das Skript auch im
  Schlaf (z. B. ARCTIC4 AG_Out_1–3 wachen wieder auf). Ohne Anmeldung bleiben Schlafende taub und blind.
- **Gegner nach Alarm und Wecken (NORMANDY2):** In Originalmissionen hebt der Gegner seine Sichtweite bei Feindsicht oder
  Alarm nicht mehr selbst auf mindestens 120/150 m an; es gelten die Werte aus dem Skript. Ist die Alarmart „Sicht“
  gesperrt, beginnt kein Kampf. Hocken aus dem Skript bleibt auch in Ruhe und nach dem Alarm erhalten.
- Ein Feuerauftrag an einen schlafenden Gegner verfällt sofort: Das Skript wartet nicht mehr bis zum Zeitlimit, und nach
  dem Wecken wird nichts nachgeschossen (NORMANDY2 Sniper_3).
- Eine ausgeblendete Figur, die ein Skript tötet, stirbt ohne Todesschrei, Körperfall und Blutlache (NORMANDY2 Endskript).
- **Kameraden laufen beim Folgen nicht mehr aus dem Einsatzgebiet:** Liegt ein Formationsplatz hinter einer Mauer oder
  einem Zaun und ist nur über einen langen Umweg erreichbar, rückt der Platz zum Anführer. Vorher lief in NORMANDY2 der
  dritte Truppmann direkt nach „Folgen“ über 90 m Umweg in die Außenzone, und die Mission scheiterte.
- **Afrika:** Ist die Alarmart „Sicht“ gesperrt, kämpfen auch Bordschützen in Fahrzeugen und Schützen an Stellungen nicht,
  bis das Skript sie freigibt (AFRICA4 Fahrzeugbesatzungen bis Signal 21). Ein kurzer Feuerbefehl auf einen Punkt gibt
  mit der Handwaffe mindestens einen Schuss ab (Warnschüsse in AFRICA3).
- **Geweckte Gegner mit abgeschalteten Ereignissen (NORMANDY):** Hat das Skript die Ereignisse eines Gegners
  abgeschaltet (`HUMAN_SETEVENTS(False)`) und weckt ihn später, ohne sie wieder einzuschalten, reagiert er wie im Original
  nicht auf Sicht, Geräusche und Leichen (N24/N25 im Blutbad). Vorher kämpfte er, sobald er den Spieler sah. Treffer
  melden solche Gegner dagegen wie im Original an ihr Skript, auch schlafend (ALPS1: die Halbkettenbesatzung reagiert auf
  Beschuss). `--noa=0` stellt den Stand davor her.
- **Kein Deckel mehr über dem Meer (NORMANDY, NORWAY):** Die Kollisionsfläche, mit der das
  Original tiefes Wasser kennzeichnet (Material „Schwimmwasser“), war ein fester Boden auf Höhe des Wasserspiegels. Der
  schwimmend startende Trupp hing darunter fest und konnte weder auftauchen noch das Ufer erreichen. Jetzt ist sie
  Wasser. `--klz_water_off` stellt den Stand davor her.
- **Strickleiter aus dem Wasser (NORWAY):** Wer seitlich an die Strickleiter schwimmt, steigt oben auf das Deck aus,
  statt ins Leere zu treten und zurück ins Wasser zu fallen.
- Bildlaufleisten in SERVER ERSTELLEN, Serverbrowser, SPIELER-SETUP, SPIEL-INFO und Nachbesprechung lassen sich jetzt mit Klick, Ziehen und Mausrad bedienen.

**EN**
- **Speech locks as in the original:** each call now locks only its own event for the given time; in addition the
  speaker stays silent for at least 1 s after every line, or until the recording has ended.
- **Pain and death sounds:** pain sound at most every 0.2 s (previously 1.5 s); a fatal headshot stays silent.
  A throat cut with the knife from behind plays the original dying sound instead of the death scream; drowning stays
  silent.
- **Enemy calls:** "I see him" every 10 s, "Got him" every 8 s, "Suspicious" every 5 s per enemy. The original never
  triggers "Get him", "Cancel" and "Nothing"; they are dropped and can be switched back on with `--enemy_calls=old`.
- Tests for locks, pain/death sounds and enemy calls added.
- **Enemy combat flow as in the original:** in original missions enemies with a foe in sight now fight by the original
  flow. Defensive enemies and zombies guard their post: cover within the post area, hold 6 s (foe closer than 10 m:
  3 s), fire, then take a new position. Aggressive enemies attack: during the first 2 s with a foe in sight they stay
  and fire, then they pick a combat point by the range band of their weapon (fall back, close in or cover within the
  band) or march straight at the target. Cover points come from the cover masks of the original path network.
- Gait as in the original: beyond weapon range enemies walk instead of running.
- Bursts and pauses per weapon type and distance from the original tables. Defensive enemies only fire when the foe is
  within alert range or aims at them (fire window 7–12 s, zombie 5–9 s); grenades likewise.
- Post radius and alert range separated: the post radius (defensive 20–30 m, zombie 7–12 m, aggressive unlimited)
  limits positions and search, the alert range (defensive at least 50 m, zombie at least 25 m) only the fire window.
- Going prone no longer depends on the target being the player figure, but on weapon type (not melee, pistol,
  launcher, thrown) and on the enemy standing in the open.
- Without a foe in sight the enemy searches as before. `--orig_fight=0` restores the 0.12.10 behaviour.
- New test phase `test_ai --phase=fight`; existing AI tests adjusted.
- Combat points skip path-network nodes more than 0.8 m above or below the enemy, or not reachable from the navmesh;
  enemies used to get stuck on unreachable roof nodes.
- A switched-off enemy brain no longer leaves a walk intention or a pressed trigger behind; an enemy could previously
  keep walking across the map with its last intention.
- Enemies falling more than 50 m below the lowest point of the map die as from a fall instead of falling forever. In
  multiplayer this applies to every figure; in single player your own squad and escorts are exempt.
- **Alarm end as in the original:** enemy scripts resume after `EndScript` when the alarm ends (`OnAlarmDone`, likewise
  `OnCutscene`/`OnCutsceneDone`). Return paths, new sight/hearing values and mode after the alarm now apply, in ARCTIC2
  also the global alarm. Morale rises by 100 at that point. `HUMAN_SetAlarm(False)` from a script no longer triggers
  `OnAlarmDone`.
- Sleeping (suspended) enemies: `EndScript` wakes them; after `HUMAN_SETEVENTS(True)` stimuli reach the script even while
  asleep (e.g. ARCTIC4 AG_Out_1–3 wake up again). Without that, sleepers stay deaf and blind.
- **Enemies after alarm and waking (NORMANDY2):** in original missions an enemy no longer raises its own sight range to
  at least 120/150 m on seeing a foe or on alarm; the script values apply. If the "sight" alarm type is blocked, no
  combat starts. Crouching set by the script is kept at rest and after the alarm.
- A fire order to a sleeping enemy expires at once: the script no longer waits for the time limit, and nothing is fired
  after waking (NORMANDY2 Sniper_3).
- A hidden figure killed by a script dies without death scream, body fall or blood pool (NORMANDY2 end script).
- **Squad members no longer walk out of the mission area while following:** if a formation slot lies behind a wall or
  fence and can only be reached by a long detour, the slot moves towards the leader. Previously in NORMANDY2 the third
  squad member took a detour of over 90 m into the out zone right after "Follow", and the mission failed.
- **Africa:** if the "sight" alarm type is blocked, vehicle gunners and emplacement gunners do not fight either until the
  script releases them (AFRICA4 vehicle crews until signal 21). A short fire order at a point now fires at least one shot
  with a hand weapon (warning shots in AFRICA3).
- **Woken enemies with events switched off (NORMANDY):** if a script has switched off an enemy's events
  (`HUMAN_SETEVENTS(False)`) and later wakes it without switching them back on, it does not react to sight, sounds or
  corpses, as in the original (N24/N25 in carnage mode). Previously it fought as soon as it saw the player. Hits, on
  the other hand, are reported to the script as in the original, even while asleep (ALPS1: the half-track crew
  reacts to being shot at). `--noa=0` restores the previous behaviour.
- **No more lid over the sea (NORMANDY, NORWAY):** the collision surface the original uses to mark
  deep water (material "swimming water") was a solid floor at water level. The squad, which starts in the water, was
  stuck underneath it and could neither surface nor reach the shore. It is now water. `--klz_water_off` restores the
  previous behaviour.
- **Rope ladder out of the water (NORWAY):** swimming up to the rope ladder from the side now puts you on the deck at
  the top instead of stepping into thin air and falling back into the water.
- Scroll bars in CREATE SERVER, server browser, PLAYER SETUP, GAME INFO and debriefing now respond to click, drag and mouse wheel.

## 0.12.10 (14.12.2026)

**DE**
- **Haltung der Gegner in der Feuerstellung wie im Original:** In Originalmissionen wählen Gegner beim Beziehen einer
  Stellung liegen, hocken oder stehen nach den Richtungsdaten des Original-Wegenetzes (acht Sektoren zum Ziel). Hinlegen
  nur ab 20 m, auf ebenem Gelände, ohne Kameraden im Umkreis von 2 m und mit freier Schussbahn knapp über dem Boden.
- Wegenetz-Export liefert die Haltungsdaten je Knoten. Dafür die Originaldaten einmal neu konvertieren; ohne Neukonvertierung
  bleibt das bisherige Verhalten.
- Test für Sektoren und Haltungswahl ergänzt.
- **Befehlsmenü und Anzeigetexte in Originalgröße:** Die Originalschrift wird jetzt auf die Stilhöhe des Originals
  skaliert (vorher bei kleinen Auflösungen rund ein Drittel zu groß). Der Rahmen des Befehlsmenüs bleibt in
  Originalgröße und ist wie im Original aus Papierfläche, Randleisten, Ecken und Trennleiste aufgebaut; die Zeile mit
  der Ziffernblock-Belegung steht klein über dem Rahmen.
- README überarbeitet, neue Screenshots.

**EN**
- **Enemy stance at the firing position as in the original:** in original missions enemies taking up a position choose
  prone, crouching or standing from the direction data of the original path network (eight sectors towards the target).
  Prone only from 20 m, on level ground, with no comrade within 2 m and a clear line of fire just above the ground.
- The path network export now carries the stance data per node. Convert the original data once more for this; without
  reconversion the previous behaviour stays.
- Test for sectors and stance choice added.
- **Command menu and HUD texts at original size:** the original font is now scaled to the original style height
  (previously about a third too large at low resolutions). The command menu frame keeps its original size and is built
  as in the original from paper area, border strips, corners and a divider; the line with the numpad assignment sits
  in small type above the frame.
- README revised, new screenshots.

## 0.12.9 (08.12.2026)

**DE**
- **Granatwurf der Gegner wie im Original:** In Originalmissionen entscheidet ein Zeitgeber statt der bisherigen Regel:
  40 s bei einem bekannten Feind, bei mehreren entsprechend kürzer (mindestens 10 s). Geworfen wird auf den Vorhaltepunkt
  in 10–50 m, bei mehreren Zielen auf deren Schwerpunkt, nie im Liegen. Die alte Regel (erst ab 20 m, nur ebenes Gelände,
  nur auf den Spieler) entfällt.
- Test für die neue Regel ergänzt.

**EN**
- **Enemy grenade throws as in the original:** in original missions a timer decides instead of the previous rule: 40 s
  with one known enemy, shorter with several (at least 10 s). The throw goes to the lead point at 10–50 m, to the centroid
  when there are several targets, never while prone. The old rule (only from 20 m, level ground only, only at the player)
  is gone.
- Added a test for the new rule.

## 0.12.8 (28.11.2026)

**DE**
- **Kommandos mit eigenem Aussehen:** In Originalmissionen trägt jeder Truppsoldat das Modell seiner Uniform und sein
  eigenes Gesicht aus dem Kader (vorher sahen alle gleich aus).
- **Natürlicheres Zielen:** Die Zielausrichtung verteilt sich auf die ganze Wirbelsäule, das Nicken ist auf 65° begrenzt;
  die Figuren knicken nicht mehr in der Hüfte ab.
- **Operation Schwerttänzer, Endhaus:** Keine Kletterstellen mehr auf Fahrzeugwracks im Navigationsnetz. KI-Soldaten,
  die an einer Wand festhängen, weichen entlang der Wand aus. Die Angreifer bleiben nicht mehr am Tiger-Wrack hängen.

**EN**
- **Commandos with their own look:** in original missions every squad member wears the model of their uniform and their
  own face from the roster (before, all looked the same).
- **More natural aiming:** aim rotation is spread over the whole spine and pitch is limited to 65°; figures no longer
  bend at the hip.
- **Operation Sword Dancer, final house:** no more climb links on vehicle wrecks in the navigation mesh. AI soldiers stuck
  against a wall now steer along it. Attackers no longer get stuck at the Tiger wreck.

## 0.12.7 (27.11.2026)

**DE**
- **Öffentliches Paket – Bäume:** Die Fernbäume (Impostor-Bilder der eigenen EZ-Tree-Bäume) und die Rindentexturen
  fehlten im öffentlichen Paket. Dadurch entfiel der Wald um Castle, und die Baumstämme waren ohne Rindenfarbe. Beides ist
  jetzt enthalten (Castle und Bavaria).

**EN**
- **Public package – trees:** the far trees (impostor images of the own EZ-Tree trees) and the bark textures were
  missing from the public package, so the forest around Castle was absent and tree trunks had no bark colour. Both are
  now included (Castle and Bavaria).

## 0.12.6 (27.11.2026)

**DE**
- **Testkarte Castle jetzt in allen Paketen vollständig:** Die Burganlage (Höfe, Gebäude, Bering mit Wehrgang, Türme,
  Gräben, Wege, Umgebung) wird aus Kartendaten in `assets/maps/castle/data/` gebaut. Bisher fehlten diese Daten im
  öffentlichen Paket, dort erschien nur eine vereinfachte Ersatzkarte. Die Karte ist an eine Burganlage angelehnt; die
  Daten enthalten nur Spielkoordinaten in Metern.
- Neues Werkzeug `tools/castle_public_data.py` erzeugt die Kartendaten und prüft sie.

**EN**
- **Test map Castle now complete in every package:** the castle (courts, buildings, curtain wall with wall walk, towers,
  ditches, paths, surroundings) is built from map data in `assets/maps/castle/data/`. Until now this data was missing
  from the public package, which showed only a simplified fallback map. The map is loosely based on a castle; the data
  contains only game coordinates in metres.
- New tool `tools/castle_public_data.py` generates and checks the map data.

## 0.12.5 (24.11.2026)

**DE**
- Bavaria: Baumkronen als geschlossene Laubhülle mit Tiefenschattierung statt gekreuzter Karten; helle Laubarten
  abgedunkelt; Stiele am Laubvorhang des Kletterbaums entfernt.
- Bavaria: Das Antennenhaus hat eine Dachluke. Eine Leiter im Obergeschoss führt auf ein gesichertes Podest am First
  neben der Antenne, im Einzel- und Mehrspieler; Bots können den Platz nutzen.

**EN**
- Bavaria: tree crowns rebuilt as a closed foliage shell with depth shading instead of crossed cards; bright leaf species
  toned down; stems removed from the climbing tree's foliage curtain.
- Bavaria: the antenna house has a roof hatch. A ladder on the upper floor leads to a railed platform on the ridge next to
  the antenna, in single and multiplayer; bots can use the spot.

## 0.12.4 (24.11.2026)

**DE**
- **Testkarte Castle – Wege:** Die Wege liegen als eigene, geglättete Bänder auf dem Gelände: gerade Strecken, gerundete
  Kurven, eine Reihe Randsteine und ein schmaler Sandsaum, der weich ins Gras ausläuft (vorher treppige Ränder durch
  Belag je 2-m-Geländezelle). Innere Höfe mit Flusskieselpflaster, äußere Höfe mit hellem Sandweg. Kollision und
  Laufnetz bleiben unverändert.
- **Castle – Gebäude und Bewuchs:** Hauptburg mit grobem Bruchstein und kleinen Fenstern statt Palastfassade; Hecken
  als dicht geschnittene Kastenhecken.
- **Neue eigene Texturen:** Flusskieselpflaster, heller Sandweg und Schnitthecke, prozedural erzeugt mit
  `tools/gen_castle_ground.py` (keine Fremddaten).

**EN**
- **Test map Castle – paths:** paths are now separate smoothed strips on the terrain: straight runs, rounded bends, a row
  of kerb stones and a narrow sand fringe that fades softly into the grass (previously jagged edges from one surface per
  2 m terrain cell). Inner courts with river-pebble paving, outer courts with a light sand path. Collision and walk mesh
  are unchanged.
- **Castle – buildings and plants:** main castle with rough rubble stone and small windows instead of a palace facade;
  hedges as densely trimmed box hedges.
- **New own textures:** river-pebble paving, light sand path and trimmed hedge, generated procedurally with
  `tools/gen_castle_ground.py` (no third-party data).

## 0.12.3 (24.11.2026)

**DE**
- **Einzelspieler-KI nach dem Original:** Gegner laufen in Originalmissionen über das Original-Fußwegenetz der Karte
  (Patrouillen, Rückweg zum Posten, Alarm- und Suchwege, Skriptwege, Flankieren und Nachrücken). Kurze Wege und Stellen
  ohne Netz nutzen weiter das Navigationsnetz. Suchpunkte liegen auf Netzknoten.
- **CZECH1:** Trebissky zu retten scheitert nicht mehr nach der Zwischensequenz. `HUMAN_KillEx` löst wie im Original
  kein OnDeath aus.
- **Tests:** neue Suite `test_sp_ki_wege`; der Erfüllbarkeitslöser schont Figuren, deren Tod ein Ziel scheitern lässt.

**EN**
- **Single player AI as in the original:** in original missions enemies walk along the map's original footpath network
  (patrols, return to post, alarm and search routes, script routes, flanking and advancing). Short routes and spots without
  a network still use the navigation mesh. Search points lie on network nodes.
- **CZECH1:** rescuing Trebissky no longer fails after the cutscene. As in the original, `HUMAN_KillEx` does not
  trigger OnDeath.
- **Tests:** new suite `test_sp_ki_wege`; the completability solver spares figures whose death fails an objective.

## 0.12.2 (24.11.2026)

**DE**
- **Mehrspieler-Bots:** bessere Wegfindung und Zielwahl; KI-Soldaten besetzen im Mehrspieler Waffenstellungen nahe ihrer
  Zone (Einzelspieler unverändert). Spieler bekommen beim Wechsel des Spielstils (z. B. Deathmatch → Besetzung) wieder eine
  passende Teamseite.
- **Türen:** Türflügel liegen wieder in ihren Türöffnungen statt verstreut in der Karte und öffnen vom Benutzer weg.
  Schalter, Türen und Waffenstellungen lassen sich nicht mehr durch Decken und Wände benutzen; der Server prüft das ebenfalls.
  ARCTIC2-Türen lassen sich wieder schließen.
- **Ragdoll, Laufnetz, Server:** stabilere Leichenphysik, weitere gespiegelte Kollisionsböden im Laufnetz, Stabilität des
  dedizierten Servers im Dauerlauf verbessert.
- **1. Person:** Beine werden beim steilen Blick nach unten ausgeblendet.
- **Neue Testkarte Castle** (Deathmatch, Team-DM, Eroberung mit Frontlinie): Burganlage auf einem Höhenrücken, eigene
  Texturen, läuft ohne Originaldaten.
- **Eigene Karten:** Karten lassen sich als eigenes Paket erstellen und laden (Vorlage und Exportskript in `tools/`).
- **Bavaria:** Kartenbäume überarbeitet – Kronen aus räumlichen Laubbüscheln statt flacher Karten (auch am Kletterbaum),
  gedeckte Laub- und Rindenfarben, passendere Artenmischung, weiche Detailstufen; doppelt gezeichnete Laubkarten entfernt.
  Stollensohle unter den Treppen und an den Stollenansätzen massiv (kein Durchfallen). Wetter, neue Materialien, Panorama
  Süd, hellere Nacht; Hütte mit MG42: Tür blockiert den Weg nicht mehr.
- **Werkzeugmenü:** Export-Ziel `orig_cache` innerhalb der Installation erlaubt.
- **Tests:** angepasst und stabilisiert (FPV-Beine, Kartenreihenfolge, Tag/Nacht-Grenzen, AFRICA1-Finale-Zeitlimit).

**EN**
- **Multiplayer bots:** better pathing and goal choice; in multiplayer, AI soldiers man weapon emplacements near their zone
  (single player is unchanged). Players get a matching team side again when the game style changes (e.g. deathmatch →
  occupation).
- **Doors:** door leaves sit in their doorways again instead of lying scattered across the map and open away from the user.
  Switches, doors and emplacements can no longer be used through ceilings or walls; the server checks this as well.
  ARCTIC2 doors can be closed again.
- **Ragdoll, nav mesh, server:** more stable corpse physics, more flipped collision floors in the nav mesh, better dedicated
  server stability in long runs.
- **First person:** legs are hidden when looking steeply down.
- **New test map Castle** (deathmatch, team DM, occupation with front line): castle on a ridge, own textures, runs without
  original data.
- **Custom maps:** maps can be built and loaded as their own package (template and export script in `tools/`).
- **Bavaria:** reworked map trees – crowns built from volumetric leaf clusters instead of flat cards (including the climbing
  tree), muted leaf and bark colours, better species mix, smooth LOD; removed duplicate always-drawn leaf cards. Solid
  tunnel floor below the stairs and at the tunnel mouths (no falling through). Weather, new materials, south panorama,
  brighter night; MG42 hut: the door no longer blocks the way.
- **Tool menu:** export target `orig_cache` inside the installation is allowed.
- **Tests:** adjusted and stabilised (FPV legs, map order, day/night limits, AFRICA1 finale time limit).



## 0.12.1 (22.11.2026)

**DE**
- **Rückstoß wie im Original:** Der Blick springt je Schuss einmal um die Original-Ablenkung (nach oben, leicht seitlich)
  und bleibt dort – keine Rückführung. Der zusätzliche, frei geschätzte Blickstoß entfällt für Hand- und Schulterwaffen.
- **Feste Waffenstellungen:** MG- und Flakstellungen richten das Rohr jetzt nach der Mündung aus (wie Bordwaffen seit
  0.11.9), die Höhengrenzen gelten ab der Ruhelage des Rohrs. KI-Schützen mit kurzem Feuerbefehl (NORMANDY-Flak) feuern
  jetzt mindestens einen Schuss statt gar keinen. Der Panzertest misst den Seitenschwenk der Bordwaffe jetzt gegen die
  Ruhelage zur Wanne (wie die Original-Grenze).
- **Treppen im Laufnetz der KI:** Die Leuchtturm-Wendeltreppe (NORMANDY, NORMANDY_MP) ist jetzt ans Navigationsnetz
  angebunden – Karten mit Wendeltreppen werden mit Layer-Aufteilung gebacken, weil die bisherige Aufteilung eine
  Wendel als sich selbst überdeckende Fläche anlegte. Der steile Kirchturmaufgang in CZECH4/CZECH5 ist mit einer
  Ersatzrampe begehbar. CZECH3: Die Treppenuntersicht gilt nicht mehr als Ersatzrampe, Soldaten laufen wieder auf den
  Tritten. Nach unten gewickelte Original-Kollisionsböden kommen ins Laufnetz (NORMANDY2_MP_ZONE-Obergeschosse,
  CZECH2_MP_ZONE jetzt 166 statt 109 von 170 Punkten erreichbar) – nur auf diesen beiden Karten, damit Decken und
  Überhänge anderer Karten nicht begehbar werden. ARCTIC2 ohne Navmesh-Kantenfehler.
- **Gegner frieren im Kampf nicht mehr ein:** Wer sein Ziel verloren hat und es wieder sieht (auch auf dem Rückweg zum
  Posten oder in der Ruhephase), nimmt das Gefecht sofort neu auf, statt bis zu 25 s geduckt stehen zu bleiben – wie der
  Kopf des Original-Kampfautomaten. Ohne Sichtkontakt bleibt die Original-Wartezeit.
- **Funkgerät für Artillerie/Luftangriff (Mehrspieler):** Das Funkgerät liegt jetzt auf zu Fuß erreichbarem Boden statt
  auf Dächern über der Original-Funkstelle, steht mit dem Modell sichtbar auf dem Boden und lässt sich per Benutzen
  aufnehmen. Auf Karten mit unsichtbarer Kartengrenze (Arena-Karten) und auf Zonenkarten erscheint es jetzt überhaupt;
  der Server meldet bei Kartenstart, wann es abgeworfen wird bzw. dass die Karte keine Unterstützung zulässt.
- **Test AFRICA1-Verteidiger:** Ein Verteidiger, der nach dem Alarm laut Originalskript zu seinem Alarmposten läuft, gilt
  jetzt auch im Dauerfeuer-Test als alarmiert (wie bereits im Alarmtest).
- **Mehrspieler-Tests stabiler:** Fallschadentest ohne Aufwärmphase (deren Ende stellte den Client mitten im Sturz neu
  auf). Funkgerättest: Client prüft die Erreichbarkeit erst nach fertigem Laufnetz, die Zielvorschau wird an der
  tatsächlichen Kamerablickrichtung ausgerichtet und bei verdeckter Sicht ein anderer Standort gewählt.
- **Werkzeuge für Linux:** `tools/user/hd2_menu.sh` – das Werkzeugmenü (Original-Installation suchen/prüfen, Spieldaten
  exportieren, Filme, Hochskalieren, Status, Starten) jetzt auch für Linux, Aufruf `bash tools/user/hd2_menu.sh`.
  Nutzt System-Python 3.10–3.14 in einer eigenen venv und das System-ffmpeg. Die Konverter finden Original-Archive
  unabhängig von Groß-/Kleinschreibung.

**EN**
- **Recoil as in the original:** Each shot kicks the view once by the original offset (upwards, slightly sideways) and it
  stays there – no recovery. The additional, estimated view kick is gone for hand-held and shoulder weapons.
- **Fixed gun emplacements:** MG and flak emplacements now aim the barrel along the muzzle axis (as mounted vehicle guns
  since 0.11.9); elevation limits count from the barrel's rest position. AI gunners with a short fire order (NORMANDY
  flak) now fire at least one shot instead of none. The tank test now measures the mounted gun's traverse against its rest
  position relative to the hull (like the original limit).
- **Stairs in the AI walk mesh:** The lighthouse spiral staircase (NORMANDY, NORMANDY_MP) is now connected to the
  navigation mesh – maps with spiral stairs are baked with layer partitioning, because the previous partitioning
  produced a self-overlapping region for the spiral. The steep church tower stairs in CZECH4/CZECH5 are walkable via a
  substitute ramp. CZECH3: the stair soffit no longer counts as a substitute ramp, soldiers walk on the treads again.
  Downward-wound original collision floors now enter the walk mesh (NORMANDY2_MP_ZONE upper floors, CZECH2_MP_ZONE now
  166 instead of 109 of 170 points reachable) – only on these two maps, so ceilings and overhangs of other maps do not
  become walkable. ARCTIC2 without navmesh edge errors.
- **Enemies no longer freeze in combat:** An enemy who lost his target and sees it again (also on the way back to his
  post or while resting) resumes the fight at once instead of crouching in place for up to 25 s – like the head of the
  original combat state machine. Without line of sight the original waiting time remains.
- **Radio for artillery/air strike (multiplayer):** The radio now lies on ground reachable on foot instead of on roofs above
  the original radio spot, its model sits visibly on the ground and it can be picked up with Use. It now appears at all on
  maps with an invisible map border (arena maps) and on zone maps; at map start the server announces when it will be
  dropped or that the map does not allow support.
- **AFRICA1 defender test:** A defender who, per the original script, runs to his alarm post after the alarm now also
  counts as alarmed in the sustained-fire test (as already in the alarm test).
- **More stable multiplayer tests:** Fall damage test without warm-up (its end respawned the client mid-fall). Radio test:
  the client checks reachability only once its walk mesh is ready, aims the target preview along the actual camera
  direction and picks another spot if the view is blocked.
- **Tools for Linux:** `tools/user/hd2_menu.sh` – the tools menu (find/check the original installation, export game data,
  movies, upscaling, status, launch) now also for Linux, run with `bash tools/user/hd2_menu.sh`. Uses system Python
  3.10–3.14 in a private venv and the system ffmpeg. The converters find original archives regardless of letter case.

## 0.11.9 (21.11.2026)

**DE**
- **AFRICA2 – Fahrspur sichtbar:** Die hochskalierten Sand-/Spurtexturen hatten die Struktur weggeglättet (Reifenspuren der
  Strecke kaum erkennbar). Die Texturprüfung lehnt jetzt KI-Fassungen mit starkem Kontrastverlust ab; das Spiel nimmt dafür
  die Originaltextur (betrifft auch andere Karten mit demselben Fehler).
- **AFRICA2 – angreifende Flugzeuge:** Wenderate im Anflug wie im Original 0,4 rad/s statt geschätzter 0,9 rad/s – die
  Bf 109 drehen langsamer und greifen deutlich seltener an.
- **AFRICA2 – Leichen/Gegnerbestand:** `HUMAN_Kill` tötet wie im Original sofort (vorher Angriffsauftrag); die fünf
  Leichen am Lager standen dadurch als lebende Gegner herum. Alle 32 Figuren aus den Originaldaten sind vorhanden.
- **AFRICA2 – Gegner nach der ersten Kurve:** Gegner sahen einen Trupp im Fahrzeug nie, weil die eigene Karosserie des
  Ziels jeden Sichtstrahl verdeckte. Jetzt erkennen sie Jeep-/Lkw-Besatzungen; das MG-Nest besetzt bei Alarm das MG 42
  und schießt wie im Originalskript.
- **Bordwaffen im Trupp:** Auch am Bordwaffensitz gilt „Feuer halten bis zum ersten Befehl“; nach der Freigabe (z. B. Taste K)
  feuert der Kamerad vom Sitz. Die Freigabe bleibt beim Ein- und Umsteigen erhalten (Test ergänzt).
- **Flak 38 auf dem Opel Blitz:** Die Rohrachse wurde aus dem Versatz des Rohr-Frames berechnet und zeigte rund 45° nach
  unten. Das Geschütz lief deshalb in den Höhenanschlag, und die Schüsse verließen die Mündung neben dem Rohr. Jetzt folgt
  die Achse dem Mündungspunkt (SHDUM) des Originalmodells; Rohr, Visier und Schuss stimmen überein. Der neue Test
  `test_mounted_guns` prüft alle Bordwaffen auf Fahrzeugen aller Karten: Befestigung, Mündung, Richten und Treffer auf ein
  stehendes Ziel.
- **Scharfschütze trifft wieder (Einzel- und Mehrspieler):** Der Original-Rückstoß wurde bisher auf jede Kugel gerechnet.
  Im Original verstellt er nach dem Schuss nur die Blickrichtung; die Kugel fliegt mit der normalen Streuung dorthin, wohin
  das Absehen zeigt. Mit Zielfernrohr wich jede Kugel bisher bis etwa 2° nach oben ab, ab 50 m ging fast jeder Schuss
  vorbei. Gemessen mit zwei Spielprozessen und der Klasse Scharfschütze auf 20–150 m: vorher 10 von 96 Treffern, jetzt
  93 von 96 (Rumpf angezielt, stehend/hockend/liegend). Der alte Stand ist mit `--recoil_bullet=1` abrufbar.
- **Mehrspieler – Verzugsausgleich:** Der Server prüft Schüsse von Clients jetzt gegen die Lage, die der Schütze gesehen hat
  (Ping + Darstellungsverzögerung, höchstens 350 ms). Vorher zielte man online auf eine bewegte Figur, die beim Server schon
  weiter war. Gemessen bei 120 ms Ping und einem quer laufenden Ziel: vorher 1 von 8 Treffern bestätigt, jetzt 5 von 8.
  Neuer Test `test_mp_sniper` (Host und Client, dediziert mit künstlichem Verzug als `test_mp_sniper_online`).

**EN**
- **AFRICA2 – visible track:** The upscaled sand/track textures had smoothed away their detail (the route's tyre tracks were
  barely visible). The texture check now rejects AI versions with strong contrast loss; the game falls back to the original
  texture (also fixes other maps with the same defect).
- **AFRICA2 – attacking aircraft:** Turn rate on approach is now 0.4 rad/s as in the original instead of an estimated
  0.9 rad/s – the Bf 109s turn more slowly and attack much less often.
- **AFRICA2 – corpses/enemy roster:** `HUMAN_Kill` now kills instantly as in the original (previously an attack order); the
  five corpses at the camp were standing around as live enemies. All 32 figures from the original data are present.
- **AFRICA2 – enemies after the first bend:** Enemies never saw a squad riding in a vehicle because the target's own body
  blocked every line of sight. They now detect jeep/truck crews; the MG nest mans the MG 42 on alarm and fires as in the
  original script.
- **Vehicle guns in the squad:** "Hold fire until the first order" also applies on a vehicle weapon seat; once released
  (e.g. key K) the squad mate fires from the seat. The release is kept when boarding or switching seats (test added).
- **Flak 38 on the Opel Blitz:** The bore axis was taken from the offset of the barrel frame and pointed about 45° downwards.
  The gun ran into its elevation stop and shots left the muzzle away from the barrel. The axis now follows the muzzle
  point (SHDUM) of the original model, so barrel, sight and shot match. The new test `test_mounted_guns` checks every
  vehicle-mounted gun on all maps: mounting, muzzle, aiming and a hit on a stationary target.
- **Sniper hits again (single and multiplayer):** The original recoil was applied to every bullet. In the original it only
  shifts the view direction after the shot; the bullet flies with the normal spread to where the reticle points. With a
  scope every bullet used to deviate up to about 2° upwards, so almost every shot beyond 50 m missed. Measured with two game
  processes and the sniper class at 20–150 m: before 10 of 96 hits, now 93 of 96 (aiming at the torso, standing/crouched/
  prone). The old behaviour is available with `--recoil_bullet=1`.
- **Multiplayer – lag compensation:** The server now checks client shots against the position the shooter actually saw
  (ping + display delay, at most 350 ms). Before, online players aimed at a moving figure that was already further along on
  the server. Measured at 120 ms ping with a target walking sideways: before 1 of 8 hits confirmed, now 5 of 8.
  New test `test_mp_sniper` (host and client; dedicated with simulated delay as `test_mp_sniper_online`).



## 0.11.8 (19.11.2026)

**DE**
- **Schießstand als Testkarte im Einzelspieler:** „Schießstand (Test)“ steht unter EINZELSPIELER › EINZELMISSION bei den
  Übungseinsätzen und startet direkt mit Briefing und Übungsausrüstung; Kampagnenstand bleibt unberührt.
- **Missionsliste mit Bildlauf:** lange Einzelmissions-/Kampagnenlisten laufen nicht mehr aus dem Bild, sondern lassen sich
  scrollen; die gewählte Mission wird sichtbar gehalten.

**EN**
- **Shooting range as a test map in single player:** "Schießstand (Test)" is listed under SINGLE PLAYER › SINGLE MISSION
  with the practice missions and starts directly with briefing and practice equipment; campaign progress is untouched.
- **Scrollable mission list:** long single-mission/campaign lists no longer run off the screen but scroll; the selected
  mission is kept visible.



## 0.11.7 (18.11.2026)

**DE**
- **Testkarte Bavaria:** Panorama-Ring rund um die Karte, Dorf und Werk in der Ferne, Blickschneise, Stollen ausgebaut,
  Leitern nur noch per Benutzen-Taste; Treibstofftanks in Afrika 1 mit Kollision.
- **Rückstoß/KI-Zielfehler nach Original-Waffenart:** Waffenart und -klasse kommen jetzt aus der Original-Gegenstandstabelle
  (belegt): Zielfernrohrgewehre haben den vollen Original-Rückstoß (Faktor 1,0 statt 0,4), die Doppelflinte zählt als
  Art 3 (0,3); KI-Zielfehler: MGs/BAR wie Original Klasse 4, MP 44 ohne MP-Zuschlag.
- **Skript-Scheinfeuer (HUMAN_IllFire) wie im Original:** diese Geschosse fliegen durch Figuren, Fahrzeuge und Objekte und
  treffen nur die Umgebung (Inszenierungen in Alpen, Arktis, Normandie, Tschechien, Afrika).
- **Tag-/Nachtwechsel je Spielmodus:** neue Server-Regel „T/N MODI“ (Konsole/Config `daynightmodes`, Bitmaske:
  1 Deathmatch, 2 Team-Deathmatch, 4 Besetzung, 8 HD2-Aufgaben, 16 Kooperativ; Standard 31 = alle, also wie bisher).
  Wirkt zusammen mit `daynight` auf allen MP-Karten; im LAN-/Internet-Servermenü, im Konfigurationsmenü des dedizierten
  Servers und in der SPIEL-INFO. Protokoll unverändert (DH2-LAN-6).
- **Lichtstimmung je Grafikstufe geprüft:** Vergleichsbilder aller fünf Stufen (Himmel/Horizont/Boden, mittlere
  Helligkeit und Farbe gegen Stufe Hoch) für mehrere Karten; Normandy 3: Schwimmtest im Fluss ergänzt. Behoben:
  Originalkarten waren auf Ultra/4K Ultra 7–58 % dunkler als auf Hoch (globale Beleuchtung SDFGI verdrängte das
  Umgebungslicht); dort bleibt SDFGI jetzt aus, Abweichung höchstens 6 %.
- **Online-Rangliste:** neue Spalte „BOTS“ mit den Abschüssen von KI-Soldaten; „KILLS“ zählt nur Spielerabschüsse.
- **Einschusslöcher besser erkennbar:** größer (12 cm statt 6 cm), mit fast schwarzem Kern, dunklem ausgefranstem Rand
  und weichem Schmauchhof, zufällig gedreht; volle Deckkraft auf Schnee, Holz, Metall und Stein, ohne Ausblenden auf
  Entfernung (auch im Zielfernrohr). Bis zu 160 Löcher/Brandflecken gleichzeitig, die ältesten verschwinden. Gilt für
  eigene, KI- und Netzschüsse (Einzel- und Mehrspieler).
- **Minikarte als Server-Option:** neue Regel „MINIKARTE“ im LAN-/Internet-Servermenü, Konsole/Config `minimap 0/1`,
  Standard aus. Eingeschaltet erscheint die Minikarte links unten direkt über den Spielersymbolen und ersetzt den Kompass;
  ausgeschaltet bleibt der Kompass wie bisher. Die Regel wird mit den übrigen Serverregeln übertragen (Protokoll
  unverändert, ältere Clients bleiben kompatibel) und in der SPIEL-INFO angezeigt.
- **Große Karte (M) mit Markierungen wie die Minikarte:** eigene Position mit Blickrichtung, Verbündete (nur in
  Teammodi) und kurz (2,5 s) die Lage schießender Gegner – Schalldämpferwaffen bleiben verborgen; Zuschauer sehen die
  Sicht des beobachteten Spielers, mit freier Kamera keine Marken. Im Mehrspieler öffnet M jetzt auch in Deathmatch
  und Team-Deathmatch eine Übersichtskarte (mit Spawnzonen wie bisher die Spawnzonen-Karte). Die taktische Karte im
  Einzelspieler zeigt den aktiven Soldaten als Pfeil und gehörte oder gesehene schießende Gegner auf dieselbe Weise.
  Unabhängig von der Server-Regel „MINIKARTE“; Protokoll unverändert.
- **Schießstand:** neue Übungskarte „Schießstand (Test)“ mit Bahnen auf 3, 7, 10, 25, 50, 100, 200 und 300 m. Auf jeder
  Bahn steht ein unverwundbarer Dummy (echte Soldatenfigur mit allen Trefferzonen), Treffer werden nur protokolliert.
  Dazu eine optionale Prüfreihe für Balance-Änderungen: alle Handwaffen bis 50 m, Gewehre/Karabiner und
  Zielfernrohrwaffen bis 300 m, jede Körperzone, stehend/hockend/liegend, gezoomt und ungezoomt; Bericht mit Zone,
  Abweichung in cm und Schaden.
- **Zielfernrohr eingeschossen:** Schüsse durch das Zielfernrohr treffen im Einzelspieler jetzt die Zone unter dem
  Absehen (vorher fiel die Kugel auf 100/200/300 m rund 10/39/86 cm darunter; ein Kopfschuss auf 300 m traf das Bein
  oder ging vorbei). Neue Einstellung `scope_zero` (Standard an, aus = bisheriges Verhalten). Im Mehrspieler gibt es
  keinen Zielfernrohr-Ausgleich – die Kugel fällt dort realistisch (für Client, Host und Server-KI gleich).
- **Schadensabfall der Gewehre realistischer:** Gewehre, Karabiner, Zielfernrohrwaffen, MGs und StG 44 verlieren auf
  Entfernung nur noch halb so schnell Schaden wie in der Originaltabelle und behalten mindestens 60 % ihres
  Grundschadens. Ein Kopftreffer mit dem Gewehr bleibt auf 300 m tödlich (z. B. Lee-Enfield 125 statt 2,5), ein
  Rumpftreffer wirkt deutlich (25 statt 0,5). Pistolen und MPs fallen weiter stark ab wie im Original. Einzel- und
  Mehrspieler gleich.
- **Streuung nach Haltung festgelegt:** stehend streuen Waffen etwas mehr als hockend, hockend mehr als liegend (Faktor
  1 / 0,75 / 0,5; das Original kennt keinen Haltungsfaktor) – für Spieler und KI gleich, im Einzel- und Mehrspieler; der
  Schießstand prüft die Reihenfolge.
- **Dedizierter Server hängt nicht mehr:** KI-Soldaten liefen nach einem Karten- oder Rundenwechsel in eine
  Endlosschleife (Wahrnehmung über bereits gelöschte Soldaten), die den Speicher füllte; außerdem blieb der Server stehen,
  wenn zwei Kartenwechsel kurz nacheinander kamen (Rundenende und `nextmap`/Abstimmung). Beides behoben; Langlauf über
  2 Stunden ohne Hänger und ohne Speicheranstieg über die Runden (`docs/status/b0117_server_soak.md`).
- **Dedizierter Server im Langlauf stabil:** Rauswurf, Ablehnung und Gast-Zeitlimit trennen einen Spieler jetzt nur
  noch einmal und nur, solange er verbunden ist (vorher eigene Verzögerungen mit `disconnect_peer`, die nach dem Gehen
  erneut trennten – Fehlerschleife). Beim Verlassen werden alle Spielertabellen des Servers geleert (Generationen,
  Leichenlagen, Lebenspunkte, Respawn-Zeiten, Admin-Fehlversuche), die Anmeldetabellen bei jedem Neustart; Test- und
  Diagnoselisten sind begrenzt. Neue Server-Option `--mem_log_s=<s>` schreibt regelmäßig eine Zeile MEMSTAT
  (Speicher, Objekt-/Knotenzahl, Tabellengrößen). Neuer Langlauftest mit wiederholtem Beitreten, Verlassen, Rauswurf
  und Kartenwechsel (kurz in `-Full`, über 2 Stunden mit `-Only test_dedicated_soak_long`). Protokoll unverändert.
- **Soldatenprofil beim Masterserver:** Der Client lädt nach der Anmeldung sein Soldatenprofil hoch (Name, Figur und
  Klasse aus dem SPIELER-SETUP; `PUT /v1/accounts/me/soldiers/{id}`, signiert mit dem Kontoschlüssel, Versionsstand
  `rev`) und aktualisiert es, sobald Klasse oder Figur geändert werden. Vorher wurde nie ein Profil gesendet. Anmeldung
  und Profil-Upload erscheinen im Log (`MASTER: Login ok`, `MASTER: Soldatenprofil gespeichert`).
- **Abschüsse in der Rangliste:** geprüft – der Rundenbericht meldet Abschüsse menschlicher Gegner als `kills` und
  Abschüsse von KI-Soldaten getrennt als `ai_kills` (wie im Master-Protokoll festgelegt). Wer nur KI-Soldaten
  ausschaltet, hat daher `kills` 0; die KI-Abschüsse zählen in `ai_kills` und in die Erfahrung.
- **KI auf Treppen und Bot-Festhängen:** Treppen der Karten werden jetzt automatisch erkannt und als begehbare Fläche ins
  Navigationsnetz übernommen (nur für die Wegsuche, keine neue Kollision). Viele Obergeschosse, Podeste und Dächer sind
  damit für KI-Soldaten erreichbar (Einzel- und Mehrspieler). KI-Soldaten im Mehrspieler bleiben nicht mehr dauerhaft
  hängen: ein misslungener Kletterversuch setzt die Abhilfe nicht mehr zurück, der Notversatz sucht freie Punkte in der
  Nähe, danach beginnt die Abhilfe von vorn (vorher bis über 2 Minuten am selben Fleck).
- **Navigationsnetz am Treppenfuß:** das Netz lag vor vielen Treppen 0,5–0,6 m über dem Boden, KI-Wege endeten dort.
  Die Höhe wird jetzt nur an den Treppenfüßen auf den Boden korrigiert (kein feineres Netz für die ganze Karte, gleiche
  Polygonzahl und Wegsuch-Leistung).
- **KI-Soldaten laufen menschlicher:** Wege führen nicht mehr stur auf der kürzesten Linie. Je Karte entstehen
  Wegpunkte aus Zonen, Spawnplätzen, Aufgabenorten und dem Navigationsnetz; Bots nehmen bei geringem Umweg oft einen
  davon mit und laufen leicht versetzt, so dass mehrere Bots verschiedene Wege zum selben Ziel nehmen. Bei bekannter
  Feindlage bleibt die Deckungsroute. Nur Server, Protokoll unverändert.
- **Notversatz festhängender Bots sicherer:** der Versatz geht höchstens 4 m zur Seite und 2,5 m in der Höhe, nur auf
  echten Boden und nur dorthin, von wo das Ziel weiter erreichbar ist (vorher konnte ein Bot durch die Welt fallen oder
  in eine Senke ohne Weg gesetzt werden). Seitlich versetzte Laufpunkte müssen direkt über das Netz erreichbar sein.
- **Treppen und Leitern für KI-Soldaten:** zwei Original-Treppen, an denen Soldaten hängen blieben (CZECH1, NORMANDY
  Mehrspieler), haben jetzt eine unsichtbare Ersatzrampe wie die Originaltreppen. Mehrteilige Leitern an Türmen werden
  von der KI am Stück geklettert. KI-Soldaten, die zwischen zwei Punkten hin und her pendeln, planen neu oder werden ein
  Stück weitergesetzt.
- **Online wie LAN:** Eine Beförderung über den Masterserver (gewertete Online-Runde) wird jetzt wie im LAN auch den
  übrigen Spielern gemeldet („… wurde befördert zu …“), nicht nur dem Beförderten. Die Rang-Anzeige nutzt dieselbe
  Bedingung wie Rangmeldung und Rundenbericht (Master-Dienstgrad nur auf offiziellen Internet-Servern, sonst
  Original-Rang). Spawn-Schutz und die übrigen Mehrspielerregeln gelten im LAN und online gleich (geprüft).
  Protokoll unverändert.
- **Tastenbelegung geprüft:** beide Standardbelegungen ohne Doppelbelegung, Umbelegen einer unbelegten Aktion auf eine
  belegte Taste lässt keine Doppelbelegung zurück, Speichern/Laden/Zurücksetzen vollständig getestet.
- **LAN-Menü im Original-Look:** LAN-Serverliste und SERVER ERSTELLEN erscheinen ausschließlich als Original-Bildschirme
  (Grafiken zur Laufzeit aus der eigenen Installation); neuer Prüflauf mit Kontrollbildern.
- **Treffsicherheit der Gegner wie im Original (Einzelspieler-Originaleinsätze):** Der Zielfehler der KI folgt jetzt der
  Original-Formel: seitliche Abweichung abhängig vom Wert „Schießen“, der eigenen Haltung und Bewegung, der Zeit seit
  der Zielaufnahme und der Waffenart, auf „leicht“ doppelt und auf „normal“ 1,5-fach so groß. Granaten der KI landen je
  nach „Schießen“ bis zu einige Meter neben dem Ziel. Die bisherige eigene Fehlerformel gilt nur noch für Übungseinsätze
  und Mehrspieler-Bots (`--orig_aim=0` schaltet zurück).
- **Lippensynchronität:** geprüft und abgeschlossen; Kontrollbilder auch aus einer Zwischensequenz in Nordafrika.
- **Afrika 6 „Raubvögel“ (Bordschützen in der Ju 88) überarbeitet:** jeder Sitz ist jetzt ein eigener MG-Stand nach dem
  Originalmodell – das MG schwenkt sichtbar innerhalb der Original-Grenzen, die Ego-Kamera sitzt am Original-Kamerapunkt
  des MG und blickt in Laufrichtung, die 3. Person nutzt den Original-Kamerapunkt des Sitzes, der Blick bleibt beim
  Kurvenflug am MG. Geschosse starten an der Mündung, treffen die eigene Ju 88 nicht mehr und das MG zieht beim Dauerfeuer
  nicht mehr vom Ziel weg (vorher trafen nur wenige Schüsse, Abschüsse waren kaum möglich). KI-Kameraden schießen selbst
  auf Jäger im Schwenkbereich (ihre Treffer zählen wie im Original nur begrenzt). Jäger zeigen beim Angriff Leuchtspuren,
  stürzen in Flugrichtung ab; die Ju 88 stürzt bei 0 Lebenspunkten ab, bevor die Mission endet.
- **Ju-88-Schützen sitzen in der Kanzel:** Die Bordschützen sitzen jetzt (Sitzhaltung, Arme unten) mit den Augen auf
  Höhe des Ringvisiers; vorher ragten Kopf und Arme des hockenden Schützen in der 3. Person aus der Kanzel.
- **Blutlachen auf Gras erkennbar:** Lachen reichen sichtbar unter der Leiche hervor und sind kräftiger rot (vorher
  dunkelrot auf dunklem Gras fast unsichtbar). Blutflecken werden nicht mehr als gestreckte Streifen auf Wandfüße und
  Kanten quer zur Fläche projiziert.
- **Waffen toter Soldaten liegen flach:** Nach dem Zur-Ruhe-Kommen der Leiche liegt das Gewehr neben der Hand auf dem
  Boden, statt senkrecht aus dem Körper zu ragen (Einzel- und Mehrspieler, auch bei späterem Beitritt).
- **Schwimmen ohne Waffe:** Beim Schwimmen sind Hand- und Rückenwaffe ausgeblendet – vorher ragte nur die Waffe aus dem
  Wasser. Gilt auch für Mitspieler im Mehrspieler.
- **Kameraden warten auf den ersten Befehl:** In Einzelspieler-Originalmissionen und Übungseinsätzen halten die
  KI-Kameraden zu Beginn ihre Position mit „Feuer halten“ und schießen bis zum ersten Befehl auch dann nicht, wenn sie
  Gegner sehen oder beschossen werden. Jeder Befehl (Folgen, Halten, Feuer frei, Angriff, Aufgaben aus dem Befehlsmenü)
  hebt das auf. Haltung wie der gesteuerte Soldat. Bisheriges Verhalten (Halten mit Feuer frei) per Startoption
  `--squad_start=legacy`.

**EN**
- **Test map Bavaria:** panorama ring around the map, village and works in the distance, sight corridor, tunnel extended,
  ladders only via the use key; fuel tanks in Africa 1 now have collision.
- **Squad mates wait for the first order:** In single-player original missions and practice missions the AI squad mates
  start by holding their position with “Hold fire” and do not shoot before the first order, even when they see enemies
  or come under fire. Any order (follow, hold, fire at will, attack, tasks from the command menu) lifts this. Stance
  copies the controlled soldier. Previous behaviour (hold with fire at will) via the start option `--squad_start=legacy`.
- **Africa 6 “Birds of Prey” (Ju 88 gunners) reworked:** every seat is now its own gun mount based on the original model –
  the MG visibly traverses within the original limits, the first-person camera sits at the MG's original camera point
  and looks down the barrel, third person uses the seat's original camera point, and the view stays on the gun while the
  aircraft turns. Bullets leave the muzzle, no longer hit the own Ju 88, and sustained fire no longer pulls the gun off
  target (before, only a few rounds hit and kills were hardly possible). AI gunners fire at fighters within their arc
  (their hits count only to a limited extent, as in the original). Fighters show tracers while attacking and crash in
  their direction of flight; the Ju 88 crashes at 0 hit points before the mission ends.
- **Recoil/AI aim error by original weapon type:** weapon type and class now come from the original item table
  (verified): scoped rifles get the full original recoil (factor 1.0 instead of 0.4), the double-barrel shotgun counts as
  type 3 (0.3); AI aim error: MGs/BAR use original class 4, MP 44 without the SMG penalty.
- **Scripted fake fire (HUMAN_IllFire) as in the original:** these bullets pass through characters, vehicles and objects and
  only hit the environment (staged scenes in the Alps, Arctic, Normandy, Czech and Africa missions).
- **Day/night cycle per game mode:** new server rule "T/N MODI" (console/config `daynightmodes`, bit mask:
  1 deathmatch, 2 team deathmatch, 4 occupation, 8 HD2 objectives, 16 cooperative; default 31 = all, i.e. unchanged).
  Works together with `daynight` on all MP maps; available in the LAN/Internet server menu, the dedicated server
  configuration and GAME INFO. Protocol unchanged (DH2-LAN-6).
- **Lighting mood per graphics level checked:** comparison images of all five levels (sky/horizon/ground, mean
  brightness and colour against level High) for several maps; Normandy 3: swimming test in the river added. Fixed:
  original maps were 7–58 % darker on Ultra/4K Ultra than on High (SDFGI global illumination replaced the ambient
  light); SDFGI now stays off there, deviation at most 6 %.
- **Online leaderboard:** new "BOTS" column with kills of AI soldiers; "KILLS" counts player kills only.
- **Bullet holes easier to see:** larger (12 cm instead of 6 cm), with a near-black core, dark ragged rim and a soft
  soot halo, randomly rotated; fully opaque on snow, wood, metal and stone and no fading with distance (also through
  scopes). Up to 160 holes/scorch marks at once, oldest are removed. Applies to own, AI and network shots (single and
  multiplayer).
- **Minimap as a server option:** new rule "MINIKARTE" in the LAN/Internet server menu, console/config `minimap 0/1`,
  off by default. When enabled, the minimap is shown bottom-left directly above the player icons and replaces the
  compass; when disabled the compass stays as before. The rule is sent with the other server rules (protocol unchanged,
  older clients stay compatible) and shown in GAME INFO.
- **Large map (M) with the same markers as the minimap:** your own position with view direction, allies (team modes
  only) and, briefly (2.5 s), the position of enemies who fire – silenced weapons stay hidden; spectators see the view
  of the observed player, free camera shows no markers. In multiplayer, M now also opens an overview map in deathmatch
  and team deathmatch (with spawn zones it is the spawn zone map as before). The single player tactical map shows the
  active soldier as an arrow and heard or seen firing enemies the same way. Independent of the server rule
  "MINIKARTE"; protocol unchanged.
- **Shooting range:** new practice map "Schießstand (Test)" with lanes at 3, 7, 10, 25, 50, 100, 200 and 300 m. Each
  lane has an invulnerable dummy (real soldier figure with all hit zones); hits are only logged. Plus an optional test
  series for balance changes: all small arms up to 50 m, rifles/carbines and scoped weapons up to 300 m, every body
  zone, standing/crouching/prone, zoomed and unzoomed; report with zone, offset in cm and damage.
- **Zeroed scopes:** shots through a scope now hit the zone under the reticle in single player (before, the bullet
  dropped about 10/39/86 cm below it at 100/200/300 m; a head shot at 300 m hit the leg or missed). New setting
  `scope_zero` (on by default, off = previous behaviour). In multiplayer there is no scope compensation – the bullet
  drops realistically there (same for client, host and server bots).
- **Rifle damage falloff more realistic:** rifles, carbines, scoped rifles, machine guns and the StG 44 now lose damage
  over distance only half as fast as in the original table and keep at least 60 % of their base damage. A head shot
  with a rifle stays lethal at 300 m (e.g. Lee-Enfield 125 instead of 2.5), a torso hit clearly hurts (25 instead of
  0.5). Pistols and SMGs keep the original strong falloff. Same in single and multiplayer.
- **Spread by stance confirmed:** weapons spread a little more standing than crouching, and more crouching than prone
  (factor 1 / 0.75 / 0.5; the original has no stance factor) – same for players and AI, in single and multiplayer; the
  shooting range checks the order.
- **Dedicated server no longer hangs:** after a map or round change, bots ran into an endless loop (perception over
  already deleted soldiers) that filled memory; the server also froze when two map changes came shortly after each other
  (round end and `nextmap`/vote). Both fixed; soak run over 2 hours without hangs and without memory growth across rounds
  (`docs/status/b0117_server_soak.md`).
- **Dedicated server stable in long runs:** kicks, rejections and the guest timeout now drop a player only once and
  only while still connected (before, separate delayed `disconnect_peer` calls dropped again after the player had left –
  error loop). Leaving clears all per-player server tables (generations, corpse poses, health, respawn times, admin
  login failures), the auth tables are cleared on every restart, and test/diagnostic lists are bounded. New server
  option `--mem_log_s=<s>` prints a periodic MEMSTAT line (memory, object/node count, table sizes). New soak test with
  repeated join, leave, kick and map change (short in `-Full`, over 2 hours with `-Only test_dedicated_soak_long`).
  Protocol unchanged.
- **Soldier profile on the master server:** after logging in, the client uploads its soldier profile (name, figure
  and class from PLAYER SETUP; `PUT /v1/accounts/me/soldiers/{id}`, signed with the account key, revision `rev`) and
  updates it whenever class or figure change. Before, no profile was ever sent. Login and profile upload are logged
  (`MASTER: Login ok`, `MASTER: soldier profile saved`).
- **Kills in the ranking:** checked – the match report sends kills of human opponents as `kills` and kills of AI
  soldiers separately as `ai_kills` (as defined by the master protocol). Players who only kill AI soldiers therefore
  have `kills` 0; those kills count in `ai_kills` and towards experience.
- **AI on stairs and bot stuck fixes:** map stairs are now detected automatically and added to the navigation mesh as
  walkable surface (path finding only, no new collision). Many upper floors, landings and roofs are now reachable for AI
  soldiers (single and multiplayer). Multiplayer AI soldiers no longer stay stuck indefinitely: a failed climb attempt no
  longer resets the recovery, the emergency nudge searches free points nearby, and the recovery then starts over
  (before, bots could stand on the same spot for over 2 minutes).
- **Safer emergency nudge for stuck bots:** the nudge moves at most 4 m sideways and 2.5 m vertically, only onto real
  ground and only to spots from which the goal stays reachable (before, a bot could fall through the world or be put into
  a dip without a path). Lateral route offsets must be directly reachable over the navigation mesh.
- **Navigation mesh at stair feet:** in front of many stairs the mesh was 0.5–0.6 m above the ground and AI paths ended
  there. The height is now corrected to the ground only at stair feet (no finer mesh for the whole map, same polygon
  count and path search performance).
- **More human bot movement:** routes no longer follow the shortest line rigidly. Per map, waypoints are built from
  zones, spawn slots, objective locations and the navigation mesh; with a small detour bots often pass one of them and
  walk slightly offset, so several bots take different routes to the same goal. With a known enemy position the cover
  route stays. Server only, protocol unchanged.
- **Stairs and ladders for AI soldiers:** two original stairs where soldiers got stuck (CZECH1, NORMANDY multiplayer)
  now have an invisible replacement ramp like the original stairs. Multi-part ladders on towers are climbed by the AI
  in one go. AI soldiers oscillating between two points re-plan or are moved a short distance onward.
- **Online same as LAN:** a promotion from the master server (ranked online round) is now announced to the other
  players as well ("… was promoted to …"), like in LAN, not only to the promoted player. The rank display uses the same
  condition as the rank message and the match report (master rank only on official internet servers, otherwise the
  original rank). Spawn protection and the other multiplayer rules are the same in LAN and online (checked). Protocol
  unchanged.
- **Key bindings checked:** both default layouts have no duplicate keys, rebinding an unbound action to a used key no
  longer leaves a duplicate, saving/loading/reset fully tested.
- **LAN menu in the original look:** the LAN server list and CREATE SERVER are shown only as original screens (graphics
  loaded at runtime from your own installation); new check run with control images.
- **Enemy accuracy as in the original (single-player original missions):** AI aiming error now follows the original
  formula: sideways deviation depending on the "Shooting" value, own stance and movement, time since acquiring the
  target and weapon type; doubled on "easy" and ×1.5 on "normal". AI grenades land up to a few metres off target
  depending on "Shooting". The previous custom error formula remains only for practice missions and multiplayer bots
  (`--orig_aim=0` switches back).
- **Lip sync:** checked and completed; control images also from a cutscene in North Africa.
- **Ju 88 gunners sit inside the turret:** the gunners now sit (seated pose, arms down) with their eyes at the ring
  sight; previously head and arms of the crouching gunner stuck out of the canopy in third person.
- **Blood pools visible on grass:** pools now extend visibly from under the corpse and are a stronger red (previously
  dark red on dark grass was nearly invisible). Blood splats are no longer projected as stretched streaks onto wall bases
  and edges perpendicular to them.
- **Dead soldiers' weapons lie flat:** once the corpse comes to rest, the rifle lies on the ground next to the hand
  instead of sticking straight up out of the body (single and multiplayer, also for late joiners).
- **Swimming without a weapon:** hand and back weapons are hidden while swimming – previously only the weapon stuck
  out of the water. Also applies to other players in multiplayer.

## 0.11.6 (15.11.2026)

**DE**
- **Fallschaden wie im Original:** Gemessen wird vom höchsten Punkt des Flugs bis zur Landung. Bis 3 m kein Schaden,
  darüber steigt er linear (24 Lebenspunkte je Meter) bis höchstens 100; eine 100-LP-Figur stirbt ab etwa 7,2 m.
  Gilt im Einzelspieler für Spieler, Trupp und Gegner; Leitern, Klettern, Treppen und Rampen bleiben ohne Schaden.
  Im Mehrspieler (Regel Fallschaden) entscheidet der Server, der Kill-Feed nennt den Sturz als Ursache.
- **Zielen und Treffen:** In der 1. Person startet der Schuss wie im Original an der Kamera (Visierlinie) statt am Kopf;
  das Geschoss trifft dort, wo Bildmitte, Kimme/Korn oder Absehen hinzeigen (Geschossabfall wie im Original, mit
  „Präzises Zielen“ ausgeglichen). Pistolen-Visierung beim Zielen korrigiert: Korn liegt auf der Bildmitte, Lauf
  parallel zur Blickrichtung (vorher bei P08, Enfield .38, Typ 94 und Tokarew weit daneben, Colt schräg). Neue
  Testreihe für alle Visier- und Zielfernrohrwaffen in Einzel- und Mehrspieler.
- **Schrotflinte (Side by Side):** trifft ungezoomt wieder; wie im Original ein Geschoss mit der geringen Originalstreuung
  ohne zusätzliche Hüftstreuung (vorher bis 3° daneben).
- **Eigene Beine in der 1. Person:** Beim Blick nach unten sieht man nicht mehr durch die Oberschenkel auf den Boden
  (die abgeschnittene Beinkopie wird beidseitig gezeichnet).
- **Dedizierter Server – Kartenrotation über mehrere Spielstile:** Regeln, die noch dem Standard des vorherigen Stils
  entsprechen, folgen jetzt dem Stil der neuen Karte (z. B. Respawn auf Deathmatch-Karten, auch wenn die
  Konfiguration „style objectives“ enthält); vom Admin abweichend gesetzte Werte bleiben erhalten. Vorher konnten
  Spieler und KI-Soldaten auf solchen Servern nur zuschauen bzw. kamen nach dem Tod nicht zurück. Reiner Server-Fix,
  ältere Clients bleiben kompatibel. Das Server-Log nennt jetzt den Grund, warum ein Spieler nicht gespawnt wird.
- **KI-Wege ARCTIC2/NORWAY:** In den Treppenhäusern von ARCTIC2 fanden die Treppen-Verbindungen der KI keinen Anschluss
  an die Podeste – die Startinsel von Commando1 war für die KI abgetrennt. Verbindungen werden jetzt an das nächste
  Podest angeheftet und Rampenenden angebunden. Die Stahltreppen auf der Tirpitz (NORWAY) sind über reine
  Navigationsflächen (ohne Kollision) im Netz; die KI erreicht die oberen Plattformen.
- **Erfüllbarkeitslöser:** Strategie „leise“ schaltet Gegner, deren Skript selbst ein Ziel scheitern lässt, sofort aus
  (ARCTIC4: Offizier am U-Boot); zerstörbare Objekte, auf denen der Trupp steht, werden nicht mehr gesprengt.
- **Türteile und Türrahmen (ARCTIC2 und weitere Karten):** Lage-Ergänzungen der Originalszene (scene2.bin) für
  Modellteile werden jetzt übernommen: Türfenster mit Gitter hängen am beweglichen Türflügel und drehen mit (vorher
  blieb das Gitter im Rahmen stehen), falsch gedrehte Türzargen stehen wieder in ihrer Öffnung. Türabgleich im
  Mehrspieler unverändert.
- **Visiersicht im Fahrzeug im Breitbild:** Richtschützen- und Bordwaffensitze (Panzer, Halbketten …) zeigen das
  Sichtfeld wie im Original als 4:3-Ausschnitt; links und rechts (16:9, 16:10, 21:9) bzw. oben und unten (5:4) ist
  das Bild schwarz, statt am Visier vorbei in die Szene zu schauen. Vertikales Sichtfeld wie im Original, Einzel- und
  Mehrspieler gleich.

- **Hüftstreuung wie im Original:** Das Original kennt keinen eigenen Hüftanschlag-Zweig; alle Waffen mit Originalwert
  streuen aus der Hüfte jetzt genauso wie beim Zielen (vorher geschätzte 2,8–4,5°).
- **Leitern:** Einstieg im ganzen Spiel nur noch per Benutzen-Taste (vorher genügte Dagegenlaufen); KI unverändert.
- **Mehrspieler-Minikarte (neu, eigene Ergänzung):** genordete Karte am rechten Bildrand mit eigener Position und
  Blickrichtung; in Team-Spielstilen erscheinen lebende Verbündete in Teamfarbe (im Deathmatch hat niemand Verbündete).
  Gegner sind nur zu sehen, wenn sie schießen: eine Marke an der Schützenlage blendet in 2,5 s aus. Waffen mit
  Schalldämpfer verraten den Schützen nie. Zuschauer sehen die Karte des beobachteten Spielers. Keine Protokolländerung.
- **Bavaria:** Randbüsche ohne schwarzen Kern, Bäume im dichten Wald sauber geerdet; neuer Stollen vom MG42-Haus zum
  Antennenhaus und zum ersten Reihenhaus; nächtlicher Suchscheinwerferturm.
- **Testserver:** Die Startoption für unverwundbare Testspieler wirkt nur noch im Entwicklungs-Binary, nie im Release.
- **README:** Abschnitt „Kein 100 % Vanilla mehr“ gekürzt.
- **Ausblick 0.12:** Werkzeugmenü (Originaldaten-Konvertierung) auch für Linux geplant.

**EN**
- **Falling damage as in the original:** Measured from the highest point of the fall to the landing. No damage up to
  3 m, above that it rises linearly (24 health points per metre) up to a maximum of 100; a 100 HP figure dies from about
  7.2 m. Applies in single player to the player, squad and enemies; ladders, climbing, stairs and ramps cause no damage.
  In multiplayer (falling damage rule) the server decides, and the kill feed names the fall as the cause.
- **Aiming and hitting:** In first person the shot now starts at the camera (line of sight) as in the original instead
  of at the head; the bullet hits where the screen centre, iron sights or reticle point (bullet drop as in the
  original, compensated with "Precise aiming"). Pistol sights when aiming fixed: the front sight sits on the screen
  centre and the barrel is parallel to the view (previously far off for P08, Enfield .38, Type 94 and Tokarev, Colt
  tilted). New test series for all iron-sight and scoped weapons in single and multiplayer.
- **Shotgun (Side by Side):** hits again when firing from the hip; as in the original it fires one projectile with the
  small original spread and no extra hip spread (previously up to 3° off).
- **Own legs in first person:** Looking down no longer shows the ground through the thighs (the cut leg copy is now
  drawn double-sided).
- **Dedicated server – map rotation across several game styles:** Rules that still match the default of the previous
  style now follow the style of the new map (e.g. respawn on deathmatch maps even if the configuration contains
  "style objectives"); values set differently by the admin are kept. Previously players and AI soldiers on such servers
  could only spectate or did not come back after dying. Server-side fix only, older clients stay compatible. The server
  log now states why a player is not spawned.
- **AI paths ARCTIC2/NORWAY:** In the ARCTIC2 stairwells the AI's stair connections found no polygon on the landings, so
  Commando1's starting area was cut off for the AI. Connections are now attached to the nearest landing and ramp ends
  are joined. The steel stairs on the Tirpitz (NORWAY) are part of the navigation mesh via navigation-only surfaces
  (no collision); the AI reaches the upper platforms.
- **Completability solver:** The "quiet" strategy now immediately takes out enemies whose own script fails an objective
  (ARCTIC4: officer at the U-boat); destructible objects the squad is standing on are no longer blown up.
- **Door parts and door frames (ARCTIC2 and other maps):** Placement overrides of the original scene (scene2.bin) for
  model parts are now applied: door windows with grilles are attached to the moving door leaf and swing with it
  (previously the grille stayed in the frame), wrongly rotated door frames stand in their opening again. Multiplayer
  door sync unchanged.
- **Vehicle gunner view on wide screens:** Gunner and vehicle weapon seats (tanks, half-tracks …) show the view as a
  4:3 area as in the original; left and right (16:9, 16:10, 21:9) or top and bottom (5:4) are black instead of
  showing the scene past the sight. Vertical field of view as in the original, same in single and multiplayer.
- **Hip spread as in the original:** The original has no separate hip-fire branch; all weapons with an original value
  now spread from the hip exactly as when aiming (previously estimated 2.8–4.5°).
- **Ladders:** Climbing on is now done with the use key everywhere in the game (previously walking into them was
  enough); AI unchanged.
- **Multiplayer minimap (new, own addition):** north-up map at the right edge of the screen with your own position and
  facing; in team styles living allies appear in their team colour (in deathmatch nobody is an ally). Enemies only show
  up when they fire: a mark at the shooter's position fades out within 2.5 s. Weapons with a suppressor never reveal
  the shooter. Spectators see the map of the player they are watching. No protocol change.
- **Bavaria:** Edge bushes without a black core, trees in the dense forest properly grounded; new tunnel from the MG42
  house to the antenna house and the first terraced house; searchlight tower at night.
- **Test server:** The start option for invulnerable test players now only works in the development binary, never in
  a release.
- **README:** Section "No longer 100 % vanilla" shortened.
- **Outlook 0.12:** Tool menu (original data conversion) planned for Linux as well.


## 0.11.5 (14.11.2026)

**DE**
- **Stabilität dedizierter Server:** Endlosschleife der Bot-Navigation (Deckungssuche) behoben, doppeltes Trennen
  bereits getrennter Spieler und freigegebene Rückruf-Funktionen abgesichert; Langlauf mit 24 Bots ohne Hänger und ohne
  Speicherzuwachs.
- **Masterserver nicht erreichbar:** Das Spiel zeigt einen Hinweis (auch bei Serverfehlern/Überlastung), dass der
  Beitritt per IP trotzdem funktioniert (alle Sprachen).
- **Rangliste (online):** Die Profil-Anmeldung am Masterserver fand nie statt – behoben, dadurch werden Spiele wieder
  gewertet. Neuer Bildschirm **RANGLISTE** im Internet-Menü (signierte Abfrage, Blättern, eigenes Konto hervorgehoben).
  Online gilt nur noch der Master-Dienstgrad; Rundenrang-Meldungen nur im LAN.
- **Waffen:**
  - Zweibeinwaffen (u. a. Bren, DP, ZB 26, Typ 97) feuern in SP und MP **nur liegend**, mit Hinweis im HUD; die
    **BAR** bleibt stehend und hockend feuerbar. KI legt sich zum Feuern hin, der Server prüft die Regel.
  - **Zielfernrohr-Rückstoß** korrigiert (Faktor nach Original statt 1,0): Scharfschützengewehre schlugen bis zu 3°
    hoch und trafen dadurch schlecht.
  - Rückstoß je Waffenart nach Original; im Mehrspieler gelten wie im Original immer die vollen Werte.
- **Panzer:** Visiersicht (Fahrer/Schütze) ist Standard, V schaltet auf Verfolgerkamera; MG-Fadenkreuz zeigt auf den
  echten Treffpunkt.
- **Grafik:**
  - Gleiche Lichtstimmung auf allen Grafikstufen: **SSAO und Glow immer an** (nur die Qualität sinkt), fehlendes
    indirektes Licht und Volumennebel werden über Umgebungslicht und Nebel ausgeglichen.
  - Neuer Schneefall (weiche Flocken unterschiedlicher Größe, Wind, Taumeln, folgt der Kamera).
  - Arctic 1 (MP) dunkler und stimmiger; Mehrspielerkarten werden nachts nicht mehr aufgehellt.
  - Normandy 3 (MP): Wasser repariert.
- **Tag-Nacht-Wechsel im Mehrspieler für alle Karten** (LAN und Internet gleich), Serverregeln `daynight` (an/aus,
  Standard aus), `daynightstart` (Startstunde, −1 = Kartenstimmung) und `daynightcycle` (Minuten je 24 h); einstellbar
  im Server-Menü, Launcher/Config und Konsole, sichtbar in SPIEL-INFO. Einzelspieler bleibt bei der Originalstimmung.
- **Testkarte Bavaria:** Tag-/Nachtzyklus mit Sonne, Mond, Himmel und Nebel, Raumlicht, Laternen an Wegen und
  Haustüren, begehbare Obergeschoss-Fenster, größere Fernsicht mit Außenwald und Panorama.
- **KI-Wegsuche (B-010b):** Pfadsuche mit bis zu 65536 Polygonen statt 4096 – lange Wege auf großen Karten werden
  vollständig gefunden; zusätzliche Treppen-/Rampenverbindungen; Ausweichcode für Figuren außerhalb des Netzes entfernt.
- **Erfüllbarkeitsprüfung (B-032c):** Begleitfiguren im Löser geschützt, Zweigprüfung durch gezieltes Ausschalten
  einzelner Gegner.
- **Lippensynchronität (B-052)** für alle sprechenden Figuren nach den Original-Lippendaten.
- **Vögel und Fische (B-053)** aus den Originaldaten der Missionen.
- **Einstellungen:** Tastenmenü vollständig umbelegbar (Doppelbelegung wird getauscht, Rechtsklick löscht, Zurückblättern),
  ZURÜCK-Feld in den Grafikeinstellungen (Esc wirkt ebenso).
- **LAN-Menü** im Original-Aufbau wie der Internet-Serverbrowser.
- **Linux-Build (neu):** offizielles Paket für Linux x86_64 (`.tar.gz` mit Startskripten für Spiel und dedizierten
  Server); unter Linux bisher wenig erprobt. Filme werden unabhängig von Groß-/Kleinschreibung gefunden.
- **Eigener Körper in der 1. Person:** die Figur wirft weiter Schatten, beim Blick nach unten sind die Beine sichtbar;
  mit Zielfernrohr/Fernglas nur Schatten. Option SPIEL „KÖRPER IN 1. PERSON“ (Standard an).
- **Tests schreiben nicht mehr in echte Nutzerdateien** (bekannte Server, Favoriten, Filter, Kartenlisten, Schlüssel).

**EN**
- **Dedicated server stability:** fixed an endless loop in bot navigation (cover search), guarded against disconnecting
  already disconnected players and freed callbacks; long run with 24 bots without hangs or memory growth.
- **Master server unreachable:** the game shows a notice (also on server errors/overload) that joining by IP still
  works (all languages).
- **Leaderboard (online):** the profile login at the master server never happened – fixed, so matches are rated again.
  New **LEADERBOARD** screen in the internet menu (signed query, paging, own account highlighted). Online only the
  master rank counts; round rank messages are LAN only.
- **Weapons:**
  - Bipod weapons (e.g. Bren, DP, ZB 26, Type 97) fire **prone only** in SP and MP, with a HUD notice; the **BAR**
    can still be fired standing and crouching. AI goes prone to fire, the server checks the rule.
  - **Scope recoil** fixed (original factor instead of 1.0): sniper rifles kicked up to 3° and therefore hit poorly.
  - Recoil per weapon type as in the original; multiplayer always uses the full values, as in the original.
- **Tanks:** sight view (driver/gunner) is the default, V switches to the chase camera; MG crosshair points at the real
  impact point.
- **Graphics:**
  - Same lighting mood on all quality levels: **SSAO and glow always on** (only quality drops); missing indirect light
    and volumetric fog are compensated via ambient light and fog.
  - New snowfall (soft flakes of varying size, wind, tumbling, follows the camera).
  - Arctic 1 (MP) darker and moodier; multiplayer maps are no longer brightened at night.
  - Normandy 3 (MP): water fixed.
- **Day/night cycle in multiplayer for all maps** (LAN and internet alike), server rules `daynight` (on/off, default
  off), `daynightstart` (start hour, −1 = map mood) and `daynightcycle` (minutes per 24 h); set in the server menu,
  launcher/config and console, shown in GAME INFO. Single player keeps the original mood.
- **Test map Bavaria:** day/night cycle with sun, moon, sky and fog, room lighting, lanterns along paths and at front
  doors, usable upper-floor windows, longer view distance with outer forest and panorama.
- **AI pathfinding (B-010b):** path search up to 65536 polygons instead of 4096 – long routes on large maps are found
  completely; additional stair/ramp links; fallback code for figures off the navmesh removed.
- **Completability check (B-032c):** escort figures protected in the solver, branch checks by removing specific enemies.
- **Lip sync (B-052)** for all speaking characters from the original lip data.
- **Birds and fish (B-053)** from the original mission data.
- **Settings:** key menu fully rebindable (duplicates are swapped, right-click clears, page back), BACK field in the
  graphics settings (Esc works too).
- **LAN menu** in the original layout like the internet server browser.
- **Linux build (new):** official package for Linux x86_64 (`.tar.gz` with start scripts for the game and the dedicated
  server); little tested on Linux so far. Movies are found regardless of upper/lower case.
- **Own body in first person:** the figure keeps casting its shadow and the legs are visible when looking down; with a
  scope/binoculars only the shadow. Option GAME "KÖRPER IN 1. PERSON" (default on).
- **Tests no longer write to real user files** (known servers, favourites, filters, map lists, keys).

## 0.11.3 (11.11.2026) – Hotfix

**DE**
- **Masterserver-Anmeldung:** Bei kurzen Netzwerkfehlern schickt das Spiel eine Anfrage nicht mehr unverändert erneut,
  sondern baut sie mit neuem Zeitstempel neu auf. Bisher konnte der Masterserver das als Wiederholungsangriff werten und
  einen Server sperren.
- Nach einer Sperre meldet sich ein Server gestaffelt (5/15/60 min bzw. nach der Vorgabe des Masterservers) erneut an
  statt jede Minute.

**EN**
- **Master server registration:** after short network errors the game no longer resends an identical request; it builds
  a new one with a fresh timestamp. Previously the master server could treat this as a replay attack and ban the server.
- After a ban, a server retries registration with a staggered delay (5/15/60 min or as told by the master server)
  instead of every minute.

## 0.11.2 (11.11.2026) – Hotfix

**DE**
- **Spawn-Schutz:** Nach dem Spawn ist man für die Schutzzeit unverwundbar und kann nicht schießen, werfen, stechen
  oder Ladungen legen (Spieler und KI gleich). Der Schutz endet nach Ablauf der Zeit; der Server verwirft Aktionen in
  dieser Zeit. Anzeige „Respawn-Schutz N s – Feuern gesperrt“.
- Diagnose für dedizierte Server: `--bot_trace=1` protokolliert Zustand und Ziele der KI-Soldaten.
- Paketbau: Skript für den Build-Schlüssel auf reines ASCII umgestellt.
- Behoben: Fehlermeldung beim Abschießen eines Helms (fehlende Zweitwaffe auf dem Rücken) und vier ähnliche Stellen.

**EN**
- **Spawn protection:** after spawning you are invulnerable for the protection time and cannot shoot, throw, stab or
  place charges (players and AI alike). Protection ends when the time runs out; the server rejects such actions during
  it. HUD shows "Respawn protection N s – firing locked".
- Diagnostics for dedicated servers: `--bot_trace=1` logs state and targets of AI soldiers.
- Packaging: build-key script converted to plain ASCII.
- Fixed: error when a helmet is shot off (no second weapon on the back) and four similar places.

## 0.11.1 (11.11.2026) – Online-Mehrspieler

- **Internet-Mehrspieler mit Serverbrowser** im Stil des Originals: Serverliste über den Masterserver (sortierbar, Filter,
  Spiel-Info, Favoriten, Direktverbindung per IP). Nicht verifizierte Server sind mit „!“ markiert und werden vor dem
  Beitritt gewarnt (keine Ränge).
- **Server erstellen** im Stil des Originals, alle Server-Regeln bedienbar; neue Regel Gesundheit ORIGINAL / MEHR LEBEN.
- **Spieler-Setup vor dem Spawnen:** Nach jedem Beitritt wird zuerst der Soldat ausgerüstet.
- **Neue Mehrspieler-Klassen:** Sanitäter, Scharfschütze, Panzerabwehr, Sturmsoldat, Schleicher, Schwerer Schütze,
  Aufklärer – mit Soldatenwerten wie im Einzelspieler, automatischer Soldatenwahl, Uniform passend zur Karte und
  Ersatzwaffen nach Kartenfreigabe. Doppelklick legt im Ausrüstungsmenü ab.
- **Ränge und Karriere:** 15 Dienstgrade mit XP; online maßgeblich der Masterserver (Abzeichen und Dienstgrad in der
  Punktetabelle, Beförderungsmeldung, Profilseite), im Einzelspieler lokales Karriereprofil, im LAN wie im Original.
  Faire Wertung von Unterstützung und Heilen.
- **Dedizierter Server** meldet sich als Internet-Server beim Masterserver an (Server-ID im Launcher).
- Netzprotokoll DH2-LAN-6 (ältere Versionen können nicht mehr mitspielen).
- **Kartenobjekte**, die an Teilen anderer Modelle hängen (z. B. Regalbretter), liegen jetzt richtig; festgefahrene
  Skriptfahrzeuge befreien sich.
- **Arktis 2 / Konsole:** Konsole öffnet zuverlässig mit ^ auf deutscher Tastatur, `pos` gut lesbar.
- README mit aktuellem Stand und neuen Screenshots.

## 0.10.9 (11.11.2026)

- **Fehlende Missionsobjekte ergänzt:** tief verschachtelte Akteursdefinitionen werden jetzt vollständig gelesen –
  Tschechien 1 (18 Lichtschalter, Fässer, Verstärkung), Normandie 1 (Original-Spielerstarts, Fässer, weitere Figur),
  Normandie MP (Spawnpunkte, Fässer, Leitern, MG u. a.).
- **Konsolenbefehl `pos`:** zeigt Mission, Position und Blickrichtung und kopiert sie in die Zwischenablage (für
  Fehlermeldungen).
- Lokaler Build entfernt vor dem Bauen ältere Release-Ordner.

## 0.10.8 (10.11.2026)

- **Testkarte „Bavaria (Test)“** im Mehrspieler (Deathmatch, Team-Deathmatch, Eroberung) und als Übungseinsatz.
- **Neues Wasser** je Klimazone (Wellen, Gischt, Tiefenfarbe, Qualität nach Grafikstufe); Option „WASSER: ORIGINAL“.
  Quellen und Lizenzen in `THIRD_PARTY_LICENSES.txt` und im Abspann.
- **Versorgungskisten wie im Original:** anfangs versteckte Kisten erscheinen erst per Skript, jede Kiste hat einen
  begrenzten Vorrat (im Spielstand), getrennte Inhalte für Achse/Alliierte.
- **Missionsfiguren:** Nichtkämpfer geben keine Uniform ab, Namen von Wachen/Zivilisten/Verbündeten am Fadenkreuz,
  „Alle Gegner ausschalten“ zählt nur die vom Original gezählten Gegner, bestimmte Wachen durchschauen jede Tarnung.
- **Tarnung:** wirkt nur ohne sichtbare Waffen oder Rucksack der eigenen Seite.
- **Befehle:** „Vorwärts“ zur Lage des Anführers, „Dorthin“ verteilt nach Original-Tabelle, festes Tempo beim Folgen
  unter 10 m, Ziffernblock-Namen im HUD.
- Behoben: Verschluss der K98 (und anderer Repetierer) blieb in der Ego-Ansicht beim Zielen/Nachladen hängen.

## 0.10.7 (10.11.2026)

- **Befehlsmenü Ziffernblock:** Num 0 = alle, Num 1–6 = 1.–6. Kamerad (der aktive Soldat wird übersprungen), Name des
  Empfängers in der Menüzeile.
- **Befehle näher am Original:** Folgen (Rennen ab 10 m), Deckung suchen (20 m), Deckungsfeuer (4 s), Granate (unter 6 m
  „Negativ“), Feuerbefehle des stillen Angriffs.
- **Leise Befehle:** Kameraden folgen geduckt schleichend, feuern selbstständig nur mit schallgedämpfter Waffe und
  nehmen diese automatisch in die Hand.
- **Waffenstreuung nach Original-Formel** (Abweichung je Waffe aus der Waffentabelle, z. B. K98 ≈ 0,1°, MP 40 ≈ 1,4°).
- Tests stabiler (`test_support_strike`, `test_commands_orig`).

## 0.10.6 (10.11.2026)

- **Kameraden heilen:** Erste-Hilfe-Kit in die Hand, Kameraden (≤ 2 m) anklicken → Verband mit Animation und
  Fortschrittsbalken; Wirkung nach Erste-Hilfe-Wert des Heilenden. Einzelspieler und Mehrspieler (gleiches Team,
  Server prüft Abstand/Verband/Team, nicht im Deathmatch).
- **Soldatenwerte geprüft:** Gesundheit, Kraft/Traglast, Ausdauer, Schießen, Tarnung, Erste Hilfe und Schlösser wirken
  im Spiel, auch nach dem Laden und bei Ersatzleuten. Test `test_sas_values`.
- **Fehlende Waffenmodelle** (Panzerschreck, P08 SD, G43, MAS 36) mit eigenen Platzhaltermodellen in Hand, 3. Person,
  Ego-Ansicht und am Boden.
- Datenschutz-Hinweis im Internet-Mehrspieler in allen Spielsprachen (EN/FR/IT/ES/CS).
- Behoben: Erste-Hilfe-Kit blieb nach dem Tod beim Verbinden und Soldatenwechsel in der Ego-Ansicht in der Hand.

## 0.10.5 (10.11.2026)

- Internet-Mehrspieler: beim ersten Aufruf je Profil Hinweis zur Datenübertragung an den Masterserver (PC-Daten gehasht
  und verschlüsselt, Profilname, IP-Adressen gehasht; nur für Sicherheit und Serverbrowser; Spielstand/Rang lokal und am
  Server). Zustimmen speichert die Zustimmung im Profil, Ablehnen führt zurück ins Hauptmenü. Test `test_menu`.

## 0.10.4 (10.11.2026)

- Bereinigung unfertiger Daten.

## 0.10.3 (10.11.2026)

- **Dedizierter Server mit Konfigurations-Launcher** (nach dem Original-ServerLauncher): eigenes Fenster ohne Spielstart
  über `DedicatedServer.cmd` (liegt im Release-Paket) oder aus dem LAN-/Internet-Menü; Konfigurationen `ServerConfigs\*.cfg`
  neben der EXE, Reiter Allgemein/Regeln/Erweitert/Kooperativ/Server (Status, Log, Konsole). Test `test_dedicated_ui`.
- **Einsatzgebiet verlassen:** Warnung mit 10-s-Zähler, danach gilt die Mission als gescheitert (Einzelspieler).
- **Automatisches Nachladen** bei leerer Waffe.
- **Afrika 1:** Verstärkungspanzer fährt durch (kein Stehenbleiben am Hang), kein abstehendes Teil vor dem Panzer,
  Raketentreffer wirken wie im Original, Begleitschutz kommt, Verteidiger greifen aktiver an.
- **Gap-Analyse je Mission** (`docs/gap/*.md`): Skriptwege nach Alarm (Arktis 3/4, Norwegen) laufen weiter, Burma 2
  Sherman und Normandie 2 Halbkette erreichen alle Wegpunkte, Gegner verlieren das Ziel nach Original-Zeitgeber.
- **Sprengladungen:** Fortschrittsbalken beim Anbringen und Scharfmachen.
- Tests `test_fix0103*`, `test_af1_defenders`.

## 0.10.2 (09.11.2026)

- Afrika 1 schließt wieder ab: Verstärkungspanzer blieb in seiner Grube stecken (zu wenig Zugkraft, gegenseitiges Warten
  mit dem BMW-Gespann). Panzer mit Kriechgang im 1. Gang, Skriptfahrten fahren nach 1,5 s Blockade langsam weiter [E].
  Test `test_af1_finale`.
- Zwischensequenzen: eigene Figur sichtbar statt nur der Ego-Waffe, solange das Skript die Kamera führt
  (`CameraRig._script_camera`). Test `test_af1_cutscene`.
- Performance große Karten: Animationsauswahl ferner Figuren (> 60/120 m) und KI ferner Wachen/Patrouillen gestaffelt
  (`--anim_lod=0`, `--ai_lod=0`), Animationszeit −40…−73 % (`docs/status/perf_gross.md`).
- Gegner-KI (`docs/status/ai_orig2.md`, `--ai_orig2=0`): Granatauslöser nach Original 0x552200, defensive Stellungswahl
  über das Fußwegenetz (0x557D10), Rückzug unter 25 % Gesundheit [E] (`--ai_retreat=0`); 0x58C330 = Waffe in Anschlag.
- Test `test_tools_mines` robuster gegen zufällige Spawnpunkte.

## 0.10.1 (08.11.2026)

**Einzelspieler-KI (Abgleich mit dem Original, `docs/AI_AUDIT_ENEMY.md`, `docs/AI_AUDIT_ALLY.md`)**
- Gegner flankieren auf der eigenen Seite, feuern auch im Anmarsch/Laufen, Original-Zeitgeber (z. B. 15–25 s Warten nach
  Zielverlust), Gangwahl beim Annähern, Stellungsposten bleiben am Platz, Flanken-/Nachrückpunkte aus dem Fußwegenetz.
- Verbündete (z. B. Amerikaner in Schwerttänzer, Burma, Arktis) sind bewaffnet und feuern aus ihrer Stellung statt
  vorzurücken; Rebellen/Piloten u. ä. gehören zur Spielerseite.
- Schwerttänzer: Schlusssequenz mit Kamerafahrt, Mission endet erst danach.

**Grafik**
- Fotorealistische Himmel je Karte (CC0, Poly Haven, siehe `docs/SKY_SOURCES.md`), Original-Himmel als Option.
- Normandie 3: neues Wasser, Tag-/Nachtwechsel (1 Tag = 10 Minuten, im MP synchron).
- Lampen der Originalkarten leuchten als echte Lichter; Rauch nach Explosionen deutlich leichter.
- Mündungsfeuer an der echten Mündung, je Waffentyp.

**Waffen**
- Kugelfall wie im Original; Option „Präzises Zielen“ (aus; im MP Server-Regel).
- Scharfschützen: Luft anhalten mit Shift (4 s, danach Atemnot).

**Mehrspieler / Fahrzeuge**
- Eroberung: Einnahme sichtbar (Fahne, Meldungen, Fortschritt) und auf allen Rechnern festgehalten.
- Fahrzeuge erscheinen neu, Schützen sitzen richtig, Kanonen laden nach (Originalmunition), Granaten sprengen niemanden
  mehr aus dem Fahrzeug.
- Sichtweite im MP etwas größer.

**Fehlerbehebungen**
- Arktis 2: Gitterböden begehbar (Regel für alle Karten).

**Bekannt offen:** Original-Schuss-/Streuroutine nicht entschlüsselt; Respawnzeiten Fahrzeuge geschätzt; test_bots 1 schwankende Prüfung.

## 0.9.9 (07.11.2026)

**Neu**
- Option „Sichtweite“: CLASSIC = Nebel/Sichtweite wie im Original, NEU = ohne Nebel, volle Reichweite mit
  vereinfachten Details in der Ferne. Künstliche Zusatznebel entfernt, Himmel mit Horizontdunst/Sonnenhof/Sternen.
- Coop im LAN-/Internet-Menü: alle Einzelspieler-Missionen 1:1 als Coop-Karten.
- Kameraden halten zu Missionsbeginn ihre Position und folgen erst auf „Folgen“.

**Gore und Ragdoll**
- Leichen werden nicht mehr verzerrt/gestreckt (Knochenabstände bleiben, Gelenke begrenzt).
- Wunden je Kaliber und Trefferzone, Austrittswunden, Blutlachen nach Blutverlust; EXTRA GORE mit Schnittflächen.

**Fahrzeuge**
- Alle 31 Fahrzeugmodelle geprüft: Flak 38 auf dem Opel Blitz bedienbar, Panzer bremsen mit der Handbremse,
  Halbkette M3 fährt.

**KI und Missionen**
- Gegner bleiben deutlich seltener stehen (Wegfolge, unerreichbare Ziele, Untersuchen); Burma-Gegner sind wieder
  bewaffnet (japanische und weitere Waffen fehlten); Skript-Patrouillen laufen auch nach „Defensiv“.
- Trupp feuert nicht, wenn ein Kamerad in der Schusslinie steht.
- `_PlayerInRange` liefert wie im Original die Anzahl der Soldaten im Radius.
- Kanten zwischen Skript-Wegpunkten werden wie im Original geprüft.
- HD/4K-Texturen: fehlerhafte Hochskalierungen fallen automatisch auf die nächste Stufe zurück.

**Fehlerbehebungen**
- Dedizierter Server beendet sich nach „quit“ zuverlässig (auch nach Neustart durch den Wächter).
- MP-Bots laufen nicht mehr endlos denselben unerreichbaren Halteplatz an.
- Konverter legt bei fehlerhaftem Missionsnamen keine leeren Ordner mehr an; Build bricht bei solchen Ordnern ab.

**Tests**
- Neue Testreihen für Fahrzeugtypen, Sichtweite, Gore/Ragdoll und Gegner-Stillstand; Löser prüft Kampagnenketten
  (Afrika 1–6 erfüllbar), Fehlschlagpfade und Zeitlimits.

**Bekannt offen**
- Gegner-KI im Kampf noch nicht wie im Original (Flankenseite, Feuern in Bewegung), Schwerttänzer-Schlusssequenz
  ohne Kamerafahrt, Himmel noch ohne Original-Texturen – siehe Gap-Analyse vom 06.11.2026.

## 0.9.8 (02.11.2026)

**Arktis-Kampagne „menschlich“ geprüft**
- Neuer Löser-Modus `--human=1`: spielt nur mit Spielereingaben, ohne Teleports. arctic1–4 damit durchgespielt
  (arctic1/2 abgenommen, arctic3 von vorn alle Pflichtziele, arctic4 Ziele 1–4).

**Fehlerbehebungen**
- arctic2: Verschlossene Türen ohne Schlüssel lösen das Skript-Ereignis „Benutzen“ aus – die Skripte schließen sie
  beim ersten Benutzen auf (vorher blieben drei Türen für immer zu).
- Originalkarten: Kartengrenz-Deckel (ab 10 m Höhe) sind nur noch von unten fest – man kann nicht mehr auf der
  unsichtbaren Decke über der Karte herumlaufen (arctic3).
- Originalkarten: Unsichtbare Sichtverdecker haben keine Kollision mehr (arctic4, Normandie, czech4/5).
- Zerstörte Fahrzeuge gelten für die Skripte als zerstört (alps1: Zusatzziel „Gepanzertes Fahrzeug zerstören“,
  Übergabe an alps2).
- Join-Prüfung für Skript-Wegpunkte wie im Original; Soldaten warten länger auf Menschen im Weg statt abzubrechen.

**Navigation**
- NORWAY-Stahltreppen und Treppenhaus T1 (arctic2) sind im KI-Wegenetz (KI folgt auf nw1 4/8 statt 1/8).
- mp_normandy2 besser erreichbar (72/81 statt 64/81).

**Tests**
- Kampagnen-Löser: Ketten mit Übergabewerten zwischen Missionsteilen (`-Chain`), Zusatzziele, Fehlschlagpfade und
  Todesfallen werden erkannt und gemieden. Stichproben alps1→alps2 und norway1 komplett.
- Gesamttestreihe 75/77 grün (rot nur die Mess-Suiten Treppen und MP-Erreichbarkeit); `run_tests.ps1 -Exclude`.
- Neue Screenshots im README.

**Bekannt offen**
- arctic4: Tür zur Baracke mit den Unterlagen wird nicht immer angeboten; Ziele 5/6 im Löser nicht erreicht.
- Restliche Erreichbarkeitslücken (norway1-Oberdecks, czech2, mp_burma2, mp_alps1, mp_africa2).

## 0.9.7 (01.11.2026)

**Neu**
- Blut-Stufe „EXTRA GORE“ (Option, Standard aus): Körperteile werden je nach Treffer/Explosion abgetrennt, mit Physik und Stumpf.
- Mehrspieler-Coop auf Kampagnenkarten (Leben je Spieler/Team, Coop-Schwierigkeit); einmalige Spawnplätze ohne Respawn.
- Builds liefern EXE + separate `.pck` + `version.txt` (Versionsprüfung beim Start); neues Skript für das öffentliche Paket.

**Originaltreue (KI und Skripte)**
- Kampfautomat der Gegner nach dem Original (Anmarsch, Flankieren im 5-m-Raster, Nachrücken, Feuerpausen); Sichtweite nach
  Waffenhaltung, Sprint am auffälligsten, sofortige Erkennung.
- Alarm wie im Original: kein kartenweiter Alarm mehr in Originalmissionen, nur Zuruf/Schüsse in Hörweite.
- Schwierigkeitsgrad wirkt auf die Gegnerwerte; Scharfschützen-Posten, Skript-Angriffsbefehl, Uniformtarnung mit Tarnwert.
- Spielstände in Originalmissionen speichern den kompletten Skriptzustand.
- Skript-Auslöser im Original-Takt, Führerwege über das Original-Wegpunktnetz, weitere bisher wirkungslose Befehle umgesetzt.
- Original-Partikel, Zwischensequenz-Ende aus der Kameraanimation, Zerstörungsanimationen und explodierende Fässer.
- Leuchtturmlicht, Lichtwechsel, Gesichter, Wetterrichtung/-farbe aus den Skripten.

**Fehlerbehebungen**
- Operation Schwerttänzer: beide Panzer hingen fest – behoben.
- Graue Wände in der Ferne (africa1, arctic1) – Himmelswürfel des Originals stand fest in der Landschaft.
- arctic2: Löser-Sackgasse an Treppen behoben; arctic1 ohne Teleports bis Ziel 2 durchgespielt.

**Sicherheit und Robustheit**
- Mehrspieler: Munition/Respawn nicht mehr vom Client, Anmeldepflicht, Admin-Login-Sperre, gedrosselte Serverabfrage
  und Sprachchat, abgesicherte Admin-Befehle.
- Spielstände mit Versionsnummer und Rückfall auf Sicherungskopie; Einstellungen werden geprüft.
- Nutzer-Werkzeug: Export setzt nach Fehlern korrekt fort, funktioniert mit allen Sprachversionen, liefert Original-Schriften mit.

**Leistung**
- Wahrnehmung und HUD deutlich schneller; Texturkompression halbiert bis viertelt den Speicherbedarf.
- Zusammengefasste Level-Meshes (weniger Draw Calls); Navmesh-Cache: Ladezeit z. B. arctic1 109 s → 17 s.

**Tests:** Gesamttestreihe mit Sperre, Zeitlimit je Reihe und Ergebnistabelle; viele neue Testreihen.

**Bekannt offen**
- Arktis „menschlich“: arctic2–4 laufen noch; NORWAY-Treppen und weitere Erreichbarkeitslücken (B-010b).
- Neue Screenshots folgen mit dem nächsten Update.

## 0.9.6 (30.10.2026)

**Mehrspieler-Sicherheit und Stabilität (Code-Review)**
- Server prüft alle Client-Meldungen selbst: Fahrzeuge nur vom Fahrer, Schüsse mit Waffenbesitz/Munition/Feuerrate/
  Position, Bewegung plausibel (kein Teleport/Speedhack), Benutzen und Sitze mit Abstand/Belegung, ungültige
  Waffen-IDs und doppelte Anmeldungen werden verworfen. Neue Protokollversion (ältere Versionen können nicht beitreten).
- Profile: Testläufe löschen nur noch Testordner, Profilordner sind eindeutig.
- Spielstände werden geprüft geladen und sicher gespeichert (Zwischendatei + Sicherung).
- Zurückgesetzte Tastenbelegungen bleiben zurückgesetzt; VSync vereinheitlicht; „Gamma-Korrektur“ ist eine echte Gammakurve.

**Spiel**
- Drahtschere im Truppmenü: Kamerad schneidet den Zaun, KI nutzt danach die Lücke.
- Haltende Kameraden laufen nach einer Aktion nicht mehr zurück; kein Ausweichen beim Soldatenwechsel.
- Benutzen wählt das Objekt in Blickrichtung (Doppeltür africa1).
- Ragdoll-Leichen liegen natürlicher (straffere Gelenke).
- F3-Doppeldruck auch unter Last zuverlässig.
- Original-Steuerung vervollständigt (36 Aktionen ergänzt, u. a. Aktionsmenü ', Ziele Komma, Pause P, Handbremse Alt,
  Taktik-Tasten der Karte); eigene Verbesserungen bleiben. Belegungsseiten mit Unterseiten.
- Gegner-KI in Originalmissionen: Sicht- und Hörformel, Granatregel und dritter KI-Modus („Zombie“) wie im Original.
- Navigation: al1 stabil, NORWAY-Treppen teilweise verbessert.

**Grafik und HUD**
- Original-Schriften für Befehlsmenü, Waffenfeld, Meldungen und Ziele.
- HUD: Befehls-/Feuerregel-Symbole je Kamerad, Kompass-Treffer/-Geräusch, Fortschrittsbalken (Arbeit, Verband, Atemluft),
  Aktionssymbol, Kameradenname unter dem Fadenkreuz; lange Waffennamen werden gestaucht.
- Burma: Regen statt Schnee (Original-Wetter); africa1-Intro: Soldaten sitzen auf der Bank.

**Bekannt offen**
- NORWAY: Stahltreppen fehlen im Navigationsnetz; weitere Karten mit Erreichbarkeitslücken (B-010b).
- Kampftaktik (Deckung/Flanke/Rückzug) noch eigene Lösung.

## 0.9.5 (25.10.2026)

**Level**
- africa1 (Flughafen): Eingangstüren vorne/hinten und die Doppeltür im hinteren Vorraum lassen sich öffnen
  (im Original feste Flügel – bewusste Abweichung).
- Operation Schwerttänzer: Tür am Startpunkt lässt sich öffnen.
- arctic1: Zielmarker zuerst am Fremdenführer, danach am Eingang zur Basis.
- arctic1: Am Haupteingang zur Basis ist links wieder Schnee statt Wasser.
- arctic1: Zäune lassen sich mit der Drahtschere zerschneiden; Zaunfelder sind nicht mehr durchlaufbar.
- arctic1: Kein Durchfallen unter die Karte mehr, Kamera schaut nicht mehr durch Wände.
- arctic2: Zielmarker nur für freigegebene Sprengplätze (max. 4), lesbare Entfernung, sichtbarer Zeitzünder.

**Helme und Inventar**
- Helme sitzen wie im Original am Kopf; eigene Schüsse treffen weder eigenen Helm noch Körper.
- Zweite Langwaffe (Gewehr/MP) wird sichtbar auf dem Rücken getragen, Taste 1 tauscht Hand/Rücken.
- Munition und Granaten liegen mit Rucksack zuerst im Rucksack und belasten die Taschen nicht; Nachladen greift
  automatisch darauf zu (auch bei KI-Kameraden).
- Inventar: Mausrad blättert, Entf legt ab, Enter = Doppelklick-Aktion, Hinweistexte je Platz.

**Truppe und KI**
- Befehlsmenü im Original-Rahmen mit allen Aktionen der Original-Tabelle (Tür, Gegner, Gefangener, Leiche,
  Kamerad, Kiste, Mine …).
- Folgen mit Original-Formationen (Pfeil, Linie, Kolonne, Block), Abstandsstufen, Mindestabstand 1,2 m und
  Lösen bei Festhängen.
- arctic1: Gegner reagieren nach Alarm, Kanisternik wandert nicht mehr aus der Karte, Hund greift wie im
  Original an und hat die Original-Animationen.
- KI-Werte aus dem Original: Postenradius defensiver Gegner, Wechsel zu defensiv unter 50 % Gesundheit,
  Suchzeiten 20–30 s.

**Effekte**
- Ragdoll-Physik (Option, Standard an): Tod beginnt mit dem Original-Todesclip und geht fließend in die
  Physik über; Schuss- und Explosionswucht, auch im Mehrspieler.
- Blut auf der Kleidung (folgt Körper und Ragdoll), Blutspuren Verwundeter, Blut bei Messer/Splitter,
  roter Treffer-Rand am Bildschirm; alles über „BLUTFLECKEN“ abschaltbar.

**Bekannt offen**
- Neu festgestellt: Die KI nutzt zerschnittene Zäune noch nicht; der Drahtschere-Befehl im Truppmenü findet sie
  noch nicht.
- Neu festgestellt: Ragdoll-Leichen liegen teils zu verdreht.
- Bereits aus 0.9.4: Weiße Partikel in Burma, Figuren mit ausgestreckten Armen im Afrika-Intro.

## 0.9.4 (25.10.2026)
- Truppsteuerung: F1–F4 Soldaten markieren/übernehmen, 1–8 Waffen, B Fernglas, mittlere Maustaste Feuermodus.
- Schwere MGs nur liegend (auch Mehrspieler), Granatwurf sichtbar.
- Helme mit Kopfschuss-Schutz (fallen ab, wieder aufsetzbar), Rucksackraum nur mit Rucksack, HUD am Bildschirmrand.
- Navigation: große Karten, Leitern/Brücken für die KI, Treppen.
- Grafik (Wolken, Explosionen, 4K Ultra), Luftunterstützung im Mehrspieler, weitere Sprachen.

## 0.9.3 (24.10.2026)
- Einzelspieler-Kampagne: alle 24 Teile durchspielbar.
- Truppbefehle, Schaden und Hitboxen wie im Original, Bluteffekte, Ingame-Inventar, LAN-Menü,
  Nutzer-Werkzeug HD2-Werkzeuge.cmd für Export und Upscaling.

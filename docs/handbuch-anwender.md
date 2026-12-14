# Table Delta Pointer – Handbuch für Anwender

Dieses Handbuch richtet sich an alle, die den Table Delta Pointer einrichten
und betreiben: Tabellen zur Überwachung anmelden, die Erfassung ein- und
ausschalten, den Zustand beobachten und Störungen beheben. Programmieren muss
man dafür nicht.

Wer das erfasste Delta in einem eigenen Programm lesen will, findet das im
[Handbuch für Nutzer des Deltas](handbuch-nutzer.md). Die technischen
Hintergründe stehen im [Konzept](konzept.md).

Stand: 13.12.2026. Das Verfahren ist ein Proof of Concept (siehe
[Hinweise und Grenzen](#9-hinweise-und-grenzen)).

## 1. Worum es geht

Der Table Delta Pointer merkt sich, welche Sätze einer Datenbanktabelle sich
geändert haben. Ein Abnehmer, etwa ein Ladeprozess, muss dann nicht mehr die
ganze Tabelle lesen, sondern nur das, was seit seinem letzten Lauf neu ist.

Je Tabelle wählen Sie eine von drei Stufen:

| Stufe | Beantwortet | Speichert | Kosten |
|---|---|---|---|
| 1 Stand | Was muss ich neu laden? | einen Satz je geändertem Schlüssel | gering |
| 2 Verlauf | Wann hat sich welcher Schlüssel geändert? | zusätzlich jede Änderung, nur Schlüssel | gering, wächst mit der Zeit |
| 3 Abbild | Wie haben sich die Daten geändert? | zusätzlich die Feldwerte vor und nach jeder Änderung | hoch |

Faustregel: Beginnen Sie mit Stufe 1. Stufe 3 legt eine zweite Kopie
fachlicher Daten an; setzen Sie sie nur gezielt für einzelne Tabellen ein und
begrenzen Sie die Felder.

## 2. Begriffe

| Begriff | Bedeutung |
|---|---|
| Überwachte Tabelle | Tabelle, deren Änderungen erfasst werden |
| Konsistenzgruppe | Tabellen, die zusammen übertragen werden und denselben Batch erhalten, etwa Kopf und Position |
| Batch | Fortlaufende Nummer eines Übertragungslaufs. Der Abnehmer merkt sich, bis zu welchem Batch er gelesen hat |
| Logtabelle | Hier schreibt der Datenbank-Trigger jede Änderung sofort hinein |
| Delta-Pointer-Tabelle (DPT) | Ein Satz je geändertem Schlüssel mit dem Batch der letzten Änderung |
| Historie | Ab Stufe 2: ein Satz je Änderung |
| Übertragung | Job, der das Log in DPT und Historie überführt und dabei den Batch vergibt |
| Status | Zustand einer Tabelle: Neu, Generiert, Aktiv, Lücke, Fehler |

## 3. Die beiden Anwendungen

| Anwendung | Service | Zweck |
|---|---|---|
| Einstellungen | `ZUI_TDP_CONFIG_O4` | Gruppen, Tabellen und Felder pflegen; Generieren, Aktivieren, Deaktivieren, Prüfen |
| Monitor | `ZUI_TDP_MONITOR_O4` | Zustand, Laufprotokoll und Prüfergebnisse ansehen; Prüfen |

Beide sind Fiori-Anwendungen. Solange sie nicht im Launchpad eingebunden sind,
starten Sie sie in den ABAP Development Tools über die Servicebindung
(Entität wählen, „Preview“).

Der Monitor zeigt nur Zahlen, Zeitpunkte und Prüfergebnisse, keine Schlüssel
und keine Feldwerte. Er kann deshalb breiter berechtigt werden als die
Einstellungen.

## 4. Eine Tabelle zur Überwachung anmelden

### 4.1 Konsistenzgruppe anlegen

In den Einstellungen unter **ConsistencyGroup**:

| Feld | Bedeutung | Vorschlag |
|---|---|---|
| Konsistenzgruppe | Kurzer Name der Gruppe | |
| Beschreibung | Freitext | |
| Takt | Abstand der Übertragungsläufe in Minuten; danach richten sich die Warnungen des Monitors | 5 |
| Maximale Logsätze je Lauf | Begrenzt die Größe einer Transaktion | 1.000.000 |
| Aktiv | Nur aktive Gruppen werden übertragen | ja |

Legen Sie Tabellen in dieselbe Gruppe, wenn ein Abnehmer sie zusammen und
widerspruchsfrei lesen muss.

### 4.2 Tabelle anlegen

Unter **WatchedTable** „Anlegen“ wählen, Tabellennamen und Gruppe eingeben.
Die Anwendung schlägt den Rest vor und übernimmt die Feldliste aus dem
Dictionary.

| Feld | Bedeutung | Vorschlag |
|---|---|---|
| Tabelle | Name der Datenbanktabelle | |
| Konsistenzgruppe | Gruppe aus 4.1 | |
| Namensstamm | Bestandteil aller generierten Objektnamen, höchstens 12 Zeichen. Wird aus dem Tabellennamen abgeleitet; bei langen Namen geben Sie ihn selbst ein | aus dem Tabellennamen |
| Stufe | 1 Stand, 2 Verlauf, 3 Abbild | 1 |
| Haltefrist Historie | Tage, nach denen die Historie bereinigt wird; Pflicht ab Stufe 2 | 14 |
| Haltefrist gelöschte Schlüssel | Tage, nach denen gelöschte Schlüssel aus der DPT verschwinden | 90 |
| Schwellwert Rückstand | Logsätze, ab denen der Monitor warnt | 1.000.000 |
| Schwellwert Logalter | Minuten, ab denen der Monitor warnt | 30 |

Triggerart und Fehlerverhalten sind derzeit auf „Zeilentrigger“ und
„Abbrechen“ festgelegt; andere Werte lehnt die Anwendung ab.

### 4.3 Felder einstellen

Auf der Detailseite der Tabelle steht die Feldliste.

| Spalte | Bedeutung |
|---|---|
| Übertragen | Das Feld erscheint in der Delta-View, in Stufe 3 außerdem im Abbild. Felder mit großem Inhalt (Strings) lassen sich nicht übertragen |
| Änderungsrelevant | Eine Änderung nur dieses Felds löst eine Erfassung aus. Mindestens ein Feld außerhalb des Schlüssels muss änderungsrelevant sein |

Nehmen Sie Felder heraus, die kein Abnehmer braucht. In Stufe 3 begrenzt das
die Breite der Historie und den Umfang personenbezogener Daten.

### 4.4 Generieren

Aktion **Generieren**. Sie legt die Objekte der Tabelle an: Logtabelle,
Delta-Pointer-Tabelle, Übertragungsklasse und Delta-View, ab Stufe 2 auch
Historie und die View darauf. Das läuft im Hintergrund und dauert etwa eine
halbe Minute. Danach steht der Status auf **Generiert**.

Generiert wird im Entwicklungssystem; die Objekte werden wie andere
Entwicklungsobjekte transportiert.

Der Abschnitt **Generierte Objekte** auf der Detailseite zeigt die Objekte mit
einer Ampel, ob es sie gibt. Der Name ist ein Link, der das Objekt in den ABAP
Development Tools öffnet.

### 4.5 Aktivieren

Aktion **Aktivieren**. Sie legt die Datenbank-Trigger an; von da an wird jede
Änderung erfasst. Der Status wechselt auf **Aktiv**.

Wichtig:

- Aktivieren leert Logtabelle, Delta-Pointer-Tabelle und Historie. Ein
  Abnehmer muss danach neu aufsetzen (Vollabzug, dann Delta).
- Trigger werden in jedem System einzeln angelegt, also auch nach einem
  Transport im Zielsystem.
- Jeder Trigger macht Schreibzugriffe auf die Tabelle etwas langsamer. Messen
  Sie das, bevor Sie eine stark gebuchte Tabelle produktiv aktivieren.

### 4.6 Jobs einplanen

Ohne Übertragung bleibt alles im Log liegen. Planen Sie in der App
„Anwendungsjobs“ drei Jobs ein:

| Jobvorlage | Aufgabe | Üblicher Takt |
|---|---|---|
| `ZTDP_JT_TRANSFER` | Überträgt das Log und vergibt den Batch | alle paar Minuten, passend zum Takt der Gruppe |
| `ZTDP_JT_CLEANUP` | Bereinigt Historie, gelöschte Schlüssel und Protokoll nach den Haltefristen | täglich |
| `ZTDP_JT_CHECK` | Prüft Trigger, Objekte, Rückstand und Laufzeiten; füllt den Monitor | stündlich |

Der Parameter „Gruppe“ schränkt einen Job auf einzelne Gruppen ein; ohne
Angabe laufen alle aktiven Gruppen.

## 5. Status und Aktionen

| Status | Bedeutung | Mögliche Aktionen |
|---|---|---|
| Neu | Eingestellt, Objekte fehlen oder passen nicht mehr zu den Einstellungen | Generieren |
| Generiert | Objekte vorhanden, keine Trigger | Aktivieren, Generieren |
| Aktiv | Trigger laufen, Änderungen werden erfasst | Deaktivieren, Prüfen, Aktivieren (als Neuinitialisierung) |
| Lücke | Es können Änderungen fehlen; das Lesen ist gesperrt | Aktivieren (Neuinitialisierung), Deaktivieren, Prüfen |
| Fehler | Die letzte Aktion ist fehlgeschlagen | Generieren, Prüfen |

Die Aktionen laufen im Hintergrund. Die Anwendung meldet „eingeplant“; das
Ergebnis steht kurz danach im Laufprotokoll des Monitors.

## 6. Einstellungen später ändern

| Einstellung | Wann änderbar | Folge |
|---|---|---|
| Haltefristen, Schwellwerte | jederzeit | wirkt sofort |
| Stufe, Namensstamm, „Übertragen“ eines Felds | nur ohne Trigger (Status Neu, Generiert, Fehler) | Status fällt auf **Neu**; erst Generieren, dann Aktivieren |
| „Änderungsrelevant“ eines Felds | nur ohne Trigger | wirkt beim nächsten Aktivieren |
| Konsistenzgruppe | nur ohne Trigger | |

Bei einer aktiven Tabelle sind diese Felder gesperrt. Der Weg ist dann:
**Deaktivieren**, ändern, **Generieren**, **Aktivieren**. Abnehmer müssen
danach neu aufsetzen.

Eine aktive Tabelle lässt sich nicht löschen.

## 7. Den Monitor lesen

### 7.1 Tabellenstatus

Je Tabelle ein Satz mit Ampel. Die schlechteste Einzelprüfung bestimmt die
Farbe. Die Detailseite zeigt:

- **Status:** Status, Stufe, Gruppe, Zeitpunkt und Benutzer der Aktivierung.
- **Übertragung und Batch-Stände:** letzte Übertragung, letzter Batch der
  Gruppe, Batch bei Aktivierung, ältester lesbarer Batch der Historie.
- **Zähler:** Sätze im Log (Rückstand), in der DPT und in der Historie. Die
  Zähler stammen vom letzten Prüflauf; „Gezählt am“ sagt, wie alt sie sind.
- **Prüfergebnisse, Läufe, generierte Objekte.**

Die Aktion **Prüfen** stößt den Prüflauf sofort an und aktualisiert Ampel und
Zähler.

### 7.2 Laufprotokoll

Unter **RunLog** steht jeder Lauf: Übertragung, Cleanup, Prüfung, Generierung,
Aktivierung, Deaktivierung. Die Detailseite zeigt je Tabelle die Zahl der
Logsätze und die Zählung nach Art der Änderung.

Übertragungsläufe ohne Logsätze werden nicht protokolliert. Dass der Job
läuft, zeigt „Letzte Übertragung“ im Tabellenstatus.

In Stufe 3 erzeugt jede Änderung zwei Logsätze (vorher und nachher), gezählt
wird sie einmal.

### 7.3 Prüfungen

| Prüfung | Gelb | Rot |
|---|---|---|
| Trigger vorhanden und gültig | | fehlt oder ungültig |
| Sequenz vorhanden | | fehlt |
| Generierte Objekte | | Objekt fehlt |
| Feldliste passt zur Tabelle | neues Feld in der Tabelle | übertragenes Feld fehlt |
| Letzte Übertragung | älter als 3 Takte | älter als 10 Takte |
| Rückstand im Log | über Schwellwert | über dem Zehnfachen |
| Alter des ältesten Logsatzes | über Schwellwert | über dem Zehnfachen |
| Letzter Cleanup | älter als 2 Takte | älter als 7 Takte |
| Älteste Historie gegen Haltefrist | mehr als einen Tag darüber | mehr als sieben Tage darüber |
| Batch-Stände | | Batch einer Tabelle größer als der der Gruppe |
| Fehler in den letzten Läufen | ein Fehler | drei Fehler in Folge |
| Status | | Lücke oder Fehler |

## 8. Störungen beheben

| Was Sie sehen | Ursache | Was Sie tun |
|---|---|---|
| Status **Lücke**, Prüfung „Trigger“ rot | Ein Trigger fehlt, etwa nach einer Tabellenkonvertierung oder Systemkopie | **Aktivieren** (Neuinitialisierung). Abnehmer müssen neu aufsetzen, weil Änderungen fehlen können |
| „Letzte Übertragung“ gelb oder rot | Der Übertragungsjob läuft nicht oder zu selten | Job in „Anwendungsjobs“ prüfen und einplanen |
| „Rückstand“ wächst | Übertragung läuft nicht, oder die Tabelle ändert sich schneller als übertragen wird | Job prüfen; Takt verkürzen |
| „Fehler in den letzten Läufen“ | Ein Übertragungslauf ist abgebrochen. Es geht nichts verloren: Der Lauf wird vollständig zurückgerollt, der nächste holt alles nach | Meldung im Laufprotokoll lesen und Ursache beheben |
| Aktivieren scheitert mit „Generiertes Objekt … fehlt oder ist veraltet“ | Die Objekte passen nicht zu den Einstellungen | **Generieren**, dann **Aktivieren** |
| Status **Fehler** nach Generieren | Die Generierung ist gescheitert | Meldung im Laufprotokoll lesen; häufig fehlt der Transportauftrag oder ein Name ist belegt |
| „Generierte Objekte“: ein Objekt rot | Das Objekt gibt es nicht | **Generieren** |
| Ein Abnehmer meldet „Stand nicht mehr lesbar“ | Sein Stand ist älter als die Haltefrist der Historie | Abnehmer liest ersatzweise über Stufe 1 oder setzt neu auf; Haltefrist prüfen |

## 9. Hinweise und Grenzen

- **Proof of Concept:** Das Verfahren ist funktional geprüft, aber nicht unter
  produktiver Last. Trigger auf stark gebuchten Tabellen können Buchungen
  verlangsamen und bei einem Fehler im Trigger abbrechen lassen.
- **Was Trigger nicht sehen:** Massenoperationen der Datenbank ohne Trigger
  (etwa das Leeren einer Tabelle), Importe an der Anwendung vorbei und
  Änderungen, während kein Trigger aktiv war.
- **Strukturänderungen:** Ein neues Feld in der Tabelle stört Stufe 1 und 2
  nicht. In Stufe 3 fehlt es im Abbild, bis Sie es übertragen, neu generieren
  und aktivieren.
- **Betriebsmodell:** On-Premise ist der einfache Fall. In einer Private Cloud
  sind eigene Trigger vorab mit dem Betreiber zu klären. In der Public Cloud
  ist das Verfahren nicht einsetzbar.
- **Verantwortung:** Wer das Verfahren einsetzt, prüft seinen eigenen Vertrag
  mit SAP und verantwortet den Einsatz selbst (Konzept, Abschnitt 12).
- **Noch nicht vorhanden:** Pflege der globalen Einstellungen in der
  Oberfläche, eigenes Berechtigungsobjekt, Statement-Trigger, Wertehilfe für
  den Tabellennamen beim Anlegen, englische Feldbezeichner.

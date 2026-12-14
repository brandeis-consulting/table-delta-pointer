# Konzept: Table Delta Pointer

Stand: 13.12.2026 · Status: als Proof of Concept umgesetzt; der Code liegt
unter `src/`

## 1. Ziel

In einem SAP-ABAP-System auf HANA soll erkennbar sein, welche Sätze einer
Datenbanktabelle sich geändert haben. Das Verfahren ist als kundeneigener Code
im Kundennamensraum gedacht.

Es beantwortet je nach Ausbaustufe drei Fragen:

1. **Was muss ich neu laden?** Der letzte Änderungsstand je Schlüssel genügt.
2. **Wann hat sich welcher Schlüssel geändert?** Jede Änderung zählt.
3. **Wie haben sich die Daten geändert?** Before- und After-Image.

Das Verfahren arbeitet auf der Ebene der Datenbanktabelle. Es führt je
Schlüssel den Stand der letzten Änderung und auf Wunsch eine Historie. Ein
Abnehmer merkt sich selbst, bis wohin er gelesen hat. Eingestellt und überwacht
wird über eigene RAP-Anwendungen.

### Nicht-Ziele

- Kein Werkzeug zur Massenreplikation in Fremdsysteme (siehe Abschnitt 12).
- Kein Ausleitungsweg: Wie ein Abnehmer das Delta abholt, legt der Kunde fest.
- Zunächst nur HANA. Andere Datenbanken und Pool-/Clustertabellen sind
  ausgeklammert.
- Nicht für S/4HANA Public Cloud: Dort sind weder Trigger noch natives SQL
  möglich.

### Voraussetzungen

- Die RAP-Anwendungen (Abschnitte 8 und 9) setzen ein S/4HANA-Release mit
  RAP und Draft voraus. Das genaue Mindest-Release ist im POC festzulegen. ECC
  auf HANA scheidet damit für die Oberflächen aus.
- Das Anlegen von Triggern braucht natives SQL und damit klassisches ABAP. Das
  Verfahren ist deshalb nicht vollständig in ABAP Cloud umsetzbar. Der
  klassische Anteil ist nach dem Tier-Modell gekapselt (Abschnitt 5.7).
- Die generierten Tabellen sind klassische Dictionary-Tabellen (Abschnitt 6.1).
  Der Kern des Verfahrens (Tabellen, Trigger, AMDP) hängt damit nicht an einem
  bestimmten S/4HANA-Release.

## 2. Begriffe

| Begriff | Bedeutung |
|---|---|
| Quelltabelle | Die überwachte Datenbanktabelle, z. B. `VBAK` |
| Stufe | Ausbaustufe 1, 2 oder 3 je Tabelle (Abschnitt 4) |
| Logtabelle | Schreiboptimierte Tabelle, in die der Trigger schreibt |
| DPT | Delta-Pointer-Tabelle: ein Satz je geändertem Schlüssel |
| Historie | Ein Satz je Änderung, ab Stufe 2 |
| Batch | Monoton steigende Nummer, die der Übertragungsjob vergibt; sie ist der Pointer |
| Recordmode | Art des Satzes: N, C, B, A oder D (Abschnitt 4.1) |
| Konsistenzgruppe | Tabellen, die gemeinsam übertragen werden, z. B. `VBAK` und `VBAP` |
| Haltefrist | Zeitfenster, nach dem Daten vom Cleanup-Job gelöscht werden |
| Abnehmer | Wer das Delta liest und sich seinen letzten Batch merkt |

## 3. Überblick

```mermaid
flowchart LR
    APP[Anwendung] -->|INSERT / UPDATE / DELETE| SRC[(Quelltabelle)]
    SRC -->|Trigger| LOG[(Logtabelle)]
    LOG -->|Übertragungsjob vergibt Batch| DPT[(DPT)]
    LOG -->|ab Stufe 2| HIS[(Historie)]
    CLEAN[Cleanup-Job] -->|Haltefrist| HIS
    CLEAN --> DPT
    DPT --> V1[Delta-View Stand]
    SRC --> V1
    HIS --> V2[Delta-View Verlauf / Abbild]
    CFG[RAP: Einstellungen] -.-> LOG
    MON[RAP: Monitor] -.-> RUN[(Status und Laufprotokoll)]
```

1. Der Trigger auf der Quelltabelle schreibt bei jeder Änderung einen Satz in
   die Logtabelle. Das geschieht innerhalb der Geschäftstransaktion.
2. Der Übertragungsjob liest die committeten Logsätze, vergibt eine
   Batch-Nummer, schreibt DPT und Historie und löscht genau diese Logsätze.
3. Delta-Views liefern die Sätze eines Batch-Bereichs.
4. Der Cleanup-Job löscht Daten jenseits der Haltefrist.
5. Einstellungen und Überwachung laufen über zwei RAP-Anwendungen.

## 4. Ausbaustufen

Die drei Fragen aus Abschnitt 1 sind keine drei Verfahren, sondern drei
Ausbaustufen derselben Pipeline. Die Stufe wird je Tabelle eingestellt.

| | 1 Stand | 2 Verlauf | 3 Abbild |
|---|---|---|---|
| Frage | Was muss ich neu laden? | Wann hat sich welcher Schlüssel geändert? | Wie haben sich die Daten geändert? |
| Zieltabelle | DPT | Historie, nur Schlüssel | Historie mit Feldern |
| Trigger schreibt | Schlüssel | Schlüssel | Schlüssel und Felder; bei Update zwei Sätze |
| Recordmode | N, C, D | N, C, D | N, B, A, D |
| Wachstum | begrenzt durch Zeilenzahl | linear, schmal | linear, breit |
| Lesen | Join DPT mit Quelltabelle | nur Historie | nur Historie |
| Werte | Stand zum Lesezeitpunkt | keine | Stand zum Änderungszeitpunkt |
| Haltefrist | nur für gelöschte Schlüssel | Pflicht | Pflicht |
| Kosten im Trigger | gering | gering | hoch |

Die DPT wird standardmäßig auch in Stufe 2 und 3 geführt. Sie dient als
Rückfallebene: Fällt ein Abnehmer aus der Haltefrist der Historie, holt er das
Nettodelta aus der DPT, statt die Tabelle vollständig neu zu laden.

### 4.1 Recordmode

| Wert | Bedeutung | Stufen |
|---|---|---|
| N | Neu angelegt | 1, 2, 3 |
| C | Geändert, ohne Abbild | 1, 2 |
| B | Before-Image einer Änderung | 3 |
| A | After-Image einer Änderung | 3 |
| D | Gelöscht; in Stufe 3 mit den letzten Werten | 1, 2, 3 |

Ändert ein `UPDATE` den Schlüssel, wird es als D für den alten und N für den
neuen Schlüssel erfasst.

## 5. Zentrale Entwurfsentscheidungen

### 5.1 Der Pointer ist eine Batch-Nummer, kein Zeitstempel

Ein Zeitstempel aus dem Trigger entsteht zur Statement-Zeit, der Commit kommt
später. Eine lange Transaktion würde mit einem alten Zeitstempel committen,
nachdem ein Abnehmer bereits „alles bis X“ gelesen hat. Die Änderung ginge
verloren.

Deshalb vergibt der Übertragungsjob den Pointer. Er sieht nur committete
Logsätze und schreibt Zieltabellen und neuen Stand in einer einzigen
Transaktion. Ein Abnehmer sieht einen Batch damit ganz oder gar nicht.

Der Zeitstempel aus dem Trigger wird zusätzlich mitgeführt. Er beantwortet das
„Wann“ in Stufe 2, taugt aber nicht als Lesegrenze.

### 5.2 Zwei Stufen der Verarbeitung, Historie getrennt vom Log

Würde der Trigger die Zieltabellen direkt schreiben, entstünden Sperren auf
häufig geänderten Schlüsseln innerhalb der Geschäftstransaktion. Das reine
Einfügen in die Logtabelle vermeidet das.

Die Historie ist eine eigene Tabelle und nicht die Logtabelle selbst. Das Log
bleibt dadurch klein, und der Trigger ist unabhängig von der Länge der
Haltefrist gleich schnell.

### 5.3 Recordmode in Stufe 1 hängt vom Abnehmer ab

Ob ein Schlüssel „neu“ oder „geändert“ ist, hängt vom Stand des Abnehmers ab:
Ein Satz, der in Batch 5 angelegt und in Batch 9 geändert wurde, ist für einen
Abnehmer auf Stand 3 ein N und für einen auf Stand 7 ein C.

Die DPT führt deshalb den Batch der letzten Anlage (`CREATED_BATCH`) und ein
Löschkennzeichen (`DELETED`). Die Delta-View leitet den Recordmode je Abfrage
ab:

1. `DELETED` gesetzt: D
2. sonst `CREATED_BATCH` größer als der Stand des Abnehmers: N
3. sonst: C

Einschränkungen:

- Wurde ein Schlüssel innerhalb des Fensters gelöscht und neu angelegt, erhält
  der Abnehmer ein N, obwohl er den alten Satz noch hat. Das Ziel muss N und C
  deshalb als Upsert behandeln.
- Ein D kann einen Schlüssel betreffen, den der Abnehmer nie gesehen hat. Das
  ist harmlos.

### 5.4 Konsistenzgruppen

Mit einem Pointer je Tabelle könnte ein Abnehmer Positionen ohne den
zugehörigen Kopf sehen. Tabellen, die fachlich zusammengehören, bilden deshalb
eine Konsistenzgruppe: Ein Joblauf überträgt sie in einer Transaktion und
vergibt dieselbe Batch-Nummer.

### 5.5 Einstellen, Generieren und Aktivieren sind getrennt

- **Einstellen:** Welche Tabellen, Stufen, Felder und Fristen gelten, steht in
  der Konfiguration (Abschnitt 8) und wird transportiert.
- **Generieren:** Logtabelle, DPT, Historie, Delta-Views und die
  Übertragungsklasse sind Entwicklungsobjekte. Sie entstehen im
  Entwicklungssystem und werden transportiert, weil ein Produktivsystem keine
  Entwicklungsobjekte anlegen darf. Der Generator legt alle Objekte einer
  Tabelle in einer Operation an und aktiviert sie gemeinsam. Die Typen der
  Schlüsselfelder übernimmt er unverändert aus der Quelltabelle. Eine aktive
  Tabelle generiert er nicht neu; sie muss vorher deaktiviert werden.
- **Aktivieren:** Trigger und Sequenz sind Datenbankobjekte außerhalb des
  Dictionary. Sie werden in jedem System einzeln angelegt.

### 5.6 Überwachung zeigt nur Metadaten

Die RAP-Anwendung zur Überwachung zeigt Zähler, Zeitpunkte, Batch-Nummern und
Prüfergebnisse. Schlüssel und Feldwerte der überwachten Tabellen erscheinen
dort nicht. Sie kann deshalb breit berechtigt werden.

### 5.7 ABAP Cloud und Tier-Modell

Der Code folgt dem dreistufigen Erweiterungsmodell. Was in ABAP Cloud geht,
liegt in Tier 1. Der Rest liegt in Tier 2 hinter einer freigegebenen
Schnittstelle. Tier 3 (klassisches ABAP ohne Kapselung) bleibt leer.

| Tier | Inhalt | Pakete |
|---|---|---|
| 1 ABAP Cloud | Dictionary, Einstellungen, Ablaufsteuerung, Jobs, RAP-Anwendungen; nur freigegebene APIs | `ZTDP_T1_CORE`, `ZTDP_T1_CONFIG`, `ZTDP_T1_MONITOR`, `ZTDP_T1_DEMO` |
| 2 Klassisches ABAP, gekapselt | Trigger und Sequenz per ADBC, Generator, Feldlisten aus dem Dictionary, die AMDP-Klassen je Tabelle, die Delta-Views | `ZTDP_T2_API`, `ZTDP_T2_GEN` |
| 3 Klassisches ABAP, ungekapselt | nichts | |

Warum Tier 2 nötig ist:

- **DDL:** ADBC (`CL_SQL_STATEMENT`) ist nicht für ABAP Cloud freigegeben.
- **AMDP:** Die Übertragung arbeitet bewusst mandantenübergreifend. ABAP Cloud
  lässt in AMDP nur mandantensichere Zugriffe zu.
- **Delta-Views:** Sie lesen die Quelltabelle. SAP-Tabellen wie `VBAK` sind für
  ABAP Cloud nicht freigegeben.
- **Generieren:** Die erzeugten Objekte sind klassisches ABAP. Die XCO-Bibliothek
  legt in ihrer Ausgabe für ABAP Cloud eine View aus Quelltext nur mit der
  Sprachversion ABAP Cloud an.
- **Dictionary lesen:** Die XCO-Bibliothek sieht in ihrer Ausgabe für ABAP Cloud
  keine SAP-Tabellen, die selbst nicht freigegeben sind (geprüft mit `T000`).
- **Systemkennung und Objektkatalog:** Für die Links in die ABAP Development
  Tools und die Angabe, ob ein generiertes Objekt vorhanden ist, gibt es in
  ABAP Cloud keinen freigegebenen Zugriff. `ZCL_TDP_DB_FACTORY` liefert beides
  über zwei kleine Methoden.
- **Festwerte der Domänen:** Die freigegebene View der SAP für Festwerte eigener
  Domänen zeigt nur Domänen in einer Softwarekomponente für ABAP Cloud. Die
  Wertehilfen lesen deshalb über `ZI_TDP_DomainValue` und
  `ZI_TDP_DomainValueText` aus Tier 2, beschränkt auf die Domänen `ZTDP*`.

Regeln:

- Tier 1 kennt Tier 2 nur über die Klasse `ZCL_TDP_DB_FACTORY`, die beiden
  Views für Festwerte und die Delta-Views. Alle tragen den Freigabevertrag C1.
- Eine freigegebene Klasse darf in ihren Signaturen nur freigegebene Typen
  verwenden. Die Typen aus Tier 1, die die Factory nennt, tragen deshalb
  ebenfalls C1: die Ausnahmeklasse `ZCX_TDP`, die sechs Interfaces
  `ZIF_TDP_DB`, `_TRANSFER`, `_CLEANUP`, `_GENERATOR`, `_DICTIONARY` und
  `_STATISTICS` sowie die Datenelemente `ZTDP_OBJECT_NAME`, `ZTDP_TABNAME`,
  `ZTDP_FIELDNAME`, `ZTDP_BATCHNO` und `ZTDP_ROW_COUNT`. Die Freigabe ist auch
  eine Zusage: Diese Objekte ändern sich nur noch verträglich.
- Die Schnittstellen `ZIF_TDP_DB`, `ZIF_TDP_TRANSFER`, `ZIF_TDP_CLEANUP`,
  `ZIF_TDP_GENERATOR` und `ZIF_TDP_DICTIONARY` sind in Tier 1 definiert. Tier 2
  implementiert sie.
- Tier 2 nimmt weder SQL noch Quelltext entgegen. `ZCL_TDP_DB` baut die Trigger
  und `ZCL_TDP_GENERATOR` die Objekte aus beschreibenden Angaben. Jeder Name
  wird geprüft, Werte werden als Parameter gebunden.
- Die AMDP-Methoden der Klassen je Tabelle sind privat. Nach außen stehen
  normale Methoden, die Datenbankfehler in `ZCX_TDP` umsetzen.
- Die Sprachversion ist eine Eigenschaft jedes einzelnen Objekts: Tier 1 trägt
  „ABAP for Cloud Development“, Tier 2 Standard-ABAP. Beide Tiers liegen in der
  Softwarekomponente `HOME` unter dem gemeinsamen Wurzelpaket `ZTDP_ALL`, damit
  das Projekt ein abapGit-Repository bildet. Eine eigene Softwarekomponente
  für Tier 1 würde ABAP Cloud für neue Objekte erzwingen, ließe sich aber nicht
  mit Tier 2 unter einer Wurzel zusammenfassen. Neue Objekte in Tier 1 werden
  deshalb ausdrücklich mit der Sprachversion ABAP Cloud angelegt; ATC mit der
  Variante `ABAP_CLOUD_DEVELOPMENT_DEFAULT` prüft das.
- Das Zielpaket des Generators (`ZTDP_T2_GEN`) liegt außerhalb der Wurzel. Was
  dort entsteht, ist systemspezifisch und gehört nicht ins Repository.
- Jobs laufen als Anwendungsjobs, Sperren über `CL_ABAP_LOCK_OBJECT_FACTORY`.

## 6. Datenmodell

Die Objektnamen sind Beispiele für die Quelltabelle `VBAK`. Alle Objekte liegen
im Kundennamensraum.

### 6.1 Je überwachter Tabelle (generiert)

**Namen und Objektart**

Logtabelle, DPT und Historie sind klassische Dictionary-Tabellen. Das
funktioniert auf allen Releases und mit der vorhandenen Generierung. Ein
Tabellenname darf 16 Zeichen lang sein, und das Dictionary lässt an 2. und
3. Stelle keinen Unterstrich zu. Die Präfixe der drei Tabellen sind deshalb
vierstellig: `ZD` für Delta, ein Buchstabe für die Art, ein Unterstrich.

| Objekt | Grenze | Präfix | Bleibt für den Namensstamm |
|---|---|---|---|
| Logtabelle | 16 | `ZDL_` | 12 |
| DPT | 16 | `ZDP_` | 12 |
| Historie | 16 | `ZDH_` | 12 |
| Delta-View | 30 | `ZTDP_D1_`, `ZTDP_D2_` | 22 |
| Übertragungsklasse | 30 | `ZCL_TDP_A_` | 20 |
| Trigger | 127 | `ZTDP_T_` | reichlich |

Die drei Tabellenpräfixe stehen in den globalen Einstellungen (Abschnitt 8.5)
und sind änderbar, falls sie mit eigenen Objekten des Kunden kollidieren. Das
kürzeste zulässige Präfix hat zwei Zeichen ohne Unterstrich (`ZL`, `ZP`, `ZH`);
damit bleiben 14 Zeichen für den Namensstamm.

**Namensstamm**

Jede überwachte Tabelle hat einen Namensstamm mit höchstens 12 Zeichen. Alle
generierten Objekte leiten ihren Namen daraus ab. Der Stamm wird beim Anlegen
der Tabelle in den Einstellungen vorgeschlagen, dort gespeichert und danach
nicht mehr neu berechnet. Der Vorschlag entsteht in dieser Reihenfolge:

1. **Tabellenname passt:** Der Stamm ist der Tabellenname. Aus `VBAK` wird
   `ZDL_VBAK`, `ZDP_VBAK` und `ZDH_VBAK`.
2. **Präfix ersetzen:** Eine Customizing-Tabelle (`ZTDP_PFX`) führt Präfixe,
   die entfernt werden, etwa `ZSD_` oder einen Namensraum wie `/SCWM/`. Aus
   `ZSD_ORDER_HEADER` wird `ZDP_ORDER_HEADER`. Ist das entfernte Präfix
   mindestens vier Zeichen lang, passt das Ergebnis immer.
3. **Eingabe:** Passt der Name dann noch nicht oder ist der Stamm schon
   vergeben, gibt der Benutzer ihn ein.

Vor dem Generieren wird geprüft, ob die Namen frei sind.

Zur Einordnung: Von den transparenten Tabellen ohne Namensraum im
Entwicklungssystem (SAP_BASIS 816, ohne Anwendungskomponente) haben 48 % einen
Namen mit höchstens 12 Zeichen; mit zweistelligen Präfixen wären es 70 %. Bei
längeren Namen von SAP-Tabellen greift Schritt 3.

**Technische Spalten**

Die technischen Spalten der generierten Tabellen tragen im Dictionary das
Präfix `TDP_` (`TDP_SEQ`, `TDP_BATCH`, `TDP_CREATED_BATCH`, `TDP_DELETED`,
`TDP_RECORDMODE`, `TDP_CHANGED_AT`). So kollidieren sie nicht mit Feldern der
Quelltabelle. Dieses Dokument nennt sie ohne Präfix.

**Logtabelle `ZDL_VBAK`**

| Feld | Inhalt |
|---|---|
| `MANDT` | Mandant der Quelltabelle; erstes Schlüsselfeld |
| `SEQ` | Laufende Nummer aus einer Datenbanksequenz, über alle Mandanten eindeutig; zweites Schlüsselfeld |
| `VBELN` | Übrige Schlüsselfelder der Quelltabelle |
| `RECORDMODE` | N, C, B, A oder D |
| `CHANGED_AT` | Zeitstempel aus dem Trigger |
| Felder laut Feldliste | nur Stufe 3 |

Der Mandant steht im Schlüssel, damit die Logtabelle mandantenabhängig ist. Bei
einer mandantenunabhängigen Quelltabelle ist `SEQ` der ganze Schlüssel. Kein
Sekundärindex, damit das Einfügen so billig wie möglich bleibt.

**DPT `ZDP_VBAK`**

| Feld | Inhalt |
|---|---|
| `MANDT`, `VBELN` | Schlüssel der Quelltabelle, zugleich Primärschlüssel |
| `BATCH` | Pointer: Batch der letzten Änderung |
| `CREATED_BATCH` | Batch der letzten Anlage; 0, wenn seit Aktivierung keine erfasst wurde |
| `DELETED` | Gesetzt, wenn die letzte Operation ein Löschen war |
| `CHANGED_AT` | Zeitstempel der letzten Änderung, nur Information |

Die DPT ist nach der Aktivierung leer. Sie enthält nur Schlüssel, die sich
seither geändert haben.

**Historie `ZDH_VBAK`** (ab Stufe 2)

| Feld | Inhalt |
|---|---|
| `MANDT`, `BATCH`, `SEQ` | Primärschlüssel; `BATCH`, `SEQ` ist zugleich die Lesereihenfolge |
| `VBELN` | Übrige Schlüsselfelder der Quelltabelle |
| `RECORDMODE` | N, C, D in Stufe 2; N, B, A, D in Stufe 3 |
| `CHANGED_AT` | Zeitstempel aus dem Trigger |
| Felder laut Feldliste | nur Stufe 3 |

Sätze der Historie werden nach dem Schreiben nicht mehr geändert.

Alle drei Tabellen stehen in der Datenpflege auf „nur Anzeige“: Sie sind in
der Datenvorschau lesbar, aber nicht von Hand pflegbar.

**Übertragungsklasse `ZCL_TDP_A_VBAK`**

Eine AMDP-Klasse mit dem statischen SQLScript für genau diese Tabelle. Sie
implementiert zwei Interfaces:

| Interface | Methode | Aufgabe |
|---|---|---|
| `ZIF_TDP_TRANSFER` | `TRANSFER` | Log in DPT und Historie übertragen (Abschnitt 7.3) |
| `ZIF_TDP_CLEANUP` | `CLEANUP` | Historie und gelöschte Schlüssel der DPT bereinigen (Abschnitt 7.6) |

### 6.2 Gemeinsame Tabellen

| Tabelle | Inhalt | Art |
|---|---|---|
| `ZTDP_GRP`, `ZTDP_TAB`, `ZTDP_FLD`, `ZTDP_GLOBAL`, `ZTDP_PFX` | Einstellungen (Abschnitt 8) | Konfiguration, transportiert |
| `ZTDP_CTL` | Je Konsistenzgruppe der letzte abgeschlossene Batch | Laufzeit |
| `ZTDP_BATCH` | Batch-Verzeichnis: Gruppe, Batch, Commit-Zeitpunkt | Laufzeit |
| `ZTDP_STAT` | Status und Zähler je Tabelle, darunter der älteste verfügbare Batch der Historie (`MIN_BATCH`) | Laufzeit |
| `ZTDP_RUN`, `ZTDP_RUN_T` | Laufprotokoll: Kopf je Lauf, Position je Tabelle | Laufzeit |
| `ZTDP_CHK` | Letztes Ergebnis je Prüfung und Tabelle | Laufzeit |

Das Batch-Verzeichnis übersetzt eine Haltefrist in eine Batch-Grenze. Es muss
mindestens so lange zurückreichen wie die längste Haltefrist der Gruppe.

**Mandantenbezug:** Alle gemeinsamen Tabellen sind mandantenunabhängig. Ein
Trigger gilt für die ganze Datenbanktabelle, und der Übertragungsjob vergibt
eine Batch-Nummer für die Sätze aller Mandanten. Einstellungen, Batch-Stand und
Status müssen deshalb in jedem Mandanten dieselben sein. Die generierten
Tabellen übernehmen dagegen das Mandantenfeld der Quelltabelle als erstes
Schlüsselfeld und sind damit mandantenabhängig. Das gilt für Logtabelle, DPT
und Historie. Über ABAP SQL und über die Delta-View sind dort nur die Sätze des
eigenen Mandanten sichtbar; die Mandantentrennung der Quelltabelle bleibt also
erhalten. Nur der Übertragungsjob arbeitet mit seiner Datenbankprozedur über
alle Mandanten.

## 7. Abläufe

### 7.1 Trigger

Der Trigger enthält keine Logik außer dem Einfügen in die Logtabelle.

| Ereignis | Stufe 1 und 2 | Stufe 3 |
|---|---|---|
| `INSERT` | N mit neuem Schlüssel | N mit neuen Werten |
| `UPDATE` | C mit Schlüssel | B mit alten, dann A mit neuen Werten |
| `DELETE` | D mit altem Schlüssel | D mit alten Werten |

Umsetzung von Stufe 3: Der Trigger schreibt neben dem Schlüssel die Felder des
Abbilds in die Logtabelle. Das sind die Nichtschlüsselfelder, die laut
Feldliste übertragen werden; Felder mit großem Inhalt sind ausgeschlossen. Bei
einem `UPDATE` ohne Schlüsseländerung entstehen zwei Logsätze, erst B aus der
alten, dann A aus der neuen Zeile; die Sequenz hält die Reihenfolge. Ändert
sich der Schlüssel, bleibt es bei D für den alten und N für den neuen
Schlüssel, beide mit ihren Werten. Der Trigger bleibt mit `UPDATE OF` auf die
änderungsrelevanten Felder beschränkt: Ändert sich nur ein Feld, das
übertragen wird, aber nicht änderungsrelevant ist, entsteht kein Abbild.

Skizze für Stufe 1 und 2, im POC gegen den konkreten HANA-Stand zu prüfen:

```sql
CREATE TRIGGER "ZTDP_T_VBAK_I" AFTER INSERT ON "VBAK"
REFERENCING NEW ROW AS n FOR EACH ROW
BEGIN
  INSERT INTO "ZDL_VBAK" ("SEQ", "MANDT", "VBELN", "RECORDMODE", "CHANGED_AT")
  VALUES ("ZTDP_SEQ".NEXTVAL, :n."MANDT", :n."VBELN", 'N', CURRENT_UTCTIMESTAMP);
END;
```

Hinweise:

- **Reihenfolge je Schlüssel:** Zeilensperren serialisieren Änderungen am
  selben Schlüssel. Die Reihenfolge der `SEQ` entspricht je Schlüssel deshalb
  der Commit-Reihenfolge. Bei HANA-Scale-out muss die Sequenz ohne Cache
  laufen; das ist im POC zu prüfen.
- **Statement-Trigger:** Mit Übergangstabellen löst eine Massenänderung ein
  Insert-Select statt vieler Einzelinserts aus. Das lohnt sich vor allem in
  Stufe 3. Die B-Sätze werden vor den A-Sätzen geschrieben. Statement-Trigger
  sind auch auf Spaltentabellen unterstützt. Bei Batch-Anweisungen läuft ein
  Statement-Trigger allerdings einmal je Batch-Eintrag. Ob ABAP-Massenoperationen
  davon profitieren, muss der POC messen; davon hängt der Vorschlagswert der
  Triggerart ab (Abschnitt 8.3).
- **Änderungsrelevante Felder:** Der Trigger wird mit `UPDATE OF <Spalten>` auf
  Änderungen bestimmter Felder beschränkt. Ein Vergleich von alt und neu im
  Triggerrumpf ist dafür nicht nötig.
- **Filter (geplant, nicht umgesetzt):** Archivierungsläufe und
  ausgeschlossene Mandanten sollen im Trigger ausgefiltert werden. Bis dahin
  erfasst der Trigger jede Änderung in allen Mandanten, auch Löschungen durch
  Archivierung.
- **Anlage:** ausschließlich aus ABAP heraus, nie mit HANA-Werkzeugen oder von
  außen (Abschnitt 12.2). Einen freigegebenen SAP-Baustein zum Anlegen von
  Triggern gibt es nicht: Das Dictionary bietet nur Bausteine zum Prüfen und
  Löschen (`DB_EXISTS_TRIGGER`, `DB_GET_TRIGGERS`, `DB_DROP_TRIGGER`). Die
  Klasse `ZCL_TDP_DB` setzt `CREATE TRIGGER` und `DROP TRIGGER` deshalb selbst
  per ADBC ab.
- **Prüfung:** Der Prüfjob liest die HANA-Katalogsicht `TRIGGERS`. Er braucht
  neben der Existenz auch Gültigkeit und Definition des Triggers.

Die Aussagen zu Statement-Triggern, `UPDATE OF` und zum Abfangen von Fehlern
stammen aus der SQL-Referenz für SAP HANA Cloud (Abschnitt 15). Für den
HANA-Stand des Zielsystems bestätigt sie der POC.

### 7.2 Fehlerverhalten des Triggers

Je Tabelle einstellbar:

| Variante | Wirkung | Folge |
|---|---|---|
| Abbrechen | Fehler im Trigger bricht die Buchung ab | Kein Datenverlust, aber Risiko eines Produktionsstillstands |
| Schlucken | Fehler wird abgefangen, Buchung läuft durch | Änderungen können fehlen; Tabelle erhält den Status „Lücke“ |

„Schlucken“ wird im Trigger mit `DECLARE EXIT HANDLER` umgesetzt.

Empfehlung für den POC: Abbrechen, damit Fehler sichtbar werden. Für einen
produktiven Einsatz ist „Schlucken mit Alarm und Neuinitialisierung“ die
realistischere Wahl.

### 7.3 Übertragungsjob

Je Konsistenzgruppe läuft höchstens ein Job (SAP-Sperre). Ein Lauf ist eine
Datenbanktransaktion. Die Klasse `ZCL_TDP_TRANSFER` steuert den Lauf. Die
Schritte 2 bis 5 laufen je Tabelle in der AMDP-Methode `TRANSFER` der
generierten Übertragungsklasse (Abschnitt 6.1), alle mit derselben
Batch-Nummer:

1. `n = LAST_BATCH + 1` aus `ZTDP_CTL` lesen.
2. Je Tabelle die Menge der sichtbaren `SEQ` aus der Logtabelle einmal
   festhalten, begrenzt auf die maximale Satzzahl je Lauf. Sichtbar sind nur
   committete Sätze.
3. Ab Stufe 2: diese Logsätze mit `BATCH = n` in die Historie schreiben.
4. DPT fortschreiben, je Schlüssel:
   - `BATCH = n`
   - `DELETED` nach dem letzten Logsatz des Schlüssels (höchste `SEQ`)
   - `CREATED_BATCH = n`, wenn ein N-Satz dabei ist
   - `CHANGED_AT` aus dem letzten Logsatz
5. Genau die festgehaltenen Logsätze löschen.
6. `LAST_BATCH = n` setzen, Eintrag in `ZTDP_BATCH` schreiben.
7. Commit.

Logsätze, die während des Laufs committet werden, gehören nicht zur
festgehaltenen Menge und kommen in den nächsten Lauf. Gibt es keine Logsätze,
wird kein Batch vergeben.

Warum AMDP je Tabelle:

- Das SQL ist statisch. Es wird beim Aktivieren im Entwicklungssystem geprüft
  und zusammen mit den generierten Tabellen transportiert.
- Die Klasse hängt nur an ihrer Tabelle. Ändert sich die Zusammensetzung einer
  Konsistenzgruppe, muss nichts neu generiert werden.
- AMDP erlaubt kein Commit. Den einzigen Commit setzt `ZCL_TDP_TRANSFER` nach
  der letzten Tabelle. Zwischen den Aufrufen darf kein impliziter
  Datenbank-Commit liegen.
- AMDP erlaubt kein DDL. Trigger und Sequenz werden deshalb weiter per ADBC
  angelegt (Abschnitt 7.1); dasselbe gilt für die Katalogabfragen des Prüfjobs.

Jeder Lauf mit Logsätzen und jeder fehlgeschlagene Lauf schreibt einen Eintrag
ins Laufprotokoll (Abschnitt 9.2). Ein erfolgreicher Lauf ohne Logsätze
hinterlässt keinen Eintrag, sonst bestünde das Protokoll bei einem Job im
Minutentakt fast nur aus Leerläufen; dass der Job läuft, zeigt der Zeitpunkt der
letzten Übertragung im Tabellenstatus. Bei einem Abbruch wird alles
zurückgerollt; der Protokolleintrag entsteht danach getrennt, damit auch
fehlgeschlagene Läufe sichtbar sind.

### 7.4 Delta lesen

Der Abnehmer hält seinen letzten gelesenen Batch `von` selbst.

**Stufe 1 (Stand)**

1. `bis = LAST_BATCH` lesen.
2. Delta-View mit `von < BATCH <= bis` lesen, bei Bedarf paketweise.
3. N und C per Upsert einspielen, D löschen.
4. `von = bis` merken.

```abap
define view entity ZTDP_D1_VBAK
  with parameters
    p_from : ztdp_batchno,
    p_to   : ztdp_batchno
  as select from zdp_vbak as dpt
    left outer join vbak as src on src.vbeln = dpt.vbeln
{
  key dpt.vbeln,
      dpt.batch,
      dpt.changed_at,
      case when dpt.deleted = 'X'                          then 'D'
           when dpt.created_batch > $parameters.p_from     then 'N'
           else 'C' end                                    as recordmode,
      src.erdat,
      src.auart
      // weitere Felder laut Feldliste
}
where dpt.batch >  $parameters.p_from
  and dpt.batch <= $parameters.p_to
  and ( dpt.deleted = 'X' or src.vbeln is not null )
```

Eigenschaften:

- **Mindestens einmal:** Ändert sich ein Satz während des Lesens erneut,
  wandert er in einen späteren Batch und erscheint im nächsten Delta. Es geht
  nichts verloren; ein Satz kann aber zweimal geliefert werden.
- **Werte sind aktuell, nicht historisch.**
- **Archivierte Sätze:** Ein nicht gelöschter Schlüssel ohne Satz in der
  Quelltabelle wird nicht geliefert (letzte Bedingung der View). Solange der
  Trigger Archivierungsläufe nicht ausfiltert, kommt eine Löschung durch
  Archivierung als D an.
- **Keine berechtigungsgefilterte Quelle:** Die View liest die Quelltabelle
  direkt. Die Berechtigungsprüfung gehört an den Zugriff auf die Delta-View.

**Stufe 2 und 3 (Verlauf, Abbild)**

1. `bis = LAST_BATCH` und `MIN_BATCH` der Tabelle lesen.
2. Ist `von < MIN_BATCH - 1`, liegt der Stand außerhalb der Haltefrist. Das
   Lesen wird abgelehnt; der Abnehmer weicht auf Stufe 1 aus oder
   initialisiert neu.
3. Historie mit `von < BATCH <= bis` lesen, sortiert nach `BATCH`, `SEQ`.
4. `von = bis` merken.

Eigenschaften:

- **Stabile Fenster:** Ein Batch-Bereich liefert immer dasselbe. Paketweises
  Lesen und Wiederholen sind unkritisch.
- **Prüfung ist Pflicht:** Ohne Schritt 2 fehlen dem Abnehmer nach einem
  Cleanup stillschweigend Änderungen. Die Klasse `ZCL_TDP_WINDOW` kapselt die
  Prüfung und liefert das Lesefenster; wer die View direkt liest, muss sie
  selbst durchführen.

Die Verlaufs-View `ZTDP_D2_VBAK` liest nur die Historie: Batch, laufende
Nummer, Schlüsselfelder ohne Mandant, Recordmode und Zeitstempel, mit denselben
Parametern `p_from` und `p_to` wie die View für den Stand.

In Stufe 3 trägt dieselbe View zusätzlich die Felder des Abbilds, gelesen aus
der Historie und nicht aus der Quelltabelle: der Stand zum Änderungszeitpunkt.
Ein Abnehmer spielt N und A als Upsert ein, D als Löschen; B liefert die Werte
vor der Änderung, etwa um Summen fortzuschreiben. Die View für den Stand
(`ZTDP_D1_…`) und die DPT bleiben in Stufe 3 unverändert als Rückfallebene.

`ZCL_TDP_WINDOW` prüft auch das Lesen über die DPT: Ein Stand vor der
Aktivierung der Tabelle wird abgelehnt, ebenso jede Tabelle, die nicht aktiv
ist. Das schließt den Status „Lücke“ ein.

### 7.5 Initialisierung

Je Tabelle:

1. Logtabelle, DPT und Historie leeren. Was vor der Aktivierung erfasst wurde,
   darf kein Abnehmer mehr lesen.
2. Trigger aktivieren.
3. Aktuellen `LAST_BATCH` als Startstand `von` merken; `MIN_BATCH` wird auf
   den nächsten Batch gesetzt.
4. Quelltabelle vollständig lesen.
5. Delta ab `von` lesen.

Die Schritte 1 bis 3 führt die Aktivierung aus, die Schritte 4 und 5 der
Abnehmer. Jede Änderung während des Vollabzugs fällt bereits unter den Trigger
und kommt im ersten Delta noch einmal.

Jede Aktivierung ist damit eine Initialisierung, auch die erneute Aktivierung
einer aktiven Tabelle und die Neuinitialisierung nach einer Lücke. Ein Abnehmer
mit einem Stand vor der Aktivierung wird abgelehnt und muss neu laden.

### 7.6 Cleanup-Job

Der Cleanup-Job läuft periodisch und arbeitet je Tabelle:

1. **Historie:** Über das Batch-Verzeichnis die Batch-Grenze zur Haltefrist
   bestimmen. `MIN_BATCH` auf die Grenze plus eins setzen und alle älteren
   Historiensätze löschen, beides in einer Transaktion.
2. **DPT:** Sätze mit `DELETED` löschen, deren Batch älter als die Haltefrist
   für gelöschte Schlüssel ist.
3. **Verwaltungsdaten:** Laufprotokoll und Batch-Verzeichnis jenseits ihrer
   Haltefrist löschen.

Die Schritte 1 und 2 laufen in der AMDP-Methode `CLEANUP` der generierten
Übertragungsklasse (Abschnitt 6.1). Die Klasse `ZCL_TDP_CLEANUP` steuert den
Lauf je Konsistenzgruppe:

- Sie hält dieselbe Sperre wie der Übertragungsjob. Übertragung und Cleanup
  einer Gruppe laufen also nie gleichzeitig.
- `MIN_BATCH` rückt nur vor, nie zurück.
- Eine Haltefrist von 0 Tagen bedeutet: nichts löschen.
- Das Batch-Verzeichnis bleibt so weit erhalten, wie die längste Haltefrist der
  Gruppe zurückreicht.
- Jeder Lauf steht mit den gelöschten Sätzen je Tabelle im Laufprotokoll.

Bei großen Mengen wird in Paketen gelöscht. Eine Partitionierung der Historie
nach Batch-Bereich würde das Löschen durch das Verwerfen von Partitionen
ersetzen; das wird erst nach Messung im POC entschieden.

## 8. Einstellungen als RAP-Objekt

Alle Einstellungen liegen in einem RAP-Geschäftsobjekt mit Draft und werden
über eine Fiori-Elements-Anwendung gepflegt.

### 8.1 Struktur

```mermaid
flowchart TD
    G[Konsistenzgruppe] --> T[Tabelle]
    T --> F[Feld]
    GL[Globale Einstellungen]
```

- **Konsistenzgruppe** ist ein eigenes Geschäftsobjekt.
- **Tabelle** ist ebenfalls eine Wurzel und verweist auf ihre Gruppe.
- **Feld** ist Kind der Tabelle.
- **Globale Einstellungen** sind ein eigenes Objekt mit genau einem Satz.

Das Diagramm zeigt die fachliche Ordnung. Technisch ist die Tabelle kein Kind
der Gruppe: Ihr Schlüssel ist allein der Tabellenname, die Gruppe ist ein
Attribut. So sperrt die Pflege einer Tabelle nicht die ganze Gruppe, und eine
Tabelle lässt sich einer anderen Gruppe zuordnen, solange sie nicht aktiv ist.

Die Einstellungstabellen sind mandantenunabhängig (Abschnitt 6.2). RAP verlangt
dann dieselben Schlüssel in den Draft-Tabellen, also ebenfalls ohne Mandant.
Ein Entwurf ist deshalb in allen Mandanten sichtbar.

### 8.2 Konsistenzgruppe

| Einstellung | Bedeutung | Vorschlag |
|---|---|---|
| Gruppe, Beschreibung | Kennung und Text | |
| Takt Übertragungsjob | Abstand der Läufe in Minuten | 5 |
| Maximale Logsätze je Lauf | Begrenzt die Größe einer Transaktion | 1.000.000 |
| Aktiv | Gruppe wird übertragen | |

### 8.3 Tabelle

| Einstellung | Bedeutung | Vorschlag | Änderung bei aktiver Tabelle |
|---|---|---|---|
| Tabellenname | Quelltabelle | | nein |
| Namensstamm | Bestandteil aller generierten Objektnamen, höchstens 12 Zeichen (Abschnitt 6.1) | aus dem Tabellennamen abgeleitet | nein |
| Stufe | 1 Stand, 2 Verlauf, 3 Abbild | 1 | neu generieren |
| DPT führen | In Stufe 2 und 3 abschaltbar | ja | neu generieren |
| Haltefrist Historie | Tage; Pflicht ab Stufe 2 | 14 | sofort wirksam |
| Haltefrist gelöschte Schlüssel | Tage, für die DPT | 90 | sofort wirksam |
| Triggerart | Zeile oder Statement | Statement | Trigger neu anlegen |
| Fehlerverhalten | Abbrechen oder Schlucken | Abbrechen | Trigger neu anlegen |
| Schwellwert Rückstand | Logsätze, ab denen der Monitor warnt | 1.000.000 | sofort wirksam |
| Schwellwert Logalter | Minuten, ab denen der Monitor warnt | 30 | sofort wirksam |

Stand der Umsetzung: Solange Trigger bestehen können (Status Aktiv oder
Lücke), sind Gruppe, Namensstamm, Stufe und „DPT führen“ gesperrt, ebenso die
Feldeinstellungen (Nachricht 056). Für eine solche Änderung wird die Tabelle
erst deaktiviert, danach neu generiert und wieder aktiviert.

Geplant, aber nicht umgesetzt sind die Einstellungen „Archivierung ausfiltern“
(Löschungen durch Archivierung nicht erfassen) und „Mandantenfilter“ (nur
bestimmte Mandanten erfassen). Die Pflege bietet sie deshalb nicht an. Die
Spalten `FILTER_ARCHIVE` und `CLIENT_FILTER` der Tabelle `ZTDP_TAB` sind dafür
vorgesehen und werden nicht ausgewertet.

### 8.4 Feld

Beim Anlegen einer Tabelle wird die Feldliste aus dem Dictionary vorbelegt.

| Einstellung | Bedeutung | Vorschlag |
|---|---|---|
| Feldname | Feld der Quelltabelle | |
| Schlüsselfeld | Nur Anzeige; Schlüsselfelder sind immer dabei | |
| Übertragen | Stufe 1: Feld erscheint in der Delta-View. Stufe 3: Feld ist Teil des Abbilds | ja, außer LOB-Felder |
| Änderungsrelevant | Eine Änderung nur dieses Felds löst eine Erfassung aus | ja |

Die Feldliste begrenzt in Stufe 3 die Breite der Historie und den Umfang
personenbezogener Daten. LOB-Felder sind ausgeschlossen. Eine Änderung der
Feldliste erfordert neues Generieren.

### 8.5 Globale Einstellungen

| Einstellung | Bedeutung | Vorschlag |
|---|---|---|
| Haltefrist Laufprotokoll | Tage | 90 |
| Takt Cleanup-Job | | täglich |
| Takt Prüfjob | | stündlich |
| Präfix Logtabelle | Präfix der generierten Logtabellen | `ZDL_` |
| Präfix DPT | Präfix der generierten Delta-Pointer-Tabellen | `ZDP_` |
| Präfix Historie | Präfix der generierten Historientabellen | `ZDH_` |
| Paket | Entwicklungspaket der generierten Objekte | |

Die zu ersetzenden Präfixe für den Namensstamm (Abschnitt 6.1) stehen in einer
eigenen Customizing-Tabelle `ZTDP_PFX`.

### 8.6 Prüfungen beim Speichern

- Die Tabelle existiert, ist eine transparente Tabelle und keine View.
- Die Tabelle hat einen Primärschlüssel und ist nicht schon einer anderen
  Gruppe zugeordnet.
- Ab Stufe 2 ist eine Haltefrist für die Historie gepflegt.
- Mindestens ein Nichtschlüsselfeld ist änderungsrelevant.
- Kein LOB-Feld ist zum Übertragen markiert.
- Einstellungen, die bei aktiver Tabelle nicht änderbar sind, sind gesperrt.

### 8.7 Aktionen und Status

| Aktion | Wirkung | System |
|---|---|---|
| Generieren | Legt Logtabelle, DPT, Historie, Delta-Views und Übertragungsklasse an | Entwicklung |
| Aktivieren | Legt Trigger und Sequenz an, setzt den Startstand | jedes |
| Deaktivieren | Entfernt die Trigger | jedes |
| Neu initialisieren | Leert DPT und Historie, setzt den Startstand neu | jedes |
| Prüfen | Stößt die Prüfungen aus Abschnitt 9.3 sofort an | jedes |

Das Anlegen von Datenbankobjekten schließt die laufende Transaktion ab und
darf deshalb nicht innerhalb der RAP-Verarbeitung geschehen. Die Aktionen
tragen nur eine Anforderung ein. Ein Hintergrundprozess führt sie aus und
schreibt das Ergebnis ins Laufprotokoll.

Der Hintergrundprozess ist das Background Processing Framework: Die
Sicherungsphase übergibt die Anforderung als Operation (`ZCL_TDP_BG_ACTION`),
sie startet mit dem Commit. Eine eigene Anforderungstabelle braucht es dafür
nicht. Die Aktionen stehen nur am gespeicherten Satz zur Verfügung, nicht am
Entwurf, und hängen am Status: Generieren nur, solange die Tabelle nicht aktiv
ist; Aktivieren aus den Status Generiert, Lücke und Aktiv (dann als
Neuinitialisierung); Deaktivieren aus Aktiv und Lücke.

Status je Tabelle:

| Status | Bedeutung |
|---|---|
| Neu | Eingestellt, Objekte noch nicht generiert |
| Generiert | Objekte vorhanden, Trigger nicht aktiv |
| Aktiv | Trigger aktiv, Übertragung läuft |
| Lücke | Änderungen können fehlen; Lesen ist gesperrt, Neuinitialisierung nötig |
| Fehler | Letzte Aktion oder letzter Lauf ist fehlgeschlagen |

Generierte Objekte dürfen nie älter sein als die Einstellungen, zu denen
aktiviert wird. Dafür sorgen zwei Sperren:

- **Rückfall auf Neu:** Ändert sich an einer Tabelle im Status Generiert die
  Stufe, der Namensstamm, „DPT führen“ oder bei einem Feld „Übertragen“, setzt
  das Sichern den Status auf Neu (Nachricht 055). Aktivieren ist dann erst
  nach dem Generieren wieder möglich. Die Änderungsrelevanz eines Felds steht
  nur im Trigger und löst den Rückfall nicht aus.
- **Prüfung in der Aktivierung:** `ZCL_TDP_ACTIVATOR` bricht mit Nachricht 034
  ab, wenn eine generierte Tabelle fehlt, die die eingestellte Stufe verlangt,
  etwa die Historie ab Stufe 2, oder wenn ihre Spalten nicht zu den
  Einstellungen passen: Logtabelle und Historie führen außer Schlüssel und
  technischen Spalten genau die Felder des Abbilds (in Stufe 1 und 2 keine),
  die DPT keine. Das geschieht, bevor etwas geleert oder ein Trigger angelegt
  wird.

Die Prüfung in der Aktivierung vergleicht die Tabellen, nicht die
Übertragungsklasse und die Views. Dass auch sie zum Stand der Einstellungen
gehören, sichert der Rückfall auf Neu; wer die Einstellungstabellen an der
Oberfläche vorbei ändert, umgeht ihn. Ein Wechsel zwischen Stufe 1 und 2 ohne
neues Generieren fällt in der Aktivierung nur auf, wenn die Historie fehlt.

Die generierten Objekte einer Tabelle zeigt die Oberfläche als Liste, in der
Pflege und im Monitor: Art, Name als Link in die ABAP Development Tools
(`adt://<SID>/…`) und eine Ampel, ob das Objekt im Objektkatalog steht. Die
Liste folgt den Einstellungen; ein Objekt, das fehlt, obwohl die Einstellungen
es verlangen, ist damit ohne Prüflauf sichtbar.

Felder mit Schlüsselwerten (Stufe, Status, Triggerart, Fehlerverhalten,
Laufart, Ergebnis, Gruppe, Tabelle) haben Wertehilfen. Die Texte der Festwerte
stehen an den Domänen, deutsch und englisch; ohne Übersetzung erscheint der
deutsche Text. Gelesen werden sie über die freigegebenen Views aus Tier 2
(Abschnitt 5.7).

### 8.8 Transport und Berechtigung

- Einstellungen und generierte Objekte werden gemeinsam transportiert. Der
  Status und das Aktivieren sind systemlokal.
- Eigenes Berechtigungsobjekt mit getrennten Aktivitäten für Pflegen,
  Generieren, Aktivieren und Neuinitialisieren. Aktivieren im Produktivsystem
  ist die kritische Berechtigung, weil es Trigger auf Produktivtabellen anlegt.
- Die Einstellungen führen Anleger, Änderer und Zeitpunkte.

## 9. Protokoll und Monitor als RAP-Objekt

Ein zweites, nur lesendes RAP-Geschäftsobjekt zeigt den Zustand des Verfahrens.
Es enthält ausschließlich Metadaten (Abschnitt 5.6). Die einzigen Eingriffe sind
die Aktionen „Prüfen“ und „Zähler aktualisieren“.

Umsetzung: Der Service `ZUI_TDP_MONITOR_O4` stellt fünf Entitäten bereit:
Tabellenstatus, Laufprotokoll, Läufe je Tabelle, Prüfergebnisse und den Stand
der Konsistenzgruppen. Nur der Tabellenstatus hat Verhalten (unmanaged, ohne
eigene Datenhaltung) und trägt die Aktion „Prüfen“; die übrigen Entitäten sind
reine Views. Eine eigene Aktion „Zähler aktualisieren“ gibt es nicht, weil der
Prüflauf die Zähler ohnehin neu ermittelt.

### 9.1 Tabellenstatus

Ein Satz je überwachter Tabelle, gespeichert in `ZTDP_STAT`. Die Jobs
schreiben ihn fort; die Anwendung liest ihn nur. Jeder Wert trägt den
Zeitpunkt seiner Ermittlung.

| Angabe | Quelle |
|---|---|
| Status und Ampel | Einstellungen, Prüfergebnisse |
| Stufe, Konsistenzgruppe | Einstellungen |
| Aktuelle Batch-Nummer | `ZTDP_CTL` |
| Letzter Übertragungslauf: Zeitpunkt, Dauer, Ergebnis | Übertragungsjob |
| Sätze im Log (Rückstand), Alter des ältesten Logsatzes | Übertragungsjob, Prüfjob |
| Sätze in der DPT, davon gelöscht | Prüfjob |
| Sätze in der Historie | Prüfjob |
| Ältester verfügbarer Batch der Historie und dessen Zeitpunkt | Cleanup-Job |
| Letzter Cleanup-Lauf: Zeitpunkt, gelöschte Sätze | Cleanup-Job |
| Letzte Trigger-Prüfung: Zeitpunkt, Ergebnis | Prüfjob |
| Letzte Aktivierung oder Neuinitialisierung: Zeitpunkt, Benutzer | Hintergrundprozess |
| Änderungen je Tag, Mittel der letzten 7 Tage | Laufprotokoll |

Der „älteste verfügbare Batch mit Zeitpunkt“ sagt einem Abnehmer, wie weit er
zurücklesen kann.

### 9.2 Laufprotokoll

Ein Kopfsatz je Lauf, eine Position je betroffener Tabelle.

| Angabe | Ebene |
|---|---|
| Laufart: Übertragung, Cleanup, Prüfung, Aktivierung, Deaktivierung, Neuinitialisierung | Kopf |
| Konsistenzgruppe, Start, Ende, Dauer | Kopf |
| Ergebnis: erfolgreich, Warnung, Fehler; Meldungstext | Kopf |
| Vergebene Batch-Nummer | Kopf, nur Übertragung |
| Gelesene Logsätze | Position |
| Geschriebene Sätze in DPT und Historie | Position |
| Anzahl je Recordmode | Position |
| Gelöschte Sätze | Position, nur Cleanup |

Das Laufprotokoll hat eine eigene Haltefrist (Abschnitt 8.5).

### 9.3 Prüfungen

Der Prüfjob läuft periodisch und auf Anforderung. Je Tabelle und Prüfung wird
das letzte Ergebnis mit Messwert, Schwellwert und Zeitpunkt gespeichert. Die
schlechteste Einzelprüfung bestimmt die Ampel der Tabelle.

| Prüfung | Gelb | Rot |
|---|---|---|
| Trigger vorhanden und gültig | | Trigger fehlt oder ist ungültig |
| Trigger passt zu den Einstellungen (Stufe, Feldliste) | | Abweichung |
| Feldliste passt zur Quelltabelle | Neues Feld in der Quelltabelle | Übertragenes Feld fehlt |
| Generierte Objekte vorhanden und aktiv | | Objekt fehlt |
| Sequenz vorhanden | | Sequenz fehlt |
| Übertragungsjob eingeplant | | Kein Job eingeplant |
| Letzter erfolgreicher Übertragungslauf | Älter als 3 Takte | Älter als 10 Takte |
| Rückstand im Log | Über Schwellwert | Über dem Zehnfachen |
| Alter des ältesten Logsatzes | Über Schwellwert | Über dem Zehnfachen |
| Letzter Cleanup-Lauf | Älter als 2 Takte | Älter als 7 Takte |
| Älteste Historie gegen Haltefrist | Mehr als einen Tag darüber | Mehr als sieben Tage darüber |
| Batch-Stände stimmig | | Batch in DPT oder Historie größer als `LAST_BATCH` |
| Fehler in den letzten Läufen | Ein Fehler | Drei Fehler in Folge |
| Status | | Lücke oder Fehler |

Stellt der Prüfjob einen fehlenden oder ungültigen Trigger fest, setzt er die
Tabelle auf „Lücke“. Das Lesen ist damit gesperrt, bis neu initialisiert wurde.
Die Übertragung lässt eine Tabelle mit Lücke aus; die erneute Aktivierung ist
die Neuinitialisierung.

Die Klasse `ZCL_TDP_CHECK` führt den Prüflauf je Konsistenzgruppe aus. Die
Bewertung ist von der Ermittlung der Fakten getrennt und rein rechnerisch.
Prüfungen ohne Grundlage, etwa ohne Schwellwert, liefern kein Ergebnis. Die
Zähler über alle Mandanten liefert die generierte Klasse je Tabelle
(`ZIF_TDP_STATISTICS`), nur als Anzahlen, Batch-Nummern und Zeitpunkte.

Noch nicht umgesetzt sind drei Prüfungen: „Trigger passt zu den
Einstellungen“, „Übertragungsjob eingeplant“ und der optionale Abgleich.

**Abgleich (optional):** Eine teurere Prüfung vergleicht Inhalte, etwa ob alle
nicht gelöschten Schlüssel der DPT in der Quelltabelle existieren oder ob in
Stufe 3 das letzte After-Image einer Stichprobe mit der Quelltabelle
übereinstimmt. Sie läuft selten und getrennt vom Prüfjob. Auch sie zeigt nur
Zähler der Abweichungen.

### 9.4 Weitere nützliche Angaben

- **Speicherbedarf** von Log, DPT und Historie je Tabelle.
- **Laufzeittrend** des Übertragungsjobs.
- **Abnehmer (optional):** Abnehmer melden ihren zuletzt gelesenen Batch. Der
  Monitor zeigt dann den Rückstand je Abnehmer und warnt, bevor einer aus der
  Haltefrist fällt. Das Lesen selbst bleibt davon unabhängig.

### 9.5 Benachrichtigung

Zunächst zeigt nur der Monitor den Zustand an. Ob und wie bei Rot aktiv
benachrichtigt wird, ist offen (Abschnitt 14).

## 10. Betrieb

### 10.1 Jobs

| Job | Takt | Aufgabe |
|---|---|---|
| Übertragung | je Gruppe, Minuten | Log in DPT und Historie übertragen |
| Cleanup | täglich | Haltefristen durchsetzen |
| Prüfung | stündlich | Prüfungen aus 9.3, Zähler in `ZTDP_STAT` |
| Hintergrundprozess | auf Anforderung | Generieren, Aktivieren, Neuinitialisieren |

Übertragung, Cleanup und Prüfung sind Anwendungsjobs. Je Job gibt es einen
Jobkatalogeintrag und eine Jobvorlage:

| Job | Klasse | Jobkatalogeintrag | Jobvorlage |
|---|---|---|---|
| Übertragung | `ZCL_TDP_JOB_TRANSFER` | `ZTDP_JC_TRANSFER` | `ZTDP_JT_TRANSFER` |
| Cleanup | `ZCL_TDP_JOB_CLEANUP` | `ZTDP_JC_CLEANUP` | `ZTDP_JT_CLEANUP` |
| Prüfung | `ZCL_TDP_JOB_CHECK` | `ZTDP_JC_CHECK` | `ZTDP_JT_CHECK` |

Jeder Job hat einen Parameter für die Konsistenzgruppen. Ohne Angabe laufen
alle aktiven Gruppen. Scheitert eine Gruppe, laufen die übrigen trotzdem, und
der Job endet mit Fehler. Gelbe und rote Ampeln sind kein Fehler des Prüfjobs;
sie stehen im Monitor. Eingeplant werden die Jobs in der App „Anwendungsjobs“.

### 10.2 Was Trigger nicht überleben oder nicht sehen

Trigger und Sequenz sind keine Dictionary-Objekte. Sie werden nicht
transportiert und können bei Tabellenkonvertierungen, Upgrades und
Systemkopien verloren gehen. Nicht erfasst werden außerdem:

- `TRUNCATE TABLE`
- Löschen und Neuanlegen der Tabelle, Konvertierungen mit Umkopieren
- Massenladen an der Anwendung vorbei

In allen Fällen ist eine Neuinitialisierung nötig. Die Trigger-Prüfung gehört
deshalb in die Nacharbeiten von Upgrade, Systemkopie und Mandantenkopie.

### 10.3 Strukturänderung der Quelltabelle

Ein neues Feld in der Quelltabelle stört Stufe 1 und 2 nicht. In Stufe 3 fehlt
es im Abbild, bis Feldliste, generierte Objekte und Trigger angepasst sind. Die
Prüfung „Feldliste passt zur Quelltabelle“ zeigt das an.

## 11. Grenzen und Risiken

| Thema | Beschreibung | Umgang |
|---|---|---|
| Trigger-Aufwand | Jede Schreiboperation wird teurer; addiert sich zu Triggern, die es auf der Tabelle schon gibt | Im POC messen; Statement-Trigger |
| Stufe 3 | Breite Inserts, bei Updates doppelt; zweite Kopie fachlicher Daten | Nur gezielt für einzelne Tabellen; Feldliste begrenzen |
| Speicher | Historie wächst mit Änderungsrate mal Haltefrist; DPT nähert sich bei nur wachsenden Tabellen der Größe der Schlüsselspalten | Haltefrist; Strategie je Tabelle |
| Tabellenebene | Keine Anwendungssemantik, keine Berechtigungen aus DCL | Berechtigung am Zugriff auf die Delta-View |
| Kompatibilitätsviews | In S/4HANA sind manche Tabellen nur noch Views (z. B. `MKPF`/`MSEG` auf `MATDOC`) | Nur echte Tabellen; Prüfung beim Speichern |
| Zwei Transportwege | Einstellungen und generierte Objekte müssen zusammenpassen | Prüfung „Trigger passt zu den Einstellungen“ |
| Supportlage | Trigger auf Standardtabellen sind kein unterstützter Erweiterungspunkt | Abschnitt 12.5 |
| Feldnamen | Der Generator nimmt nur Namen aus Buchstaben, Ziffern und Unterstrich; Felder aus Namensräumen (`/ABC/FELD`) gehen noch nicht | Erweiterung des Generators |
| Ohne DPT | Die Einstellung „DPT führen: nein“ für Stufe 2 und 3 lehnt der Generator noch ab | Erweiterung des Generators |
| Stufenwechsel | Wechselt eine Tabelle von Stufe 2 oder 3 zurück auf 1, bleiben Historie und View darauf als Objekte stehen | Von Hand löschen |
| Betrags- und Mengenfelder | Liegt der Währungsschlüssel oder die Einheit in einer anderen Tabelle oder ist nicht zum Übertragen markiert, fehlt das Feld in den Delta-Views; in Stufe 3 steht es trotzdem in Logtabelle und Historie | Generator meldet das Feld; Referenzfeld mit übertragen |
| Zähler in Stufe 3 | Das Laufprotokoll zählt eine Änderung einmal (über das After-Image); die Zahl der Logsätze ist um die Before-Images höher | Beim Lesen der Zähler beachten |
| Statement-Trigger | In Stufe 3 wären sie am nützlichsten, sind aber wie das Schlucken von Fehlern noch nicht umgesetzt | Erweiterung von `ZCL_TDP_DB` |
| Filter im Trigger | Archivierungsläufe und einzelne Mandanten lassen sich nicht ausfiltern; Löschungen durch Archivierung kommen als D im Delta an | Abnehmer berücksichtigt das; Erweiterung von `ZCL_TDP_DB` |

**Strategie je Tabelle:** Nicht jede Tabelle braucht einen Trigger. Hat eine
Tabelle ein verlässliches Zeitstempelfeld und wird nie gelöscht, kann das Delta
direkt darüber gebildet werden.

## 12. Rechtlicher Rahmen

Dieser Abschnitt ist eine technische Einordnung und keine Rechtsberatung. Vor
einem produktiven Einsatz ist er mit einem IT-Rechtler und dem Lizenzberater zu
prüfen. Maßgeblich ist immer der eigene Vertrag mit SAP.

### 12.1 SAP API Policy (v.4.2026a)

- Abschnitt 1.2 nimmt kundeneigene ABAP-Schnittstellen in On-Premise- und
  Private-Cloud-Systemen ausdrücklich von der Beschränkung auf veröffentlichte
  APIs aus.
- Abschnitt 2.2.2 untersagt systematische oder großvolumige Datenextraktion und
  -replikation außerhalb der von SAP vorgesehenen Wege.
- Abschnitt 3 untersagt, die Kontrollen über Eigenentwicklungen zu umgehen.
- Die FAQ (v1.3, unverbindlich) ergänzt, dass Eigenentwicklungen keinen Weg für
  Massenextraktion schaffen und keine als intern gekennzeichneten
  SAP-Schnittstellen aufrufen dürfen.

Einordnung: Trigger, DPT, Historie und Delta-Views sind Eigenentwicklung im
Kundennamensraum und rufen keine SAP-internen Schnittstellen auf. Kritisch ist
nicht der Mechanismus, sondern die Frage, wohin und in welcher Menge die Daten
das System verlassen.

Stufe 3 legt eine Kopie fachlicher Daten an und rückt damit näher an das, was
die Policy als Replikation anspricht, als Stufe 1 und 2.

Gegenüber dem Bundeskartellamt hat SAP erklärt, die Policy schränke bisher
zulässige Extraktionswege nicht ein, auch nicht für sehr große Datenmengen
(Fallbericht B7-1/25/15 vom 30.07.2026).

### 12.2 HANA-Runtime-Lizenz

Nach den SAP Software Use Rights (v7-2026, 19.15.2) müssen Datenstrukturen in
einer Runtime-Datenbank über die SAP-Anwendung angelegt werden.

Daraus folgt für die Umsetzung:

- Tabellen nur über das ABAP Dictionary.
- Trigger und Sequenz nur aus ABAP heraus.
- Kein Zugriff per SQL von außen. Gelesen wird ausschließlich über die
  ABAP-Schicht.

### 12.3 Nutzerlizenzen

Die Named-User-Ausnahme (Use Rights 2.2.1) deckt den Export über eine
vordefinierte, zeitgesteuerte Abfrage, sofern nichts zurückgeschrieben wird.
Das Verfahren bleibt deshalb strikt lesend.

### 12.4 Kundeneigener Code

- Alle Objekte liegen im Z-Namensraum des Kunden, nicht in einem
  Partnernamensraum.
- Die Objekte je Tabelle entstehen erst durch das Generieren im Kundensystem.
- Der Kunde übernimmt den Code, kann ihn ändern und verantwortet ihn selbst.
- Es gibt kein installierbares Add-on und kein Produkt eines Drittanbieters.

Offen ist, ob Code, den ein Kunde aus einer öffentlichen Vorlage übernimmt, im
Sinne der Policy als „custom-developed“ gilt. Dafür spricht, dass er im
Kundennamensraum liegt und vom Kunden verantwortet wird. Eine ausdrückliche
Aussage der SAP dazu ist nicht bekannt.

### 12.5 Betriebsmodell und Support

- **On-Premise:** technisch und vertraglich der unkomplizierteste Fall.
- **Private Cloud (RISE):** SAP betreibt die Datenbank. Eigene Trigger sind vor
  dem Einsatz schriftlich mit SAP zu klären.
- **Public Cloud:** nicht umsetzbar.

Bei Störungen auf einer Tabelle mit eigenem Trigger kann SAP verlangen, den
Trigger zu entfernen, bevor der Fall bearbeitet wird.

### 12.6 Urheberrecht

Das Prinzip ist frei, weil Ideen und Funktionsweisen nicht geschützt sind. Es
wird kein SAP-Code übernommen. Logtabellen und interne Funktionsbausteine der
SAP werden nicht verwendet. Die Patentlage ist nicht geprüft.

### 12.7 Datenschutz

- **Stufe 1 und 2** speichern nur Schlüssel. Schlüssel können personenbezogen
  sein (z. B. Personalnummern) und bleiben für gelöschte Sätze bis zum Cleanup
  stehen.
- **Stufe 3** speichert Feldwerte. Die Haltefrist der Historie ist damit auch
  eine Löschfrist, und die Feldliste bestimmt den Umfang.
- **Monitor und Laufprotokoll** enthalten keine Schlüssel und keine Feldwerte.

### 12.8 Veröffentlichung als öffentliches Repository

Eigenen Code zu veröffentlichen ist grundsätzlich zulässig. Zu beachten:

- **Kein SAP-Material:** kein SAP-Quelltext, keine kopierten Dokumentationen,
  keine SAP-Logos. „SAP“ nur beschreibend verwenden.
- **Eigene Verträge mit SAP:** Ein Partnervertrag oder die Lizenz des Systems,
  auf dem entwickelt wird, kann Pflichten enthalten, die über die eines Kunden
  hinausgehen. Das ist vor der Veröffentlichung zu prüfen.
- **Darstellung:** als Verfahren zur Änderungserkennung beschreiben, nicht als
  Umgehung von SAP-Vorgaben oder Ersatz für gesperrte Schnittstellen.
- **Haftung:** Open-Source-Lizenz mit Haftungsausschluss; deutlicher Hinweis,
  dass es sich um einen POC handelt und Trigger auf Produktivtabellen Buchungen
  blockieren können.
- **Verantwortung beim Anwender:** Wer den Code einsetzt, prüft seinen eigenen
  Vertrag. Das gehört ins README.

## 13. POC

### Umfang

- Eine Konsistenzgruppe mit zwei Tabellen (Kopf und Position), HANA.
- Reihenfolge: zuerst Stufe 1, dann 2, dann 3. Stufe 1 und 2 teilen sich fast
  alles; Stufe 3 ist der teure Teil.
- Generator für Logtabelle, DPT, Historie, Trigger, Delta-Views und
  Übertragungsklasse.
- Übertragungsjob, Cleanup-Job, Prüfjob.
- RAP-Einstellungen mit Gruppe, Tabelle und Feld sowie den Aktionen Generieren
  und Aktivieren.
- RAP-Monitor mit Tabellenstatus und Laufprotokoll.
- Kein Ausleitungsweg: Das Delta wird im System per Report gelesen.

### Zu beantwortende Fragen

1. Wie viel Zusatzlaufzeit erzeugt der Trigger je Stufe bei Einzel- und
   Massenoperationen, Zeilen- gegen Statement-Trigger?
2. Geht unter Last und mit langen parallelen Transaktionen keine Änderung
   verloren? Abgleich Delta gegen Vollvergleich.
3. Stimmt die Reihenfolge der Historie je Schlüssel unter Last?
4. Wie verhält sich der Trigger bei Strukturänderung der Quelltabelle,
   Transport und Tabellenkonvertierung?
5. Wie groß werden Log, DPT und Historie bei realistischen Mengen, und wie
   lange dauert der Cleanup?
6. Erkennt der Prüfjob einen entfernten Trigger, und läuft die
   Neuinitialisierung sauber durch?
7. Lassen sich die Aktionen aus RAP heraus sauber an den Hintergrundprozess
   übergeben?
8. Wie oft reicht der vorgeschlagene Namensstamm, und wie oft muss der
   Benutzer ihn eingeben?

### Abnahmekriterium

Nach einem Lasttest mit parallelen Änderungen, Löschungen, einem abgebrochenen
Joblauf und einem Cleanup-Lauf gilt:

- Ein per Stufe 1 fortgeschriebenes Ziel ist identisch mit der Quelltabelle.
- Das Nachspielen der Historie aus Stufe 3 ergibt denselben Stand.
- Der Monitor zeigt für jeden der provozierten Fehler die erwartete Ampel.

## 14. Offene Punkte

- **Abnehmerregistrierung:** optional vorgesehen (9.4); ob der Cleanup darauf
  Rücksicht nimmt oder die Haltefrist hart gilt, ist offen.
- **Benachrichtigung** bei roter Ampel: Weg und Empfänger.
- **Nur After-Image** als sparsamere Variante von Stufe 3.
- **Partitionierung der Historie** und Index auf `BATCH` in der DPT.
- **Batch-Nummern:** je Konsistenzgruppe oder systemweit.
- **Lange Schlüssel:** Tabellen mit sehr breitem Schlüssel verteuern Log, DPT
  und Historie.
- **Mindest-Release** für die RAP-Anwendungen.
- **Rechtliche Prüfung** der Abschnitte 12.4 und 12.8.

## 15. Quellen

- [SAP API Policy v.4.2026a](https://help.sap.com/doc/sap-api-policy/latest/en-US/API_Policy_latest.pdf)
- [SAP API Policy FAQ v1.3, Juni 2026](https://d.dam.sap.com/x/UL9AiqH/SAP_API_Policy_FAQ_v1.3_June.pdf?rc=19&inline=true)
- [SAP Software Use Rights v7-2026](https://assets.cdn.sap.com/agreements/product-use-and-support-terms/sur/sap-software-use-rights-english-v7-2026.pdf)
- [Bundeskartellamt, Fallbericht B7-1/25/15 vom 30.07.2026](https://www.bundeskartellamt.de/SharedDocs/Entscheidung/EN/Fallberichte/Missbrauchsaufsicht/2026/B7-1-25-15.pdf?__blob=publicationFile&v=6)
- [SAP HANA Cloud SQL-Referenz: CREATE TRIGGER](https://help.sap.com/docs/hana-cloud-database/sap-hana-cloud-sap-hana-database-sql-reference-guide/create-trigger-statement-data-definition)

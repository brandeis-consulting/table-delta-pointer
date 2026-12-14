# Table Delta Pointer – Handbuch für Nutzer des Deltas

Dieses Handbuch richtet sich an Entwickler, die das erfasste Delta lesen: etwa
für einen Ladeprozess, eine Schnittstelle oder einen Abgleich. Es beschreibt,
was Sie lesen können, wie Sie nichts verpassen und worauf Sie sich verlassen
dürfen.

Wie eine Tabelle angemeldet und betrieben wird, steht im
[Handbuch für Anwender](handbuch-anwender.md), die Hintergründe im
[Konzept](konzept.md).

Stand: 13.12.2026. Das Verfahren ist ein Proof of Concept.

## 1. Das Prinzip in einer Minute

- Zu jeder überwachten Tabelle gibt es eine oder zwei **Delta-Views**.
- Jede Änderung trägt eine **Batch-Nummer**. Sie wird vom Übertragungsjob
  vergeben, nicht vom Zeitpunkt der Änderung. Ein Batch ist entweder ganz
  sichtbar oder gar nicht.
- Sie merken sich, bis zu welchem Batch Sie gelesen haben, und lesen beim
  nächsten Mal alles danach.
- Vor jedem Lesen holen Sie sich das **Lesefenster** von der Klasse
  `ZCL_TDP_WINDOW`. Sie prüft, ob Ihr Stand noch lückenlos lesbar ist.

Das Lesen ist rein lesend. Sie schreiben nichts zurück und müssen sich
nirgends anmelden.

## 2. Was es zu lesen gibt

Die Namen leiten sich aus dem Namensstamm der Tabelle ab; er steht in den
Einstellungen, die fertigen Namen im Abschnitt „Generierte Objekte“ der
Anwendungen.

| View | Stufe | Inhalt |
|---|---|---|
| `ZTDP_D1_<Stamm>` | 1, 2, 3 | Stand: je geändertem Schlüssel ein Satz, mit den **aktuellen** Werten aus der Quelltabelle |
| `ZTDP_D2_<Stamm>` | 2 | Verlauf: je Änderung ein Satz, nur Schlüssel |
| `ZTDP_D2_<Stamm>` | 3 | Abbild: je Änderung ein oder zwei Sätze mit den Feldwerten **zum Zeitpunkt der Änderung** |

Beide Views haben die Parameter `p_from` und `p_to` und liefern alle Sätze mit
`p_from < Batch <= p_to`. Sie sind für die Verwendung in ABAP Cloud
freigegeben (Vertrag C1).

### Spalten

| Spalte | View | Bedeutung |
|---|---|---|
| Schlüsselfelder der Quelltabelle | beide | ohne Mandant; die Views zeigen nur den eigenen Mandanten |
| `tdp_batch` | beide | Batch der Änderung |
| `tdp_seq` | `D2` | laufende Nummer; zusammen mit dem Batch die Reihenfolge der Änderungen |
| `tdp_recordmode` | beide | Art der Änderung, siehe unten |
| `tdp_changed_at` | beide | Zeitpunkt der Änderung laut Trigger. Nur zur Information, nicht als Lesegrenze verwenden |
| Felder laut Feldliste | `D1`, `D2` in Stufe 3 | die Felder, die als „Übertragen“ markiert sind |

### Art der Änderung

| Wert | Bedeutung | Kommt vor in |
|---|---|---|
| N | Neu angelegt | allen Views |
| C | Geändert, ohne Werte von vorher | `D1`, `D2` in Stufe 2 |
| B | Before-Image: Werte vor der Änderung | `D2` in Stufe 3 |
| A | After-Image: Werte nach der Änderung | `D2` in Stufe 3 |
| D | Gelöscht; in Stufe 3 mit den letzten Werten | allen Views |

Ändert ein `UPDATE` den Schlüssel, erscheint das als D für den alten und N für
den neuen Schlüssel.

## 3. Erstmalig aufsetzen

Die Reihenfolge ist entscheidend, damit während des ersten Vollabzugs nichts
verloren geht:

1. Startstand holen und merken.
2. Quelltabelle vollständig lesen.
3. Von da an das Delta ab dem Startstand lesen.

```abap
" 1. Startstand: der Batch, bei dem die Tabelle aktiviert wurde
DATA(lv_stand) = NEW zcl_tdp_window( )->start_batch( 'ZTDP_DEMO_HDR' ).

" 2. Vollabzug
SELECT * FROM ztdp_demo_hdr INTO TABLE @DATA(lt_alles).

" 3. lv_stand zusammen mit den Daten festschreiben; danach Delta lesen (Abschnitt 4)
```

Eine Änderung, die während des Vollabzugs geschieht, erscheint im ersten
Delta noch einmal. Das ist gewollt; spielen Sie das Delta so ein, dass eine
Wiederholung nichts ändert (Abschnitt 6).

Neu aufsetzen müssen Sie auch, wenn die Tabelle neu aktiviert wurde. Die
Aktivierung leert alle Delta-Tabellen.

## 4. Stand lesen (Stufe 1)

Die View für den Stand beantwortet: Welche Sätze muss ich neu laden?

```abap
DATA(ls_fenster) = NEW zcl_tdp_window( )->for_state( iv_tabname = 'ZTDP_DEMO_HDR'
                                                    iv_from    = lv_stand ).

SELECT * FROM ztdp_d1_demo_hdr( p_from = @ls_fenster-batch_from,
                                p_to   = @ls_fenster-batch_to )
  INTO TABLE @DATA(lt_delta).

LOOP AT lt_delta INTO DATA(ls_delta).
  CASE ls_delta-tdp_recordmode.
    WHEN 'D'.
      " Schlüssel im Ziel löschen
    WHEN OTHERS.
      " N und C: Satz im Ziel anlegen oder überschreiben
  ENDCASE.
ENDLOOP.

" Neuen Stand zusammen mit den Daten festschreiben
lv_stand = ls_fenster-batch_to.
```

Eigenschaften:

- **Ein Satz je Schlüssel.** Ändert sich ein Satz zwischen zwei Lesevorgängen
  zehnmal, sehen Sie ihn einmal, mit dem letzten Stand.
- **Aktuelle Werte.** Die Felder kommen im Moment des Lesens aus der
  Quelltabelle, nicht vom Zeitpunkt der Änderung.
- **Mindestens einmal.** Ändert sich ein Satz während Sie lesen, wandert er in
  einen späteren Batch und kommt im nächsten Delta wieder. Es geht nichts
  verloren, ein Satz kann aber zweimal kommen.
- **N oder C** unterscheidet, ob der Schlüssel seit Ihrem Stand angelegt
  wurde. Behandeln Sie beide als „anlegen oder überschreiben“.
- **Archivierte Sätze** fehlen: Ein nicht gelöschter Schlüssel ohne Satz in
  der Quelltabelle wird nicht geliefert.
- **Archivierung löscht:** Der Trigger filtert Archivierungsläufe nicht aus.
  Archiviert jemand Sätze der Quelltabelle, kommen sie als D an, wie jede
  andere Löschung.

## 5. Verlauf und Abbild lesen (Stufe 2 und 3)

Die View auf die Historie beantwortet: Was ist in welcher Reihenfolge
passiert?

```abap
DATA(ls_fenster) = NEW zcl_tdp_window( )->for_history( iv_tabname = 'ZTDP_DEMO_HDR'
                                                      iv_from    = lv_stand ).

SELECT * FROM ztdp_d2_demo_hdr( p_from = @ls_fenster-batch_from,
                                p_to   = @ls_fenster-batch_to )
  ORDER BY tdp_batch, tdp_seq
  INTO TABLE @DATA(lt_verlauf).

LOOP AT lt_verlauf INTO DATA(ls_satz).
  CASE ls_satz-tdp_recordmode.
    WHEN 'N' OR 'A'.
      " Satz mit den Werten aus der Historie anlegen oder überschreiben
    WHEN 'D'.
      " Schlüssel löschen
    WHEN 'B'.
      " Werte vor der Änderung; etwa um Summen zurückzunehmen. Sonst überspringen.
  ENDCASE.
ENDLOOP.

lv_stand = ls_fenster-batch_to.
```

Eigenschaften:

- **Sortieren Sie nach `tdp_batch`, `tdp_seq`.** Nur so stimmt die
  Reihenfolge je Schlüssel.
- **Stabile Fenster.** Derselbe Batch-Bereich liefert immer dasselbe. Sie
  können paketweise lesen und einen abgebrochenen Lauf gefahrlos wiederholen.
- **Stufe 3: B vor A.** Eine Änderung erscheint als B mit den alten und direkt
  danach als A mit den neuen Werten.
- **Nur änderungsrelevante Felder lösen aus.** Ändert sich allein ein Feld,
  das übertragen wird, aber nicht als änderungsrelevant markiert ist, entsteht
  kein Satz.
- **Die Historie ist begrenzt.** Der Cleanup löscht sie nach der Haltefrist.

## 6. Die Regeln, die Sie einhalten müssen

1. **Immer über `ZCL_TDP_WINDOW` gehen.** Die Klasse lehnt einen Stand ab, der
   nicht mehr lückenlos lesbar ist. Wer die View ohne diese Prüfung liest,
   verpasst nach einem Cleanup stillschweigend Änderungen.
2. **Stand und Daten zusammen festschreiben.** Sonst lesen Sie nach einem
   Abbruch zu viel oder zu wenig.
3. **Wiederholung aushalten.** Spielen Sie N, C und A als „anlegen oder
   überschreiben“ ein und D als „löschen, falls vorhanden“.
4. **Den Batch als Lesegrenze verwenden, nie den Zeitstempel.** Eine lange
   Transaktion wird mit einem alten Zeitstempel sichtbar, nachdem neuere
   Änderungen schon gelesen sind.
5. **Tabellen einer Konsistenzgruppe mit demselben Fenster lesen**, wenn sie
   zusammenpassen müssen. Ein Batch enthält die Änderungen aller Tabellen der
   Gruppe aus demselben Übertragungslauf.

## 7. Wenn das Lesen abgelehnt wird

`ZCL_TDP_WINDOW` löst die Ausnahme `ZCX_TDP` aus. Die Nachricht nennt den
Grund:

| Nachricht | Bedeutung | Was Sie tun |
|---|---|---|
| 001 | Die Tabelle ist nicht eingestellt | Tabellennamen prüfen |
| 008 | Die Tabelle ist nicht aktiv oder hat eine Lücke | Warten, bis sie neu aktiviert ist; dann neu aufsetzen |
| 009 | Ihr Stand liegt außerhalb der Haltefrist der Historie | Ersatzweise über die View für den Stand lesen (Abschnitt 4) oder neu aufsetzen |
| 028 | Die Tabelle führt keine Historie (Stufe 1) | Die View für den Stand lesen |
| 029 | Ihr Stand liegt vor der Aktivierung der Tabelle | Neu aufsetzen (Abschnitt 3) |

Die View für den Stand ist die Rückfallebene: Wer aus der Haltefrist der
Historie gefallen ist, bekommt darüber das Nettodelta, ohne die ganze Tabelle
neu zu laden.

## 8. Worauf Sie sich verlassen können und worauf nicht

Sie können sich darauf verlassen:

- Jede Änderung, die bei aktivem Trigger festgeschrieben wurde, erscheint in
  einem Batch, auch wenn ihre Transaktion lange offen war.
- Ein Batch wird nie nachträglich ergänzt.
- Bricht ein Übertragungslauf ab, wird er vollständig zurückgerollt; der
  nächste Lauf holt alles nach.
- Die Views zeigen nur Sätze des eigenen Mandanten.

Nicht erfasst werden:

- Änderungen, während kein Trigger aktiv war. Die Tabelle steht dann auf
  „Lücke“ oder wurde neu aktiviert; beides bemerken Sie über das Lesefenster.
- Operationen der Datenbank, die keine Trigger auslösen, etwa das Leeren einer
  Tabelle.
- Felder, die nicht als „Übertragen“ markiert sind, und Felder mit großem
  Inhalt (Strings).

Zu beachten:

- **Verzögerung:** Sie sehen eine Änderung erst nach dem nächsten
  Übertragungslauf, also je nach Takt nach einigen Minuten.
- **Berechtigung:** Die Views lesen die Quelltabelle direkt und prüfen keine
  Anwendungsberechtigungen. Die Berechtigung gehört an den Zugriff auf die
  View.
- **Datenschutz:** In Stufe 3 enthält die Historie Feldwerte, auch von
  inzwischen gelöschten Sätzen, bis zum Cleanup.
- **Ausleitung:** Das Verfahren erkennt Änderungen. Wohin und in welcher Menge
  Daten das System verlassen, regelt Ihr Vertrag mit SAP; das prüft und
  verantwortet der Betreiber (Konzept, Abschnitt 12).

# Table Delta Pointer

Änderungserkennung auf Ebene von Datenbanktabellen in einem SAP-ABAP-System.
Je Tabelle ist eine von drei Ausbaustufen einstellbar:

1. **Stand:** Was muss ich neu laden? Ein Satz je geändertem Schlüssel.
2. **Verlauf:** Wann hat sich welcher Schlüssel geändert?
3. **Abbild:** Wie haben sich die Daten geändert? Before- und After-Image.

Einstellungen und Überwachung laufen über zwei RAP-Anwendungen.

**Status:** Proof of Concept. Alle drei Stufen, die Jobs, die Pflege und der
Monitor sind gebaut und an Demo-Tabellen gelaufen. Der ABAP-Code liegt unter
`src/` und wird mit abapGit gepflegt (Wurzelpaket `ZTDP_ALL`, Ordnerlogik
`FULL`).

## Ablauf

1. Ein Datenbank-Trigger auf der Quelltabelle schreibt je Änderung einen Satz
   in eine Logtabelle – in derselben Transaktion wie die Änderung.
2. Ein Übertragungsjob liest das Log einer Konsistenzgruppe, vergibt eine
   Batch-Nummer und schreibt in die Delta-Pointer-Tabelle, ab Stufe 2
   zusätzlich in die Historie.
3. Ein Abnehmer liest über freigegebene CDS-Views alles, was nach seinem
   letzten Batch kam, und merkt sich den neuen Stand selbst.

Tabellen, Trigger, Übertragungsklasse und Views je Quelltabelle entstehen durch
einen Generator aus den Einstellungen.

## Voraussetzungen

- SAP-ABAP-System auf SAP HANA, On-Premise oder Private Cloud. Entwickelt und
  gelaufen auf SAP_BASIS 816.
- Nicht für S/4HANA Public Cloud: Dort sind weder Trigger noch natives SQL
  möglich.
- ABAP Development Tools für Einrichtung und Demo-Läufe.

## Aufbau

Der Code folgt dem Tier-Modell (Konzept, Abschnitt 5.7): ABAP Cloud, wo es
geht; klassisches ABAP nur gekapselt in eigenen Paketen. Alle Pakete liegen in
der Softwarekomponente `HOME` unter dem Wurzelpaket `ZTDP_ALL`; die
Sprachversion trägt jedes Objekt selbst.

| Paket | Tier | Inhalt |
|---|---|---|
| `ZTDP_ALL` | – | Wurzelpaket des Repositorys |
| `ZTDP_T1_CORE` | 1 | Dictionary, Einstellungen lesen, Aktivierung, Übertragung, Cleanup, Prüfung, Jobs |
| `ZTDP_T1_CONFIG` | 1 | RAP-Anwendung für die Einstellungen |
| `ZTDP_T1_MONITOR` | 1 | RAP-Anwendung für den Monitor |
| `ZTDP_T1_DEMO` | 1 | Demo-Quelltabellen, Demo-Läufe, Abnahmeprogramm |
| `ZTDP_T2_API` | 2 | Trigger und Sequenz per ADBC, Generator, Feldlisten und Festwerte aus dem Dictionary, freigegebene Factory |

Das Zielpaket des Generators (im Entwicklungssystem `ZTDP_T2_GEN`) gehört nicht
dazu: Was dort entsteht, ist systemspezifisch. Wer installiert, legt es selbst
an und trägt es in den globalen Einstellungen ein.

Schnittstellen, die für ABAP Cloud nicht freigegeben sind, nutzt nur Tier 2 –
zum Generieren, zum Lesen des Dictionary und zum Anlegen und Prüfen von Trigger
und Sequenz. Die Erfassung im Trigger und die Übertragung kommen ohne sie aus.

## Demo

Die Klassen im Paket `ZTDP_T1_DEMO` werden in ADT mit F9 ausgeführt.

| Klasse | Zeigt |
|---|---|
| `ZCL_TDP_DEMO_GEN` | Generieren, Aktivieren und Übertragen für drei Demo-Tabellen |
| `ZCL_TDP_DEMO_IMAGE` | Stufe 3 am Auftragskopf: N, B, A und D mit Feldwerten |
| `ZCL_TDP_DEMO_CLEANUP` | Cleanup der Historie und Lesefenster danach |
| `ZCL_TDP_DEMO_CHECK` | Prüflauf, Verlust der Trigger, Neuinitialisierung |
| `ZCL_TDP_DEMO_ACCEPT` | Abnahme: Lasttest mit parallelen Schreibern, abgebrochener Lauf, Cleanup, Monitor |

Die Demo-Läufe schreiben ihre eigenen Einstellungen: die globalen Einstellungen
(Präfixe, Zielpaket des Generators, Intervalle) und die Gruppe `DEMO` mit den
Demo-Tabellen. Sie gehören deshalb in ein Entwicklungssystem ohne eigene
Einstellungen für den Table Delta Pointer.

`ZCL_TDP_TRANSLATE` trägt einmalig die englischen Texte der Festwerte ein.

## Dokumentation

- [Konzept](docs/konzept.md): Verfahren, Entwurfsentscheidungen, Grenzen, rechtlicher Rahmen
- [Handbuch für Anwender](docs/handbuch-anwender.md): Tabellen anmelden, betreiben, Monitor lesen, Störungen beheben
- [Handbuch für Nutzer des Deltas](docs/handbuch-nutzer.md): das Delta in eigenen Programmen lesen

Im Quelltext sind Klassen, Interfaces und Methoden mit ABAP Doc beschrieben.

## Grenzen

Die vollständige Liste steht im Konzept, Abschnitt 11. Die wichtigsten:

- Nur SAP HANA und nur echte transparente Tabellen.
- Jede Schreiboperation auf einer überwachten Tabelle wird durch den Trigger
  teurer; gemessen ist das noch nicht.
- Trigger auf Standardtabellen sind kein von SAP unterstützter
  Erweiterungspunkt.
- Die Anwendungen haben noch kein eigenes Berechtigungsobjekt.
- Oberflächentexte und Nachrichten sind deutsch; die Festwerte gibt es auch
  englisch.

## Lizenz und Verantwortung

Lizenz: [MIT](LICENSE). Der Code wird ohne Gewährleistung bereitgestellt.

Wer ihn einsetzt, prüft seinen eigenen Vertrag mit SAP und verantwortet den
Einsatz selbst (Konzept, Abschnitt 12). Das Vorhaben ist als **kundeneigener
Code** im Kundennamensraum gedacht, nicht als Produkt oder Add-on. Es steht in
keiner Verbindung zur SAP SE; „SAP“ wird nur beschreibend verwendet.

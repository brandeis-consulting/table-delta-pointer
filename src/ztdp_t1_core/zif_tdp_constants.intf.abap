"! Konstanten des Table Delta Pointer (Festwerte der Domänen)
INTERFACE zif_tdp_constants PUBLIC.

  CONSTANTS:
    "! Recordmode: Art eines Satzes in Logtabelle, Historie und Delta-Views
    BEGIN OF recordmode,
      "! N: Schlüssel neu angelegt
      created      TYPE ztdp_recordmode VALUE 'N',
      "! C: geändert, ohne Abbild (Stufe 1 und 2)
      changed      TYPE ztdp_recordmode VALUE 'C',
      "! B: Before-Image einer Änderung mit den Werten davor (Stufe 3)
      before_image TYPE ztdp_recordmode VALUE 'B',
      "! A: After-Image einer Änderung mit den Werten danach (Stufe 3)
      after_image  TYPE ztdp_recordmode VALUE 'A',
      "! D: gelöscht; in Stufe 3 mit den letzten Werten
      deleted      TYPE ztdp_recordmode VALUE 'D',
    END OF recordmode,

    "! Stufe: Ausbaustufe, je Quelltabelle eingestellt
    BEGIN OF tdp_level,
      "! Stufe 1 Stand: Delta-Pointer-Tabelle, ein Satz je geändertem Schlüssel
      state   TYPE ztdp_level VALUE '1',
      "! Stufe 2 Verlauf: zusätzlich Historie mit einem Satz je Änderung, nur Schlüssel
      history TYPE ztdp_level VALUE '2',
      "! Stufe 3 Abbild: Historie mit Feldwerten als Before- und After-Image
      image   TYPE ztdp_level VALUE '3',
    END OF tdp_level,

    "! Status einer überwachten Tabelle
    BEGIN OF status,
      "! Neu: eingestellt, Objekte noch nicht generiert
      new_entry TYPE ztdp_status VALUE 'N',
      "! Generiert: Objekte vorhanden, Trigger nicht aktiv
      generated TYPE ztdp_status VALUE 'G',
      "! Aktiv: Trigger aktiv, Übertragung läuft
      active    TYPE ztdp_status VALUE 'A',
      "! Lücke: Änderungen können fehlen; Lesen ist gesperrt, Neuinitialisierung nötig
      gap       TYPE ztdp_status VALUE 'L',
      "! Fehler: letzte Aktion oder letzter Lauf ist fehlgeschlagen
      error     TYPE ztdp_status VALUE 'E',
    END OF status,

    "! Triggerart
    BEGIN OF trigger_type,
      "! Zeilentrigger: läuft je geänderter Zeile
      row       TYPE ztdp_trigger_type VALUE 'R',
      "! Statement-Trigger: läuft je Anweisung; noch nicht unterstützt
      statement TYPE ztdp_trigger_type VALUE 'S',
    END OF trigger_type,

    "! Fehlerverhalten des Triggers
    BEGIN OF error_mode,
      "! Abbrechen: ein Fehler im Trigger bricht die ändernde Transaktion ab
      abort   TYPE ztdp_error_mode VALUE 'A',
      "! Schlucken: der Fehler wird abgefangen, Änderungen können fehlen; noch nicht unterstützt
      swallow TYPE ztdp_error_mode VALUE 'S',
    END OF error_mode,

    "! Laufart im Laufprotokoll
    BEGIN OF run_type,
      "! Übertragung aus der Logtabelle in Delta-Pointer-Tabelle und Historie
      transfer     TYPE ztdp_run_type VALUE 'T',
      "! Cleanup: Löschen nach Ablauf der Haltefristen
      cleanup      TYPE ztdp_run_type VALUE 'C',
      "! Prüfung der überwachten Tabellen
      check        TYPE ztdp_run_type VALUE 'P',
      "! Generieren der Objekte einer Tabelle
      generate     TYPE ztdp_run_type VALUE 'G',
      "! Aktivierung einer Tabelle
      activate     TYPE ztdp_run_type VALUE 'A',
      "! Deaktivierung einer Tabelle
      deactivate   TYPE ztdp_run_type VALUE 'D',
      "! Neuinitialisierung: erneute Aktivierung einer aktiven Tabelle oder nach einer Lücke
      reinitialize TYPE ztdp_run_type VALUE 'R',
    END OF run_type,

    "! Ergebnis eines Laufs im Laufprotokoll
    BEGIN OF run_result,
      "! Erfolgreich
      success TYPE ztdp_result VALUE 'S',
      "! Mit Warnung beendet
      warning TYPE ztdp_result VALUE 'W',
      "! Fehlgeschlagen
      error   TYPE ztdp_result VALUE 'E',
    END OF run_result,

    "! Ampel für Status und Prüfergebnisse
    BEGIN OF criticality,
      "! 0: ohne Bewertung
      neutral TYPE ztdp_criticality VALUE 0,
      "! 1: Rot
      red     TYPE ztdp_criticality VALUE 1,
      "! 2: Gelb
      yellow  TYPE ztdp_criticality VALUE 2,
      "! 3: Grün
      green   TYPE ztdp_criticality VALUE 3,
    END OF criticality.

  "! Schlüssel des einzigen Satzes in ZTDP_GLOBAL
  CONSTANTS settings_id TYPE c LENGTH 1 VALUE '1'.

ENDINTERFACE.

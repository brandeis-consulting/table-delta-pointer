"! Zähler der generierten Tabellen einer überwachten Tabelle, über alle Mandanten.
"! Wird von der generierten Klasse je Tabelle implementiert (Tier 2, AMDP).
"! Liefert nur Anzahlen, Batch-Nummern und Zeitpunkte, keine Schlüssel oder Feldwerte.
INTERFACE zif_tdp_statistics PUBLIC.

  TYPES:
    "! Zähler zu Logtabelle, Delta-Pointer-Tabelle und Historie einer Tabelle
    BEGIN OF ty_counters,
      "! Noch nicht übertragene Logsätze (Rückstand)
      log_rows      TYPE ztdp_row_count,
      "! Zeitstempel des ältesten Logsatzes; initial, wenn das Log leer ist
      log_oldest_at TYPE utclong,
      "! Schlüssel in der Delta-Pointer-Tabelle, einschließlich der gelöschten
      dpt_rows      TYPE ztdp_row_count,
      "! Schlüssel der Delta-Pointer-Tabelle mit Löschkennzeichen
      dpt_deleted   TYPE ztdp_row_count,
      "! Größter Batch in der Delta-Pointer-Tabelle; 0, wenn sie leer ist
      dpt_max_batch TYPE ztdp_batchno,
      "! Sätze in der Historie; 0, wenn die Tabelle keine Historie führt
      his_rows      TYPE ztdp_row_count,
      "! Kleinster Batch in der Historie; 0, wenn sie leer ist oder fehlt
      his_min_batch TYPE ztdp_batchno,
      "! Größter Batch in der Historie; 0, wenn sie leer ist oder fehlt
      his_max_batch TYPE ztdp_batchno,
    END OF ty_counters.

  "! Zählt Logtabelle, Delta-Pointer-Tabelle und Historie der Tabelle über alle Mandanten
  "! @parameter rs_counters | Anzahlen, Batch-Nummern und Zeitpunkt des ältesten Logsatzes
  "! @raising zcx_tdp | Die Datenbankprozedur der Tabelle ist fehlgeschlagen
  METHODS get_counters
    RETURNING
      VALUE(rs_counters) TYPE ty_counters
    RAISING
      zcx_tdp.

ENDINTERFACE.

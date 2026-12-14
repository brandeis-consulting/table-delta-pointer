"! Cleanup einer Tabelle: Historie und gelöschte Schlüssel der DPT.
"! Wird von der generierten Klasse je Tabelle implementiert (Tier 2, AMDP).
"! Die Methoden setzen keinen Commit.
INTERFACE zif_tdp_cleanup PUBLIC.

  TYPES:
    "! Zähler eines Cleanup-Laufs für eine Tabelle
    BEGIN OF ty_result,
      "! Gelöschte Sätze der Historie; 0, wenn die Tabelle keine Historie führt
      his_deleted TYPE ztdp_row_count,
      "! Aus der Delta-Pointer-Tabelle entfernte Schlüssel mit Löschkennzeichen
      dpt_deleted TYPE ztdp_row_count,
    END OF ty_result.

  "! Löscht die Historie vor dem ältesten noch lesbaren Batch und entfernt gelöschte Schlüssel
  "! aus der Delta-Pointer-Tabelle, deren Haltefrist abgelaufen ist
  "! @parameter iv_min_batch | Historie: Sätze mit kleinerem Batch werden gelöscht
  "! @parameter iv_del_batch | DPT: gelöschte Schlüssel mit kleinerem Batch werden entfernt
  "! @parameter rs_result    | Anzahl der gelöschten Sätze
  "! @raising zcx_tdp | Die Datenbankprozedur der Tabelle ist fehlgeschlagen
  METHODS cleanup
    IMPORTING
      iv_min_batch     TYPE ztdp_batchno
      iv_del_batch     TYPE ztdp_batchno
    RETURNING
      VALUE(rs_result) TYPE ty_result
    RAISING
      zcx_tdp.

  "! Leert Logtabelle, DPT und Historie in allen Mandanten. Gehört zur Initialisierung:
  "! Was vor der Aktivierung erfasst wurde, darf kein Abnehmer mehr lesen.
  "! @raising zcx_tdp | Die Datenbankprozedur der Tabelle ist fehlgeschlagen
  METHODS reset DEFAULT FAIL
    RAISING
      zcx_tdp.

ENDINTERFACE.

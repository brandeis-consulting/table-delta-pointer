"! Übertragung einer Tabelle: Log nach DPT und Historie.
"! Wird von der generierten Klasse je Tabelle implementiert (Tier 2, AMDP).
"! Die Methode setzt keinen Commit; das tut der Aufrufer nach der letzten Tabelle der Gruppe.
INTERFACE zif_tdp_transfer PUBLIC.

  TYPES:
    "! Zähler eines Übertragungslaufs für eine Tabelle
    BEGIN OF ty_result,
      "! Gelesene und gelöschte Logsätze
      log_rows TYPE ztdp_row_count,
      "! Geschriebene Sätze in der DPT
      dpt_rows TYPE ztdp_row_count,
      "! Geschriebene Sätze in der Historie
      his_rows TYPE ztdp_row_count,
      "! Logsätze mit Recordmode N (neu angelegt)
      cnt_n    TYPE ztdp_row_count,
      "! Änderungen: Logsätze mit Recordmode C, in Stufe 3 die After-Images (A)
      cnt_c    TYPE ztdp_row_count,
      "! Logsätze mit Recordmode B; die generierte Klasse füllt den Zähler bisher nicht
      cnt_b    TYPE ztdp_row_count,
      "! Logsätze mit Recordmode A; bisher nicht gefüllt, After-Images zählen in CNT_C
      cnt_a    TYPE ztdp_row_count,
      "! Logsätze mit Recordmode D (gelöscht)
      cnt_d    TYPE ztdp_row_count,
    END OF ty_result.

  "! Überträgt die sichtbaren Logsätze der Tabelle: schreibt ab Stufe 2 die Historie,
  "! schreibt die Delta-Pointer-Tabelle fort und löscht genau die übertragenen Logsätze
  "! @parameter iv_batch    | Batch-Nummer dieses Laufs
  "! @parameter iv_max_rows | Höchstzahl Logsätze je Lauf
  "! @parameter rs_result   | Zähler des Laufs
  "! @raising zcx_tdp | Die Datenbankprozedur der Tabelle ist fehlgeschlagen
  METHODS transfer
    IMPORTING
      iv_batch         TYPE ztdp_batchno
      iv_max_rows      TYPE ztdp_row_count
    RETURNING
      VALUE(rs_result) TYPE ty_result
    RAISING
      zcx_tdp.

ENDINTERFACE.

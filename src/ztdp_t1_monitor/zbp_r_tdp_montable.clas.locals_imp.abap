"! Tabellen, deren Prüflauf die Sicherungsphase an den Hintergrundprozess übergibt
CLASS lcl_buffer DEFINITION FINAL.
  PUBLIC SECTION.
    "! Liste von Quelltabellen
    TYPES ty_tabnames TYPE STANDARD TABLE OF ztdp_tabname WITH EMPTY KEY.

    "! Quelltabellen, für die in diesem Vorgang die Aktion Prüfen ausgelöst wurde
    CLASS-DATA gt_check TYPE ty_tabnames.
ENDCLASS.

CLASS lcl_buffer IMPLEMENTATION.
ENDCLASS.


"! Handler des Tabellenstatus im Monitor: Lesen des Status und die Aktion Prüfen
CLASS lhc_tablestatus DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    "! Globale Berechtigung: derzeit ohne eigenes Berechtigungsobjekt, die Aktion Prüfen ist erlaubt
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR TableStatus RESULT result.

    "! Gibt die Aktion Prüfen nur für Tabellen im Status Aktiv, Lücke oder Fehler frei
    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR TableStatus RESULT result.

    "! Liest den Tabellenstatus aus der View des Monitors; unbekannte Tabellen meldet es als nicht gefunden
    METHODS read FOR READ
      IMPORTING keys FOR READ TableStatus RESULT result.

    "! Setzt keine Sperre: Die Aktion ändert den Tabellenstatus nicht, den Prüflauf sichert die Sperre
    "! der Gruppe ab
    METHODS lock FOR LOCK
      IMPORTING keys FOR LOCK TableStatus.

    "! Aktion Prüfen: merkt den Prüflauf der Quelltabelle für die Sicherungsphase vor und liefert
    "! den aktuellen Tabellenstatus (Meldung 050)
    METHODS checknow FOR MODIFY
      IMPORTING keys FOR ACTION TableStatus~checkNow RESULT result.

ENDCLASS.


CLASS lhc_tablestatus IMPLEMENTATION.

  METHOD get_global_authorizations.
    " Noch kein eigenes Berechtigungsobjekt: Die Aktion ist erlaubt.
    " Der leere Rückgabewert bedeutet erlaubt.
    RETURN.
  ENDMETHOD.


  METHOD get_instance_features.
    IF keys IS INITIAL.
      RETURN.
    ENDIF.

    SELECT tabname, status FROM ztdp_stat
      FOR ALL ENTRIES IN @keys
      WHERE tabname = @keys-TableName
      INTO TABLE @DATA(lt_status).

    " Geprüft wird, was Trigger hat oder haben sollte, und was im Fehler steht
    LOOP AT keys INTO DATA(ls_key).
      DATA(lv_status) = VALUE #( lt_status[ tabname = ls_key-TableName ]-status OPTIONAL ).
      APPEND VALUE #(
        %tky             = ls_key-%tky
        %action-checkNow = COND #( WHEN lv_status = zif_tdp_constants=>status-active
                                     OR lv_status = zif_tdp_constants=>status-gap
                                     OR lv_status = zif_tdp_constants=>status-error
                                   THEN if_abap_behv=>fc-o-enabled
                                   ELSE if_abap_behv=>fc-o-disabled ) ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD read.
    IF keys IS INITIAL.
      RETURN.
    ENDIF.

    SELECT TableName, GroupId, TdpLevel, TdpLevelName, Status, StatusName, Criticality, StatusText,
           LastBatch, InitBatch, MinBatch, MinBatchAt,
           LastTransferAt, LastTransferMs, LastTransferResult, LastTransferResultName,
           LogRows, LogOldestAt, DptRows, DptDeleted, HistoryRows, CountedAt,
           LastCleanupAt, LastCleanupDeleted, LastTriggerCheckAt, LastTriggerCheckResult,
           LastTriggerCheckResultName, ActivatedAt, ActivatedBy, ChangesPerDay
      FROM zr_tdp_montable
      FOR ALL ENTRIES IN @keys
      WHERE TableName = @keys-TableName
      INTO TABLE @DATA(lt_rows).

    LOOP AT keys INTO DATA(ls_key).
      DATA(ls_row) = VALUE #( lt_rows[ TableName = ls_key-TableName ] OPTIONAL ).
      IF ls_row-TableName IS INITIAL.
        APPEND VALUE #( %tky        = ls_key-%tky
                        %fail-cause = if_abap_behv=>cause-not_found ) TO failed-tablestatus.
      ELSE.
        APPEND CORRESPONDING #( ls_row ) TO result.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD lock.
    " Die Aktion ändert den Tabellenstatus nicht; den Prüflauf sichert die Sperre der Gruppe ab
    RETURN.
  ENDMETHOD.


  METHOD checknow.
    " Der Lesezugriff des Objekts liefert den Stand für das Ergebnis der Aktion
    READ ENTITIES OF zr_tdp_montable IN LOCAL MODE
      ENTITY TableStatus
        ALL FIELDS
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_rows)
      FAILED DATA(ls_read_failed).
    APPEND LINES OF ls_read_failed-tablestatus TO failed-tablestatus.

    LOOP AT lt_rows INTO DATA(ls_row).
      " Die Aktion selbst prüft nichts; sie merkt die Tabelle für die Sicherungsphase vor
      IF NOT line_exists( lcl_buffer=>gt_check[ table_line = ls_row-TableName ] ).
        APPEND ls_row-TableName TO lcl_buffer=>gt_check.
      ENDIF.
      APPEND VALUE #( %tky = ls_row-%tky
                      %msg = new_message( id       = 'ZTDP'
                                          number   = '050'
                                          severity = if_abap_behv_message=>severity-success
                                          v1       = 'Prüfen'
                                          v2       = ls_row-TableName ) ) TO reported-tablestatus.
      APPEND VALUE #( %tky   = ls_row-%tky
                      %param = ls_row ) TO result.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


"! Übergibt die vorgemerkten Prüfläufe in der Sicherungsphase an den Hintergrundprozess
CLASS lsc_zr_tdp_montable DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save REDEFINITION.
    METHODS cleanup REDEFINITION.
    METHODS cleanup_finalize REDEFINITION.
ENDCLASS.


CLASS lsc_zr_tdp_montable IMPLEMENTATION.

  METHOD save.
    LOOP AT lcl_buffer=>gt_check INTO DATA(lv_tabname).
      TRY.
          zcl_tdp_bg_action=>enqueue( iv_action  = zcl_tdp_action=>c_action-check
                                      iv_tabname = lv_tabname ).
        CATCH zcx_tdp INTO DATA(lx_tdp).
          " In der Sicherungsphase gibt es kein Zurück mehr; der Benutzer erfährt es als Meldung
          APPEND VALUE #( TableName = lv_tabname
                          %msg      = new_message( id       = lx_tdp->if_t100_message~t100key-msgid
                                                   number   = lx_tdp->if_t100_message~t100key-msgno
                                                   severity = if_abap_behv_message=>severity-error
                                                   v1       = lx_tdp->if_t100_dyn_msg~msgv1
                                                   v2       = lx_tdp->if_t100_dyn_msg~msgv2
                                                   v3       = lx_tdp->if_t100_dyn_msg~msgv3
                                                   v4       = lx_tdp->if_t100_dyn_msg~msgv4 ) ) TO reported-tablestatus.
      ENDTRY.
    ENDLOOP.
    CLEAR lcl_buffer=>gt_check.
  ENDMETHOD.


  METHOD cleanup.
    CLEAR lcl_buffer=>gt_check.
  ENDMETHOD.


  METHOD cleanup_finalize.
    CLEAR lcl_buffer=>gt_check.
  ENDMETHOD.

ENDCLASS.

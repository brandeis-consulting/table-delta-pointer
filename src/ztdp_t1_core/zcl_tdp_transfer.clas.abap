"! Übertragungslauf: überträgt das Log aller aktiven Tabellen einer Konsistenzgruppe
"! in einer Datenbanktransaktion und vergibt dabei eine gemeinsame Batch-Nummer.
CLASS zcl_tdp_transfer DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES:
      "! Ergebnis eines Übertragungslaufs für eine Gruppe
      BEGIN OF ty_run,
        "! Kennung des Laufs im Laufprotokoll
        run_id       TYPE sysuuid_x16,
        "! Erfolg oder Fehler
        run_result   TYPE ztdp_result,
        "! Fehlertext; leer bei Erfolg
        message_text TYPE ztdp_message_text,
        "! Vergebene Batch-Nummer; 0, wenn es keine Logsätze gab
        batch_no     TYPE ztdp_batchno,
        "! Übertragene Logsätze, Summe über alle Tabellen der Gruppe
        log_rows     TYPE ztdp_row_count,
      END OF ty_run.

    "! Gilt, wenn in der Gruppe keine Höchstzahl eingestellt ist
    CONSTANTS c_default_max_rows TYPE ztdp_row_count VALUE 1000000.

    "! Legt die Quelle der Einstellungen fest
    "! @parameter io_config | Einstellungen; ohne Angabe die gespeicherten
    METHODS constructor
      IMPORTING
        io_config TYPE REF TO zcl_tdp_config OPTIONAL.

    "! Führt einen Lauf aus. Die Methode schließt die Transaktion selbst ab:
    "! COMMIT WORK bei Erfolg, ROLLBACK WORK bei einem Fehler.
    "! Protokolliert werden Läufe mit Logsätzen und fehlgeschlagene Läufe. Ein erfolgreicher Lauf ohne
    "! Logsätze hinterlässt bewusst keinen Protokollsatz; bei cx_uuid_error entfällt er ebenfalls.
    "! @parameter iv_group_id | Gruppe
    "! @parameter rs_run      | Ergebnis des Laufs; ein Fehler steht hier und löst keine Ausnahme aus
    METHODS run
      IMPORTING
        iv_group_id   TYPE ztdp_group
      RETURNING
        VALUE(rs_run) TYPE ty_run.

  PRIVATE SECTION.
    "! Zeilen des Laufprotokolls je Tabelle
    TYPES ty_run_tables TYPE STANDARD TABLE OF ztdp_run_t WITH EMPTY KEY.

    "! Einstellungen der Gruppen und Tabellen
    DATA mo_config TYPE REF TO zcl_tdp_config.

    "! Überträgt das Log aller Tabellen der Gruppe mit dem Status Aktiv unter der nächsten Batch-Nummer
    "! und schreibt Stand und Batch der Gruppe fort. Ohne Logsätze wird kein Batch vergeben.
    "! Die Methode schreibt nicht fest.
    "! @parameter iv_group_id   | Gruppe
    "! @parameter iv_run_id     | Kennung des Laufs für die Protokollzeilen
    "! @parameter ev_batch_no   | Vergebene Batch-Nummer; 0, wenn es keine Logsätze gab
    "! @parameter et_run_tables | Zähler je Tabelle für das Laufprotokoll
    "! @raising zcx_tdp | Gruppe nicht aktiv, Namensstamm unzulässig oder Fehler bei der Übertragung
    METHODS transfer_group
      IMPORTING
        iv_group_id   TYPE ztdp_group
        iv_run_id     TYPE sysuuid_x16
      EXPORTING
        ev_batch_no   TYPE ztdp_batchno
        et_run_tables TYPE ty_run_tables
      RAISING
        zcx_tdp.

    "! Sperrt die Gruppe gegen einen gleichzeitigen Übertragungs- oder Cleanup-Lauf
    "! @parameter iv_group_id | Gruppe
    "! @raising zcx_tdp | Die Gruppe ist durch einen anderen Lauf gesperrt
    METHODS lock_group
      IMPORTING
        iv_group_id TYPE ztdp_group
      RAISING
        zcx_tdp.

    "! Gibt die Sperre der Gruppe frei
    "! @parameter iv_group_id | Gruppe
    METHODS unlock_group
      IMPORTING
        iv_group_id TYPE ztdp_group.

    "! Schreibt den Lauf mit der Laufart Übertragung und seine Zeilen je Tabelle ins Laufprotokoll
    "! @parameter iv_group_id   | Gruppe
    "! @parameter iv_started_at | Beginn des Laufs; das Ende ist der Zeitpunkt des Aufrufs
    "! @parameter is_run        | Ergebnis des Laufs
    "! @parameter it_run_tables | Zähler je Tabelle; leer nach einem Fehler
    METHODS write_run_log
      IMPORTING
        iv_group_id   TYPE ztdp_group
        iv_started_at TYPE utclong
        is_run        TYPE ty_run
        it_run_tables TYPE ty_run_tables.

    "! Dauer seit einem Zeitpunkt bis jetzt
    "! @parameter iv_started_at | Beginn der Messung
    "! @parameter rv_millis     | Dauer in Millisekunden
    METHODS duration_ms
      IMPORTING
        iv_started_at  TYPE utclong
      RETURNING
        VALUE(rv_millis) TYPE ztdp_duration_ms.

ENDCLASS.


CLASS zcl_tdp_transfer IMPLEMENTATION.

  METHOD constructor.
    mo_config = COND #( WHEN io_config IS BOUND THEN io_config ELSE NEW zcl_tdp_config( ) ).
  ENDMETHOD.


  METHOD run.
    DATA lt_run_tables TYPE ty_run_tables.

    DATA(lv_started_at) = utclong_current( ).
    DATA(lv_locked) = abap_false.

    TRY.
        rs_run-run_id = cl_system_uuid=>create_uuid_x16_static( ).
        lock_group( iv_group_id ).
        lv_locked = abap_true.

        transfer_group( EXPORTING iv_group_id   = iv_group_id
                                  iv_run_id     = rs_run-run_id
                        IMPORTING ev_batch_no   = rs_run-batch_no
                                  et_run_tables = lt_run_tables ).
        rs_run-run_result = zif_tdp_constants=>run_result-success.

      CATCH zcx_tdp INTO DATA(lx_tdp).
        " Alles zurückrollen; das Protokoll entsteht danach getrennt
        ROLLBACK WORK.
        CLEAR: lt_run_tables, rs_run-batch_no.
        rs_run-run_result   = zif_tdp_constants=>run_result-error.
        rs_run-message_text = lx_tdp->get_text( ).

      CATCH cx_uuid_error INTO DATA(lx_uuid).
        rs_run-run_result   = zif_tdp_constants=>run_result-error.
        rs_run-message_text = lx_uuid->get_text( ).
        RETURN.
    ENDTRY.

    LOOP AT lt_run_tables INTO DATA(ls_run_table).
      rs_run-log_rows += ls_run_table-log_rows.
    ENDLOOP.

    " Ein erfolgreicher Lauf ohne Logsätze hinterlässt keinen Protokollsatz: Bei einem Job im
    " Minutentakt bestünde das Protokoll sonst fast nur aus Leerläufen. Dass der Job läuft,
    " zeigt der Zeitpunkt der letzten Übertragung in ZTDP_STAT.
    IF rs_run-run_result <> zif_tdp_constants=>run_result-success OR rs_run-log_rows > 0.
      write_run_log( iv_group_id   = iv_group_id
                     iv_started_at = lv_started_at
                     is_run        = rs_run
                     it_run_tables = lt_run_tables ).
    ENDIF.
    COMMIT WORK.

    IF lv_locked = abap_true.
      unlock_group( iv_group_id ).
    ENDIF.
  ENDMETHOD.


  METHOD transfer_group.
    CLEAR: ev_batch_no, et_run_tables.

    DATA(ls_group) = mo_config->get_group( iv_group_id ).
    IF ls_group-active = abap_false.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e015(ztdp) WITH iv_group_id.
    ENDIF.
    DATA(lv_max_rows) = COND #( WHEN ls_group-max_log_rows > 0
                                THEN ls_group-max_log_rows
                                ELSE c_default_max_rows ).
    DATA(lo_naming) = mo_config->get_naming( ).

    SELECT SINGLE last_batch FROM ztdp_ctl
      WHERE group_id = @iv_group_id
      INTO @DATA(lv_last_batch).
    DATA(lv_batch) = lv_last_batch + 1.

    SELECT t~tabname, t~name_stem
      FROM ztdp_tab AS t
      INNER JOIN ztdp_stat AS s ON s~tabname = t~tabname
      WHERE t~group_id = @iv_group_id
        AND s~status   = @zif_tdp_constants=>status-active
      ORDER BY t~tabname
      INTO TABLE @DATA(lt_tables).

    DATA lv_total_rows TYPE ztdp_row_count.
    LOOP AT lt_tables INTO DATA(ls_table).
      DATA(lv_table_started_at) = utclong_current( ).
      DATA(ls_names) = lo_naming->get_names( ls_table-name_stem ).

      DATA(ls_result) = zcl_tdp_db_factory=>get_transfer( ls_names-amdp_class )->transfer(
                          iv_batch    = lv_batch
                          iv_max_rows = lv_max_rows ).

      APPEND VALUE #( run_id   = iv_run_id
                      tabname  = ls_table-tabname
                      log_rows = ls_result-log_rows
                      dpt_rows = ls_result-dpt_rows
                      his_rows = ls_result-his_rows
                      cnt_n    = ls_result-cnt_n
                      cnt_c    = ls_result-cnt_c
                      cnt_b    = ls_result-cnt_b
                      cnt_a    = ls_result-cnt_a
                      cnt_d    = ls_result-cnt_d ) TO et_run_tables.
      lv_total_rows += ls_result-log_rows.

      DATA(lv_table_ended_at) = utclong_current( ).
      DATA(lv_table_millis) = duration_ms( lv_table_started_at ).
      UPDATE ztdp_stat SET last_transfer_at = @lv_table_ended_at,
                           last_transfer_ms = @lv_table_millis,
                           last_transf_res  = @zif_tdp_constants=>run_result-success
        WHERE tabname = @ls_table-tabname.
    ENDLOOP.

    " Ohne Logsätze wird kein Batch vergeben
    IF lv_total_rows = 0.
      RETURN.
    ENDIF.

    DATA(lv_committed_at) = utclong_current( ).
    DATA(ls_ctl) = VALUE ztdp_ctl( group_id    = iv_group_id
                                   last_batch  = lv_batch
                                   last_run_at = lv_committed_at ).
    MODIFY ztdp_ctl FROM @ls_ctl.
    DATA(ls_batch) = VALUE ztdp_batch( group_id     = iv_group_id
                                       batch_no     = lv_batch
                                       committed_at = lv_committed_at
                                       log_rows     = lv_total_rows ).
    INSERT ztdp_batch FROM @ls_batch.
    ev_batch_no = lv_batch.
  ENDMETHOD.


  METHOD lock_group.
    zcl_tdp_group_lock=>lock( iv_group_id ).
  ENDMETHOD.


  METHOD unlock_group.
    zcl_tdp_group_lock=>unlock( iv_group_id ).
  ENDMETHOD.


  METHOD write_run_log.
    DATA(ls_run) = VALUE ztdp_run( run_id       = is_run-run_id
                                   run_type     = zif_tdp_constants=>run_type-transfer
                                   group_id     = iv_group_id
                                   started_at   = iv_started_at
                                   ended_at     = utclong_current( )
                                   duration_ms  = duration_ms( iv_started_at )
                                   run_result   = is_run-run_result
                                   message_text = is_run-message_text
                                   batch_no     = is_run-batch_no
                                   started_by   = cl_abap_context_info=>get_user_technical_name( ) ).
    INSERT ztdp_run FROM @ls_run.
    IF it_run_tables IS NOT INITIAL.
      INSERT ztdp_run_t FROM TABLE @it_run_tables.
    ENDIF.
  ENDMETHOD.


  METHOD duration_ms.
    rv_millis = utclong_diff( high = utclong_current( )
                              low  = iv_started_at ) * 1000.
  ENDMETHOD.

ENDCLASS.

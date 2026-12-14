"! Cleanup-Lauf einer Konsistenzgruppe: bereinigt je aktiver Tabelle die Historie und die
"! gelöschten Schlüssel der Delta-Pointer-Tabelle nach ihren Haltefristen, danach das
"! Laufprotokoll und das Batch-Verzeichnis der Gruppe.
"! Eine Haltefrist in Tagen wird über das Batch-Verzeichnis in eine Batch-Grenze übersetzt.
"! Eine Haltefrist von 0 Tagen bedeutet: nichts löschen.
CLASS zcl_tdp_cleanup DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES:
      "! Ergebnis eines Cleanup-Laufs
      BEGIN OF ty_run,
        "! Schlüssel des Laufs im Laufprotokoll
        run_id        TYPE sysuuid_x16,
        "! Erfolg oder Fehler
        run_result    TYPE ztdp_result,
        "! Fehlertext, wenn der Lauf gescheitert ist
        message_text  TYPE ztdp_message_text,
        "! Gelöschte Sätze der Historien
        his_deleted   TYPE ztdp_row_count,
        "! Entfernte gelöschte Schlüssel der Delta-Pointer-Tabellen
        dpt_deleted   TYPE ztdp_row_count,
        "! Gelöschte Sätze aus Laufprotokoll und Batch-Verzeichnis
        admin_deleted TYPE ztdp_row_count,
      END OF ty_run.

    "! Übernimmt die Einstellungen; sie lassen sich für Tests ersetzen
    "! @parameter io_config | Einstellungen; ohne Angabe die gespeicherten
    METHODS constructor
      IMPORTING
        io_config TYPE REF TO zcl_tdp_config OPTIONAL.

    "! Führt einen Lauf aus. Die Methode schließt die Transaktion selbst ab:
    "! COMMIT WORK bei Erfolg, ROLLBACK WORK bei einem Fehler. Der Lauf wird in beiden Fällen
    "! protokolliert und das Protokoll festgeschrieben. Nur wenn sich keine Laufkennung erzeugen
    "! lässt (cx_uuid_error), endet der Lauf als Fehler ohne Protokollsatz, bevor etwas bereinigt ist.
    "! @parameter iv_group_id | Gruppe, deren aktive Tabellen bereinigt werden
    "! @parameter iv_now | Stichzeitpunkt für die Haltefristen; ohne Angabe der aktuelle Zeitpunkt
    "! @parameter rs_run | Ergebnis und Zahl der gelöschten Sätze; bei einem Fehler mit Text
    METHODS run
      IMPORTING
        iv_group_id   TYPE ztdp_group
        iv_now        TYPE utclong OPTIONAL
      RETURNING
        VALUE(rs_run) TYPE ty_run.

    "! Letzter Batch der Gruppe, dessen Haltefrist zum Stichzeitpunkt abgelaufen ist.
    "! @parameter iv_group_id | Gruppe, in deren Batch-Verzeichnis gesucht wird
    "! @parameter iv_days | Haltefrist in Tagen
    "! @parameter iv_now | Stichzeitpunkt, von dem die Haltefrist zurückgerechnet wird
    "! @parameter rv_batch | 0, wenn kein Batch abgelaufen ist oder die Frist 0 Tage beträgt
    METHODS expired_batch
      IMPORTING
        iv_group_id     TYPE ztdp_group
        iv_days         TYPE ztdp_retention_days
        iv_now          TYPE utclong
      RETURNING
        VALUE(rv_batch) TYPE ztdp_batchno.

  PRIVATE SECTION.
    "! Zeilen des Laufprotokolls je Tabelle
    TYPES ty_run_tables TYPE STANDARD TABLE OF ztdp_run_t WITH EMPTY KEY.

    "! Lesender Zugriff auf die Einstellungen
    DATA mo_config TYPE REF TO zcl_tdp_config.

    "! Bereinigt Historie und gelöschte Schlüssel der Delta-Pointer-Tabelle aller aktiven Tabellen
    "! der Gruppe und schreibt je Tabelle den ältesten lesbaren Batch in ZTDP_STAT fort
    "! @parameter iv_group_id   | Gruppe
    "! @parameter iv_run_id     | Schlüssel des Laufs für die Protokollzeilen
    "! @parameter iv_now        | Stichzeitpunkt für die Haltefristen
    "! @parameter et_run_tables | Je Tabelle die Zahl der gelöschten Sätze
    "! @raising zcx_tdp | Namensstamm ungültig oder generierte Klasse einer Tabelle fehlt oder ist veraltet
    METHODS cleanup_tables
      IMPORTING
        iv_group_id   TYPE ztdp_group
        iv_run_id     TYPE sysuuid_x16
        iv_now        TYPE utclong
      EXPORTING
        et_run_tables TYPE ty_run_tables
      RAISING
        zcx_tdp.

    "! Laufprotokoll und Batch-Verzeichnis der Gruppe
    "! Das Batch-Verzeichnis bleibt so weit erhalten, wie die längste Haltefrist der Gruppe reicht.
    "! @parameter iv_group_id | Gruppe
    "! @parameter iv_now      | Stichzeitpunkt für die Haltefristen
    "! @parameter rv_deleted  | Zahl der gelöschten Sätze
    METHODS cleanup_admin_data
      IMPORTING
        iv_group_id       TYPE ztdp_group
        iv_now            TYPE utclong
      RETURNING
        VALUE(rv_deleted) TYPE ztdp_row_count.

    "! Rechnet eine Haltefrist in den Zeitpunkt um, vor dem gelöscht werden darf
    "! @parameter iv_days  | Haltefrist in Tagen
    "! @parameter iv_now   | Stichzeitpunkt
    "! @parameter rv_limit | Stichzeitpunkt abzüglich der Haltefrist
    METHODS limit_for
      IMPORTING
        iv_days         TYPE ztdp_retention_days
        iv_now          TYPE utclong
      RETURNING
        VALUE(rv_limit) TYPE utclong.

    "! Schreibt Kopf und Tabellenzeilen des Laufs ins Laufprotokoll
    "! @parameter iv_group_id   | Gruppe
    "! @parameter iv_started_at | Beginn des Laufs; daraus ergibt sich die Dauer
    "! @parameter is_run        | Ergebnis des Laufs
    "! @parameter it_run_tables | Protokollzeilen je Tabelle; leer nach einem Fehler
    METHODS write_run_log
      IMPORTING
        iv_group_id   TYPE ztdp_group
        iv_started_at TYPE utclong
        is_run        TYPE ty_run
        it_run_tables TYPE ty_run_tables.

ENDCLASS.


CLASS zcl_tdp_cleanup IMPLEMENTATION.

  METHOD constructor.
    mo_config = COND #( WHEN io_config IS BOUND THEN io_config ELSE NEW zcl_tdp_config( ) ).
  ENDMETHOD.


  METHOD run.
    DATA lt_run_tables TYPE ty_run_tables.

    DATA(lv_started_at) = utclong_current( ).
    DATA(lv_now) = COND utclong( WHEN iv_now IS INITIAL THEN lv_started_at ELSE iv_now ).
    DATA(lv_locked) = abap_false.

    TRY.
        rs_run-run_id = cl_system_uuid=>create_uuid_x16_static( ).
        zcl_tdp_group_lock=>lock( iv_group_id ).
        lv_locked = abap_true.

        " Die Gruppe muss es geben
        mo_config->get_group( iv_group_id ).

        cleanup_tables( EXPORTING iv_group_id   = iv_group_id
                                  iv_run_id     = rs_run-run_id
                                  iv_now        = lv_now
                        IMPORTING et_run_tables = lt_run_tables ).
        rs_run-admin_deleted = cleanup_admin_data( iv_group_id = iv_group_id
                                                   iv_now      = lv_now ).
        rs_run-run_result = zif_tdp_constants=>run_result-success.

      CATCH zcx_tdp INTO DATA(lx_tdp).
        " Alles zurückrollen; das Protokoll entsteht danach getrennt
        ROLLBACK WORK.
        CLEAR: lt_run_tables, rs_run-admin_deleted.
        rs_run-run_result   = zif_tdp_constants=>run_result-error.
        rs_run-message_text = lx_tdp->get_text( ).

      CATCH cx_uuid_error INTO DATA(lx_uuid).
        rs_run-run_result   = zif_tdp_constants=>run_result-error.
        rs_run-message_text = lx_uuid->get_text( ).
        RETURN.
    ENDTRY.

    LOOP AT lt_run_tables INTO DATA(ls_run_table).
      rs_run-his_deleted += ls_run_table-his_rows.
      rs_run-dpt_deleted += ls_run_table-dpt_rows.
    ENDLOOP.

    write_run_log( iv_group_id   = iv_group_id
                   iv_started_at = lv_started_at
                   is_run        = rs_run
                   it_run_tables = lt_run_tables ).
    COMMIT WORK.

    IF lv_locked = abap_true.
      zcl_tdp_group_lock=>unlock( iv_group_id ).
    ENDIF.
  ENDMETHOD.


  METHOD expired_batch.
    IF iv_days <= 0.
      RETURN.
    ENDIF.

    DATA(lv_limit) = limit_for( iv_days = iv_days
                                iv_now  = iv_now ).
    SELECT MAX( batch_no ) FROM ztdp_batch
      WHERE group_id     = @iv_group_id
        AND committed_at < @lv_limit
      INTO @rv_batch.
  ENDMETHOD.


  METHOD cleanup_tables.
    CLEAR et_run_tables.

    DATA(lo_naming) = mo_config->get_naming( ).

    SELECT t~tabname, t~name_stem, t~tdp_level, t~retention_his, t~retention_del, s~min_batch
      FROM ztdp_tab AS t
      INNER JOIN ztdp_stat AS s ON s~tabname = t~tabname
      WHERE t~group_id = @iv_group_id
        AND s~status   = @zif_tdp_constants=>status-active
      ORDER BY t~tabname
      INTO TABLE @DATA(lt_tables).

    LOOP AT lt_tables INTO DATA(ls_table).
      " Historie: Der älteste lesbare Batch rückt nur vor, nie zurück
      DATA(lv_min_batch) = ls_table-min_batch.
      IF ls_table-tdp_level >= zif_tdp_constants=>tdp_level-history.
        DATA(lv_first_kept) = expired_batch( iv_group_id = iv_group_id
                                             iv_days     = ls_table-retention_his
                                             iv_now      = iv_now ) + 1.
        IF lv_first_kept > lv_min_batch.
          lv_min_batch = lv_first_kept.
        ENDIF.
      ENDIF.

      " Delta-Pointer-Tabelle: gelöschte Schlüssel aus abgelaufenen Batches
      DATA(lv_del_batch) = CONV ztdp_batchno( 0 ).
      IF ls_table-retention_del > 0.
        lv_del_batch = expired_batch( iv_group_id = iv_group_id
                                      iv_days     = ls_table-retention_del
                                      iv_now      = iv_now ) + 1.
      ENDIF.

      DATA(ls_names) = lo_naming->get_names( ls_table-name_stem ).
      DATA(ls_result) = zcl_tdp_db_factory=>get_cleanup( ls_names-amdp_class )->cleanup(
                          iv_min_batch = lv_min_batch
                          iv_del_batch = lv_del_batch ).

      " Grenze und Löschung gehören in dieselbe Transaktion
      DATA(lv_cleaned_at) = utclong_current( ).
      DATA(lv_deleted) = ls_result-his_deleted + ls_result-dpt_deleted.
      IF lv_min_batch > ls_table-min_batch.
        UPDATE ztdp_stat SET min_batch        = @lv_min_batch,
                             min_batch_at     = @lv_cleaned_at,
                             last_cleanup_at  = @lv_cleaned_at,
                             last_cleanup_del = @lv_deleted
          WHERE tabname = @ls_table-tabname.
      ELSE.
        UPDATE ztdp_stat SET last_cleanup_at  = @lv_cleaned_at,
                             last_cleanup_del = @lv_deleted
          WHERE tabname = @ls_table-tabname.
      ENDIF.

      APPEND VALUE #( run_id       = iv_run_id
                      tabname      = ls_table-tabname
                      his_rows     = ls_result-his_deleted
                      dpt_rows     = ls_result-dpt_deleted
                      deleted_rows = lv_deleted ) TO et_run_tables.
    ENDLOOP.
  ENDMETHOD.


  METHOD cleanup_admin_data.
    " Laufprotokoll
    DATA(lv_retention_run) = mo_config->get_global( )-retention_run.
    IF lv_retention_run > 0.
      DATA(lv_run_limit) = limit_for( iv_days = lv_retention_run
                                      iv_now  = iv_now ).
      DELETE FROM ztdp_run_t
        WHERE run_id IN ( SELECT run_id FROM ztdp_run
                            WHERE group_id   = @iv_group_id
                              AND started_at < @lv_run_limit ).
      rv_deleted += sy-dbcnt.
      DELETE FROM ztdp_run
        WHERE group_id   = @iv_group_id
          AND started_at < @lv_run_limit.
      rv_deleted += sy-dbcnt.
    ENDIF.

    " Batch-Verzeichnis: Es muss so weit zurückreichen wie die längste Haltefrist der Gruppe.
    " Ohne jede Haltefrist wird es nicht gebraucht und bleibt stehen.
    SELECT MAX( retention_his ) AS his, MAX( retention_del ) AS del
      FROM ztdp_tab
      WHERE group_id = @iv_group_id
      INTO @DATA(ls_longest).
    DATA(lv_longest) = nmax( val1 = ls_longest-his
                             val2 = ls_longest-del ).
    IF lv_longest > 0.
      DATA(lv_batch_limit) = limit_for( iv_days = lv_longest
                                        iv_now  = iv_now ).
      DELETE FROM ztdp_batch
        WHERE group_id     = @iv_group_id
          AND committed_at < @lv_batch_limit.
      rv_deleted += sy-dbcnt.
    ENDIF.
  ENDMETHOD.


  METHOD limit_for.
    rv_limit = utclong_add( val  = iv_now
                            days = 0 - iv_days ).
  ENDMETHOD.


  METHOD write_run_log.
    DATA(lv_ended_at) = utclong_current( ).
    DATA(ls_run) = VALUE ztdp_run( run_id       = is_run-run_id
                                   run_type     = zif_tdp_constants=>run_type-cleanup
                                   group_id     = iv_group_id
                                   started_at   = iv_started_at
                                   ended_at     = lv_ended_at
                                   duration_ms  = utclong_diff( high = lv_ended_at
                                                                low  = iv_started_at ) * 1000
                                   run_result   = is_run-run_result
                                   message_text = is_run-message_text
                                   started_by   = cl_abap_context_info=>get_user_technical_name( ) ).
    INSERT ztdp_run FROM @ls_run.
    IF it_run_tables IS NOT INITIAL.
      INSERT ztdp_run_t FROM TABLE @it_run_tables.
    ENDIF.
  ENDMETHOD.

ENDCLASS.

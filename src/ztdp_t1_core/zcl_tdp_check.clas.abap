"! Prüflauf einer Konsistenzgruppe: sammelt je Tabelle die Fakten (Trigger, Sequenz, generierte
"! Objekte, Zähler, Laufzeiten), bewertet sie und schreibt das Ergebnis je Prüfung nach ZTDP_CHK
"! sowie Ampel, Status und Zähler nach ZTDP_STAT. Die schlechteste Prüfung bestimmt die Ampel.
"! Fehlt ein Trigger oder ist er ungültig, wird eine Tabelle im Status Aktiv auf den Status Lücke
"! gesetzt; Tabellen im Status Lücke oder Fehler behalten ihren Status.
"! Geprüft werden Tabellen mit dem Status Aktiv, Lücke oder Fehler.
CLASS zcl_tdp_check DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES:
      "! Alles, was die Bewertung einer Tabelle braucht
      BEGIN OF ty_facts,
        "! Zeitpunkt des Prüflaufs; Bezug für alle Altersangaben
        now               TYPE utclong,
        "! Einstellungen der Tabelle (Stufe, Haltefristen, Schwellwerte)
        settings          TYPE ztdp_tab,
        "! Takt des Übertragungsjobs der Gruppe in Minuten
        interval_min      TYPE ztdp_grp-interval_min,
        "! Takt des Cleanup-Jobs in Minuten
        cleanup_int_min   TYPE ztdp_global-cleanup_int_min,
        "! Stand der Tabelle aus ZTDP_STAT (Status, Aktivierung, letzte Übertragung, letzter Cleanup)
        stat              TYPE ztdp_stat,
        "! Letzter abgeschlossener Batch der Gruppe
        last_batch        TYPE ztdp_batchno,
        "! Anzahl der drei erwarteten Trigger, die vorhanden und gültig sind
        triggers_valid    TYPE i,
        "! Die Sequenz für die Logtabellen ist vorhanden
        sequence_exists   TYPE abap_boolean,
        "! Erstes generiertes Objekt, das fehlt: eine generierte Tabelle, die nicht im Dictionary
        "! steht, sonst die Übertragungsklasse, wenn sie keine Zähler liefert.
        "! Die Delta-Views werden nicht geprüft.
        missing_object    TYPE ztdp_object_name,
        "! Die Zähler konnten gelesen werden
        has_counters      TYPE abap_boolean,
        "! Zähler aus Logtabelle, Delta-Pointer-Tabelle und Historie
        counters          TYPE zif_tdp_statistics=>ty_counters,
        "! Felder der Quelltabelle ohne Feldeinstellung
        new_fields        TYPE i,
        "! Übertragene Felder laut Einstellung, die es in der Quelltabelle nicht mehr gibt
        missing_fields    TYPE i,
        "! Commit-Zeitpunkt des ältesten Batches in der Historie
        oldest_history_at TYPE utclong,
        "! Fehlgeschlagene Übertragungsläufe der Gruppe seit der letzten erfolgreichen Übertragung
        failed_runs       TYPE i,
      END OF ty_facts,
      "! Ergebnisse der Prüfungen einer Tabelle, ein Satz je Prüfung
      ty_results TYPE STANDARD TABLE OF ztdp_chk WITH EMPTY KEY.

    TYPES:
      "! Ergebnis eines Prüflaufs
      BEGIN OF ty_run,
        "! Schlüssel des Laufs im Laufprotokoll
        run_id         TYPE sysuuid_x16,
        "! Erfolg, Warnung (mindestens eine Tabelle nicht grün) oder Fehler (Lauf abgebrochen)
        run_result     TYPE ztdp_result,
        "! Fehlertext, wenn der Lauf abgebrochen ist
        message_text   TYPE ztdp_message_text,
        "! Anzahl der geprüften Tabellen
        tables_checked TYPE i,
        "! Davon mit gelber Ampel
        tables_yellow  TYPE i,
        "! Davon mit roter Ampel
        tables_red     TYPE i,
      END OF ty_run.

    CONSTANTS:
      "! Kennungen der Prüfungen; mit der Tabelle zusammen der Schlüssel in ZTDP_CHK
      BEGIN OF c_check,
        "! Die drei Trigger der Quelltabelle sind vorhanden und gültig
        trigger       TYPE ztdp_check_id VALUE 'TRIGGER',
        "! Die Sequenz für die Logtabellen ist vorhanden
        sequence      TYPE ztdp_check_id VALUE 'SEQUENCE',
        "! Generierte Tabellen und Übertragungsklasse sind vorhanden
        objects       TYPE ztdp_check_id VALUE 'OBJECTS',
        "! Feldeinstellungen passen zu den Feldern der Quelltabelle
        fields        TYPE ztdp_check_id VALUE 'FIELDS',
        "! Zeit seit der letzten erfolgreichen Übertragung gegen den Takt des Übertragungsjobs
        last_transfer TYPE ztdp_check_id VALUE 'LAST_TRANSFER',
        "! Anzahl der Sätze in der Logtabelle gegen den Schwellwert der Tabelle
        backlog       TYPE ztdp_check_id VALUE 'BACKLOG',
        "! Alter des ältesten Satzes der Logtabelle gegen den Schwellwert der Tabelle
        log_age       TYPE ztdp_check_id VALUE 'LOG_AGE',
        "! Zeit seit dem letzten Cleanup-Lauf gegen den Takt des Cleanup-Jobs
        last_cleanup  TYPE ztdp_check_id VALUE 'LAST_CLEANUP',
        "! Alter der ältesten Historie gegen die Haltefrist
        history_age   TYPE ztdp_check_id VALUE 'HISTORY_AGE',
        "! Delta-Pointer-Tabelle und Historie sind nicht weiter als der letzte Batch der Gruppe
        batch         TYPE ztdp_check_id VALUE 'BATCH',
        "! Fehlgeschlagene Übertragungsläufe seit der letzten erfolgreichen Übertragung
        run_errors    TYPE ztdp_check_id VALUE 'RUN_ERRORS',
        "! Status der Tabelle ist weder Lücke noch Fehler
        status        TYPE ztdp_check_id VALUE 'STATUS',
      END OF c_check.

    "! Übernimmt Einstellungen, Datenbankschicht und Feldlisten; alle lassen sich für Tests ersetzen
    "! @parameter io_config     | Einstellungen; ohne Angabe die gespeicherten
    "! @parameter io_db         | Datenbankschicht; ohne Angabe die echte aus Tier 2
    "! @parameter io_dictionary | Feldlisten; ohne Angabe die echten aus Tier 2
    METHODS constructor
      IMPORTING
        io_config     TYPE REF TO zcl_tdp_config OPTIONAL
        io_db         TYPE REF TO zif_tdp_db OPTIONAL
        io_dictionary TYPE REF TO zif_tdp_dictionary OPTIONAL.

    "! Bewertet eine Tabelle. Rein rechnerisch, ohne Datenbankzugriff.
    "! Prüfungen, deren Grundlage fehlt (kein Schwellwert, keine Zähler), liefern keinen Satz.
    "! @parameter is_facts   | Fakten zur Tabelle
    "! @parameter rt_results | Ein Satz je Prüfung mit Ampel, Messwert, Schwellwert und Text
    METHODS evaluate
      IMPORTING
        is_facts          TYPE ty_facts
      RETURNING
        VALUE(rt_results) TYPE ty_results.

    "! Führt einen Lauf aus und schreibt ihn ins Laufprotokoll. Schließt die Transaktion ab.
    "! Das Ergebnis ist Warnung, wenn mindestens eine Tabelle nicht grün ist.
    "! @parameter iv_group_id | Gruppe, deren Tabellen geprüft werden
    "! @parameter rs_run      | Ergebnis und Zähler des Laufs; bei einem Fehler mit Text und ohne Zähler
    METHODS run
      IMPORTING
        iv_group_id   TYPE ztdp_group
      RETURNING
        VALUE(rs_run) TYPE ty_run.

  PRIVATE SECTION.
    "! Erwartete Trigger je Quelltabelle: Einfügen, Ändern, Löschen
    CONSTANTS c_trigger_count TYPE i VALUE 3.
    "! Minuten eines Tages; die Haltefristen sind in Tagen gepflegt
    CONSTANTS c_minutes_per_day TYPE i VALUE 1440.

    "! Lesender Zugriff auf die Einstellungen
    DATA mo_config TYPE REF TO zcl_tdp_config.
    "! Datenbankschicht für Trigger und Sequenz
    DATA mo_db TYPE REF TO zif_tdp_db.
    "! Feldlisten aus dem Dictionary
    DATA mo_dictionary TYPE REF TO zif_tdp_dictionary.

    "! Baut den Ergebnissatz einer Prüfung
    "! @parameter is_facts       | Liefert Tabelle und Prüfzeitpunkt
    "! @parameter iv_check_id    | Prüfung, siehe c_check
    "! @parameter iv_criticality | Ampel der Prüfung
    "! @parameter iv_measured    | Gemessener Wert, falls die Prüfung einen hat
    "! @parameter iv_threshold   | Grenze, gegen die gemessen wurde
    "! @parameter iv_text        | Text zum Ergebnis
    "! @parameter rs_result      | Satz für ZTDP_CHK
    METHODS result
      IMPORTING
        is_facts         TYPE ty_facts
        iv_check_id      TYPE ztdp_check_id
        iv_criticality   TYPE ztdp_criticality
        iv_measured      TYPE numeric OPTIONAL
        iv_threshold     TYPE numeric OPTIONAL
        iv_text          TYPE csequence
      RETURNING
        VALUE(rs_result) TYPE ztdp_chk.

    "! Grün bis zur gelben Grenze, gelb bis zur roten, darüber rot
    "! @parameter iv_value       | Gemessener Wert
    "! @parameter iv_yellow      | Grenze, über der die Ampel gelb wird
    "! @parameter iv_red         | Grenze, über der die Ampel rot wird
    "! @parameter rv_criticality | Ampel
    METHODS rate
      IMPORTING
        iv_value              TYPE numeric
        iv_yellow             TYPE numeric
        iv_red                TYPE numeric
      RETURNING
        VALUE(rv_criticality) TYPE ztdp_criticality.

    "! Ganze Minuten zwischen zwei Zeitpunkten
    "! @parameter iv_from    | Früherer Zeitpunkt
    "! @parameter iv_to      | Späterer Zeitpunkt
    "! @parameter rv_minutes | Abgerundete Minuten; 0, wenn einer der Zeitpunkte fehlt
    METHODS minutes_between
      IMPORTING
        iv_from           TYPE utclong
        iv_to             TYPE utclong
      RETURNING
        VALUE(rv_minutes) TYPE ztdp_row_count.

    "! Sammelt die Fakten einer Tabelle aus Datenbankkatalog, Dictionary, Zählern und Laufprotokoll
    "! @parameter is_settings | Einstellungen der Tabelle
    "! @parameter is_group    | Einstellungen der Gruppe
    "! @parameter is_stat     | Stand der Tabelle aus ZTDP_STAT
    "! @parameter iv_now      | Zeitpunkt des Prüflaufs
    "! @parameter rs_facts    | Fakten für die Bewertung
    "! @raising zcx_tdp | Namensstamm ungültig oder Trigger und Sequenz lassen sich nicht lesen
    METHODS collect_facts
      IMPORTING
        is_settings     TYPE ztdp_tab
        is_group        TYPE ztdp_grp
        is_stat         TYPE ztdp_stat
        iv_now          TYPE utclong
      RETURNING
        VALUE(rs_facts) TYPE ty_facts
      RAISING
        zcx_tdp.

    "! Mittel der übertragenen Logsätze je Tag aus den Übertragungsläufen der letzten sieben Tage
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter iv_now     | Zeitpunkt des Prüflaufs
    "! @parameter rv_changes | Änderungen je Tag, abgerundet
    METHODS changes_per_day
      IMPORTING
        iv_tabname        TYPE ztdp_tabname
        iv_now            TYPE utclong
      RETURNING
        VALUE(rv_changes) TYPE ztdp_row_count.

    "! Prüft alle Tabellen der Gruppe mit dem Status Aktiv, Lücke oder Fehler und speichert das Ergebnis
    "! @parameter is_group | Einstellungen der Gruppe
    "! @parameter iv_now   | Zeitpunkt des Prüflaufs
    "! @parameter cs_run   | Zähler des Laufs, werden je Tabelle fortgeschrieben
    "! @raising zcx_tdp | Die Fakten einer Tabelle lassen sich nicht einsammeln
    METHODS check_tables
      IMPORTING
        is_group TYPE ztdp_grp
        iv_now   TYPE utclong
      CHANGING
        cs_run   TYPE ty_run
      RAISING
        zcx_tdp.

    "! Ersetzt die Prüfergebnisse der Tabelle in ZTDP_CHK und schreibt Ampel, Status, Statustext
    "! und Zähler nach ZTDP_STAT; eine aktive Tabelle ohne vollständige Trigger wird zur Lücke
    "! @parameter is_facts   | Fakten zur Tabelle
    "! @parameter it_results | Ergebnisse der Bewertung
    "! @parameter cs_run     | Zähler des Laufs: geprüfte, gelbe und rote Tabellen
    METHODS save
      IMPORTING
        is_facts   TYPE ty_facts
        it_results TYPE ty_results
      CHANGING
        cs_run     TYPE ty_run.

ENDCLASS.


CLASS zcl_tdp_check IMPLEMENTATION.

  METHOD constructor.
    mo_config = COND #( WHEN io_config IS BOUND THEN io_config ELSE NEW zcl_tdp_config( ) ).
    mo_db = COND #( WHEN io_db IS BOUND THEN io_db ELSE zcl_tdp_db_factory=>get_db( ) ).
    mo_dictionary = COND #( WHEN io_dictionary IS BOUND THEN io_dictionary ELSE zcl_tdp_db_factory=>get_dictionary( ) ).
  ENDMETHOD.


  METHOD evaluate.
    DATA lv_text TYPE string.
    DATA(lc_green) = zif_tdp_constants=>criticality-green.
    DATA(lc_yellow) = zif_tdp_constants=>criticality-yellow.
    DATA(lc_red) = zif_tdp_constants=>criticality-red.

    " Trigger vorhanden und gültig
    MESSAGE i030(ztdp) WITH |{ is_facts-triggers_valid }| |{ c_trigger_count }| INTO lv_text.
    APPEND result( is_facts       = is_facts
                   iv_check_id    = c_check-trigger
                   iv_criticality = COND #( WHEN is_facts-triggers_valid >= c_trigger_count THEN lc_green ELSE lc_red )
                   iv_measured    = is_facts-triggers_valid
                   iv_threshold   = c_trigger_count
                   iv_text        = lv_text ) TO rt_results.

    " Sequenz vorhanden
    IF is_facts-sequence_exists = abap_true.
      MESSAGE i031(ztdp) INTO lv_text.
    ELSE.
      MESSAGE i032(ztdp) INTO lv_text.
    ENDIF.
    APPEND result( is_facts       = is_facts
                   iv_check_id    = c_check-sequence
                   iv_criticality = COND #( WHEN is_facts-sequence_exists = abap_true THEN lc_green ELSE lc_red )
                   iv_text        = lv_text ) TO rt_results.

    " Generierte Objekte: Die Tabellen stehen im Dictionary und die Klasse liefert Zähler.
    " Die Delta-Views sind nicht geprüft.
    IF is_facts-missing_object IS INITIAL.
      MESSAGE i033(ztdp) INTO lv_text.
    ELSE.
      MESSAGE i034(ztdp) WITH is_facts-missing_object INTO lv_text.
    ENDIF.
    APPEND result( is_facts       = is_facts
                   iv_check_id    = c_check-objects
                   iv_criticality = COND #( WHEN is_facts-missing_object IS INITIAL THEN lc_green ELSE lc_red )
                   iv_text        = lv_text ) TO rt_results.

    " Feldliste passt zur Quelltabelle
    MESSAGE i035(ztdp) WITH |{ is_facts-new_fields }| |{ is_facts-missing_fields }| INTO lv_text.
    APPEND result( is_facts       = is_facts
                   iv_check_id    = c_check-fields
                   iv_criticality = COND #( WHEN is_facts-missing_fields > 0 THEN lc_red
                                            WHEN is_facts-new_fields > 0     THEN lc_yellow
                                            ELSE lc_green )
                   iv_measured    = is_facts-new_fields + is_facts-missing_fields
                   iv_text        = lv_text ) TO rt_results.

    " Letzte erfolgreiche Übertragung; vor der ersten zählt der Zeitpunkt der Aktivierung
    IF is_facts-interval_min > 0.
      DATA(lv_since_transfer) = minutes_between(
        iv_from = COND #( WHEN is_facts-stat-last_transfer_at IS NOT INITIAL
                          THEN is_facts-stat-last_transfer_at
                          ELSE is_facts-stat-activated_at )
        iv_to   = is_facts-now ).
      MESSAGE i036(ztdp) WITH |{ lv_since_transfer }| |{ is_facts-interval_min }| INTO lv_text.
      APPEND result( is_facts       = is_facts
                     iv_check_id    = c_check-last_transfer
                     iv_criticality = rate( iv_value  = lv_since_transfer
                                            iv_yellow = 3 * is_facts-interval_min
                                            iv_red    = 10 * is_facts-interval_min )
                     iv_measured    = lv_since_transfer
                     iv_threshold   = 3 * is_facts-interval_min
                     iv_text        = lv_text ) TO rt_results.
    ENDIF.

    IF is_facts-has_counters = abap_true.
      " Rückstand im Log
      IF is_facts-settings-thr_backlog > 0.
        MESSAGE i037(ztdp) WITH |{ is_facts-counters-log_rows }| |{ is_facts-settings-thr_backlog }| INTO lv_text.
        APPEND result( is_facts       = is_facts
                       iv_check_id    = c_check-backlog
                       iv_criticality = rate( iv_value  = is_facts-counters-log_rows
                                              iv_yellow = is_facts-settings-thr_backlog
                                              iv_red    = 10 * is_facts-settings-thr_backlog )
                       iv_measured    = is_facts-counters-log_rows
                       iv_threshold   = is_facts-settings-thr_backlog
                       iv_text        = lv_text ) TO rt_results.
      ENDIF.

      " Alter des ältesten Logsatzes; ein leeres Log ist grün
      IF is_facts-settings-thr_log_age > 0.
        DATA(lv_log_age) = COND ztdp_row_count( WHEN is_facts-counters-log_oldest_at IS NOT INITIAL
                                                THEN minutes_between( iv_from = is_facts-counters-log_oldest_at
                                                                      iv_to   = is_facts-now ) ).
        MESSAGE i038(ztdp) WITH |{ lv_log_age }| |{ is_facts-settings-thr_log_age }| INTO lv_text.
        APPEND result( is_facts       = is_facts
                       iv_check_id    = c_check-log_age
                       iv_criticality = rate( iv_value  = lv_log_age
                                              iv_yellow = is_facts-settings-thr_log_age
                                              iv_red    = 10 * is_facts-settings-thr_log_age )
                       iv_measured    = lv_log_age
                       iv_threshold   = is_facts-settings-thr_log_age
                       iv_text        = lv_text ) TO rt_results.
      ENDIF.

      " Älteste Historie gegen die Haltefrist
      IF is_facts-settings-tdp_level >= zif_tdp_constants=>tdp_level-history
         AND is_facts-settings-retention_his > 0
         AND is_facts-oldest_history_at IS NOT INITIAL.
        DATA(lv_history_minutes) = minutes_between( iv_from = is_facts-oldest_history_at
                                                    iv_to   = is_facts-now ).
        DATA(lv_over_minutes) = lv_history_minutes - is_facts-settings-retention_his * c_minutes_per_day.
        DATA(lv_history_days) = lv_history_minutes DIV c_minutes_per_day.
        MESSAGE i040(ztdp) WITH |{ lv_history_days }| |{ is_facts-settings-retention_his }| INTO lv_text.
        APPEND result( is_facts       = is_facts
                       iv_check_id    = c_check-history_age
                       iv_criticality = rate( iv_value  = lv_over_minutes
                                              iv_yellow = c_minutes_per_day
                                              iv_red    = 7 * c_minutes_per_day )
                       iv_measured    = lv_history_days
                       iv_threshold   = is_facts-settings-retention_his
                       iv_text        = lv_text ) TO rt_results.
      ENDIF.

      " Batch-Stände stimmig: Keine Tabelle darf weiter sein als die Gruppe
      DATA(lv_max_batch) = nmax( val1 = is_facts-counters-dpt_max_batch
                                 val2 = is_facts-counters-his_max_batch ).
      MESSAGE i041(ztdp) WITH |{ lv_max_batch }| |{ is_facts-last_batch }| INTO lv_text.
      APPEND result( is_facts       = is_facts
                     iv_check_id    = c_check-batch
                     iv_criticality = COND #( WHEN lv_max_batch > is_facts-last_batch THEN lc_red ELSE lc_green )
                     iv_measured    = lv_max_batch
                     iv_threshold   = is_facts-last_batch
                     iv_text        = lv_text ) TO rt_results.
    ENDIF.

    " Letzter Cleanup-Lauf; nur wenn die Tabelle überhaupt eine Haltefrist hat
    IF is_facts-cleanup_int_min > 0
       AND ( is_facts-settings-retention_his > 0 OR is_facts-settings-retention_del > 0 ).
      DATA(lv_since_cleanup) = minutes_between(
        iv_from = COND #( WHEN is_facts-stat-last_cleanup_at IS NOT INITIAL
                          THEN is_facts-stat-last_cleanup_at
                          ELSE is_facts-stat-activated_at )
        iv_to   = is_facts-now ).
      MESSAGE i039(ztdp) WITH |{ lv_since_cleanup }| |{ is_facts-cleanup_int_min }| INTO lv_text.
      APPEND result( is_facts       = is_facts
                     iv_check_id    = c_check-last_cleanup
                     iv_criticality = rate( iv_value  = lv_since_cleanup
                                            iv_yellow = 2 * is_facts-cleanup_int_min
                                            iv_red    = 7 * is_facts-cleanup_int_min )
                     iv_measured    = lv_since_cleanup
                     iv_threshold   = 2 * is_facts-cleanup_int_min
                     iv_text        = lv_text ) TO rt_results.
    ENDIF.

    " Fehler in den letzten Läufen
    MESSAGE i042(ztdp) WITH |{ is_facts-failed_runs }| INTO lv_text.
    APPEND result( is_facts       = is_facts
                   iv_check_id    = c_check-run_errors
                   iv_criticality = COND #( WHEN is_facts-failed_runs >= 3 THEN lc_red
                                            WHEN is_facts-failed_runs >= 1 THEN lc_yellow
                                            ELSE lc_green )
                   iv_measured    = is_facts-failed_runs
                   iv_threshold   = 3
                   iv_text        = lv_text ) TO rt_results.

    " Status
    MESSAGE i043(ztdp) WITH is_facts-stat-status INTO lv_text.
    APPEND result( is_facts       = is_facts
                   iv_check_id    = c_check-status
                   iv_criticality = COND #( WHEN is_facts-stat-status = zif_tdp_constants=>status-gap
                                              OR is_facts-stat-status = zif_tdp_constants=>status-error
                                            THEN lc_red ELSE lc_green )
                   iv_text        = lv_text ) TO rt_results.
  ENDMETHOD.


  METHOD result.
    rs_result = VALUE #( tabname        = is_facts-settings-tabname
                         check_id       = iv_check_id
                         criticality    = iv_criticality
                         measured_value = iv_measured
                         threshold      = iv_threshold
                         checked_at     = is_facts-now
                         message_text   = iv_text ).
  ENDMETHOD.


  METHOD rate.
    rv_criticality = COND #( WHEN iv_value > iv_red    THEN zif_tdp_constants=>criticality-red
                             WHEN iv_value > iv_yellow THEN zif_tdp_constants=>criticality-yellow
                             ELSE zif_tdp_constants=>criticality-green ).
  ENDMETHOD.


  METHOD minutes_between.
    IF iv_from IS INITIAL OR iv_to IS INITIAL.
      RETURN.
    ENDIF.
    rv_minutes = trunc( utclong_diff( high = iv_to
                                      low  = iv_from ) / 60 ).
  ENDMETHOD.


  METHOD run.
    DATA(lv_started_at) = utclong_current( ).

    TRY.
        rs_run-run_id = cl_system_uuid=>create_uuid_x16_static( ).
        DATA(ls_group) = mo_config->get_group( iv_group_id ).

        check_tables( EXPORTING is_group = ls_group
                                iv_now   = lv_started_at
                      CHANGING  cs_run   = rs_run ).
        rs_run-run_result = COND #( WHEN rs_run-tables_red > 0 OR rs_run-tables_yellow > 0
                                    THEN zif_tdp_constants=>run_result-warning
                                    ELSE zif_tdp_constants=>run_result-success ).

      CATCH zcx_tdp INTO DATA(lx_tdp).
        ROLLBACK WORK.
        CLEAR: rs_run-tables_checked, rs_run-tables_yellow, rs_run-tables_red.
        rs_run-run_result   = zif_tdp_constants=>run_result-error.
        rs_run-message_text = lx_tdp->get_text( ).

      CATCH cx_uuid_error INTO DATA(lx_uuid).
        rs_run-run_result   = zif_tdp_constants=>run_result-error.
        rs_run-message_text = lx_uuid->get_text( ).
        RETURN.
    ENDTRY.

    DATA(lv_ended_at) = utclong_current( ).
    DATA(ls_run) = VALUE ztdp_run( run_id       = rs_run-run_id
                                   run_type     = zif_tdp_constants=>run_type-check
                                   group_id     = iv_group_id
                                   started_at   = lv_started_at
                                   ended_at     = lv_ended_at
                                   duration_ms  = utclong_diff( high = lv_ended_at
                                                                low  = lv_started_at ) * 1000
                                   run_result   = rs_run-run_result
                                   message_text = rs_run-message_text
                                   started_by   = cl_abap_context_info=>get_user_technical_name( ) ).
    INSERT ztdp_run FROM @ls_run.
    COMMIT WORK.
  ENDMETHOD.


  METHOD check_tables.
    DATA ls_stat TYPE ztdp_stat.

    " Die Einstellungen der Tabelle werden vollständig gebraucht (Stufe, Fristen, Schwellwerte)
    SELECT t~* FROM ztdp_tab AS t
      INNER JOIN ztdp_stat AS s ON s~tabname = t~tabname
      WHERE t~group_id = @is_group-group_id
        AND s~status IN ( @zif_tdp_constants=>status-active,
                          @zif_tdp_constants=>status-gap,
                          @zif_tdp_constants=>status-error )
      ORDER BY t~tabname
      INTO TABLE @DATA(lt_settings).

    LOOP AT lt_settings INTO DATA(ls_settings).
      CLEAR ls_stat.
      SELECT SINGLE tabname, status, activated_at, last_transfer_at, last_cleanup_at
        FROM ztdp_stat
        WHERE tabname = @ls_settings-tabname
        INTO CORRESPONDING FIELDS OF @ls_stat.

      DATA(ls_facts) = collect_facts( is_settings = ls_settings
                                      is_group    = is_group
                                      is_stat     = ls_stat
                                      iv_now      = iv_now ).
      save( EXPORTING is_facts   = ls_facts
                      it_results = evaluate( ls_facts )
            CHANGING  cs_run     = cs_run ).
    ENDLOOP.
  ENDMETHOD.


  METHOD collect_facts.
    rs_facts = VALUE #( now          = iv_now
                        settings     = is_settings
                        interval_min = is_group-interval_min
                        stat         = is_stat ).
    rs_facts-cleanup_int_min = mo_config->get_global( )-cleanup_int_min.

    SELECT SINGLE last_batch FROM ztdp_ctl
      WHERE group_id = @is_group-group_id
      INTO @rs_facts-last_batch.

    DATA(ls_names) = mo_config->get_naming( )->get_names( is_settings-name_stem ).

    " Trigger und Sequenz aus dem Datenbankkatalog
    LOOP AT mo_db->get_triggers( is_settings-tabname ) INTO DATA(ls_trigger)
         WHERE is_valid = abap_true
           AND ( name = ls_names-trigger_insert OR name = ls_names-trigger_update OR name = ls_names-trigger_delete ).
      rs_facts-triggers_valid += 1.
    ENDLOOP.
    rs_facts-sequence_exists = mo_db->sequence_exists( ).

    " Generierte Tabellen: Sie müssen im Dictionary vorhanden sein
    DATA(lt_tables) = VALUE string_table( ( CONV string( ls_names-log_table ) )
                                          ( CONV string( ls_names-dpt_table ) ) ).
    IF is_settings-tdp_level >= zif_tdp_constants=>tdp_level-history.
      APPEND CONV string( ls_names-his_table ) TO lt_tables.
    ENDIF.
    LOOP AT lt_tables INTO DATA(lv_table).
      TRY.
          mo_dictionary->get_fields( CONV #( lv_table ) ).
        CATCH zcx_tdp.
          rs_facts-missing_object = lv_table.
          EXIT.
      ENDTRY.
    ENDLOOP.

    " Generierte Klasse: Sie liefert zugleich die Zähler
    IF rs_facts-missing_object IS INITIAL.
      TRY.
          rs_facts-counters = zcl_tdp_db_factory=>get_statistics( ls_names-amdp_class )->get_counters( ).
          rs_facts-has_counters = abap_true.
        CATCH zcx_tdp.
          rs_facts-missing_object = ls_names-amdp_class.
      ENDTRY.
    ENDIF.

    " Feldliste gegen die Quelltabelle
    DATA(lt_field_settings) = mo_config->get_field_settings( is_settings-tabname ).
    TRY.
        DATA(lt_fields) = mo_dictionary->get_fields( is_settings-tabname ).
        LOOP AT lt_fields INTO DATA(ls_field).
          IF NOT line_exists( lt_field_settings[ fieldname = ls_field-fieldname ] ).
            rs_facts-new_fields += 1.
          ENDIF.
        ENDLOOP.
        LOOP AT lt_field_settings INTO DATA(ls_field_setting) WHERE transfer = abap_true.
          IF NOT line_exists( lt_fields[ fieldname = ls_field_setting-fieldname ] ).
            rs_facts-missing_fields += 1.
          ENDIF.
        ENDLOOP.
      CATCH zcx_tdp.
        " Die Quelltabelle selbst fehlt: Alle übertragenen Felder fehlen
        rs_facts-missing_fields = lines( lt_field_settings ).
    ENDTRY.

    " Commit-Zeitpunkt des ältesten Batches der Historie
    IF rs_facts-counters-his_min_batch > 0.
      SELECT SINGLE committed_at FROM ztdp_batch
        WHERE group_id = @is_group-group_id
          AND batch_no = @rs_facts-counters-his_min_batch
        INTO @rs_facts-oldest_history_at.
    ENDIF.

    " Fehlgeschlagene Übertragungsläufe seit der letzten erfolgreichen Übertragung der Tabelle.
    " Erfolgreiche Leerläufe stehen nicht im Protokoll, deshalb der Vergleich mit ZTDP_STAT.
    SELECT COUNT(*) FROM ztdp_run
      WHERE group_id   = @is_group-group_id
        AND run_type   = @zif_tdp_constants=>run_type-transfer
        AND run_result = @zif_tdp_constants=>run_result-error
        AND started_at > @is_stat-last_transfer_at
      INTO @rs_facts-failed_runs.
  ENDMETHOD.


  METHOD changes_per_day.
    DATA(lv_since) = utclong_add( val  = iv_now
                                  days = -7 ).
    SELECT SUM( t~log_rows ) FROM ztdp_run_t AS t
      INNER JOIN ztdp_run AS r ON r~run_id = t~run_id
      WHERE t~tabname    = @iv_tabname
        AND r~run_type   = @zif_tdp_constants=>run_type-transfer
        AND r~started_at >= @lv_since
      INTO @DATA(lv_week).
    rv_changes = lv_week DIV 7.
  ENDMETHOD.


  METHOD save.
    DATA(lv_tabname) = is_facts-settings-tabname.

    DELETE FROM ztdp_chk WHERE tabname = @lv_tabname.
    INSERT ztdp_chk FROM TABLE @it_results.

    " Die schlechteste Prüfung bestimmt Ampel und Statustext: Rot vor Gelb vor Grün
    DATA(ls_worst) = VALUE ztdp_chk( criticality = zif_tdp_constants=>criticality-green ).
    LOOP AT it_results INTO DATA(ls_result) WHERE criticality > zif_tdp_constants=>criticality-neutral.
      IF ls_result-criticality < ls_worst-criticality.
        ls_worst = ls_result.
      ENDIF.
    ENDLOOP.
    DATA(lv_status_text) = COND ztdp_message_text( WHEN ls_worst-criticality <> zif_tdp_constants=>criticality-green
                                                   THEN ls_worst-message_text ).

    " Ohne Trigger können Änderungen fehlen: Lesen sperren, bis neu initialisiert ist
    DATA(lv_status) = is_facts-stat-status.
    DATA(lv_trigger_ok) = xsdbool( is_facts-triggers_valid >= c_trigger_count ).
    IF lv_trigger_ok = abap_false AND lv_status = zif_tdp_constants=>status-active.
      lv_status = zif_tdp_constants=>status-gap.
      MESSAGE e044(ztdp) INTO lv_status_text.
    ENDIF.
    DATA(lv_trigger_result) = COND ztdp_result( WHEN lv_trigger_ok = abap_true
                                                THEN zif_tdp_constants=>run_result-success
                                                ELSE zif_tdp_constants=>run_result-error ).
    DATA(lv_changes_per_day) = changes_per_day( iv_tabname = lv_tabname
                                                iv_now     = is_facts-now ).

    UPDATE ztdp_stat SET status          = @lv_status,
                         criticality     = @ls_worst-criticality,
                         status_text     = @lv_status_text,
                         last_trgchk_at  = @is_facts-now,
                         last_trgchk_res = @lv_trigger_result,
                         changes_per_day = @lv_changes_per_day
      WHERE tabname = @lv_tabname.
    IF is_facts-has_counters = abap_true.
      UPDATE ztdp_stat SET log_rows      = @is_facts-counters-log_rows,
                           log_oldest_at = @is_facts-counters-log_oldest_at,
                           dpt_rows      = @is_facts-counters-dpt_rows,
                           dpt_deleted   = @is_facts-counters-dpt_deleted,
                           his_rows      = @is_facts-counters-his_rows,
                           counted_at    = @is_facts-now
        WHERE tabname = @lv_tabname.
    ENDIF.

    cs_run-tables_checked += 1.
    CASE ls_worst-criticality.
      WHEN zif_tdp_constants=>criticality-red.
        cs_run-tables_red += 1.
      WHEN zif_tdp_constants=>criticality-yellow.
        cs_run-tables_yellow += 1.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.

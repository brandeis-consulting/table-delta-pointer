"! Abnahme nach Konzept, Abschnitt 13: Lasttest mit parallelen Änderungen und Löschungen, einem
"! abgebrochenen Joblauf und einem Cleanup-Lauf. Danach muss gelten:
"! <ul>
"! <li>Ein per Stufe 1 fortgeschriebenes Ziel ist identisch mit der Quelltabelle.</li>
"! <li>Das Nachspielen der Historie aus Stufe 3 ergibt denselben Stand.</li>
"! <li>Der Monitor zeigt für jeden provozierten Fehler die erwartete Ampel.</li>
"! </ul>
"! In ADT mit F9 ausführen; Voraussetzung ist ein Lauf von ZCL_TDP_DEMO_GEN (Gruppe DEMO).
"! Der Lauf leert die Demo-Tabellen für Kopf und Position, stellt den Kopf auf Stufe 3 und die
"! Position auf Stufe 1, generiert beide neu und dauert einige Minuten. Er ist wiederholbar.
"! Das Programm spielt den Abnehmer: Es hält seine Ziele in internen Tabellen, liest das Delta
"! über die freigegebenen Views im geprüften Lesefenster und merkt sich den gelesenen Batch.
"! Der Lasttest braucht freie Dialog-Workprozesse für die Schreiber und den Übertragungsjob;
"! wie viele Aufgaben wirklich gleichzeitig liefen, steht in der Ausgabe.
CLASS zcl_tdp_demo_accept DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    "! Ziel des Abnehmers für den Auftragskopf
    TYPES ty_headers TYPE SORTED TABLE OF ztdp_demo_hdr WITH UNIQUE KEY order_id.
    "! Ziel des Abnehmers für die Auftragsposition
    TYPES ty_items TYPE SORTED TABLE OF ztdp_demo_itm WITH UNIQUE KEY order_id item_no.
    "! Liste von Tabellennamen
    TYPES ty_tabnames TYPE STANDARD TABLE OF ztdp_tabname WITH EMPTY KEY.
    TYPES:
      "! Ergebnis eines Abnahmekriteriums
      BEGIN OF ty_result,
        "! Kriterium erfüllt
        passed    TYPE abap_bool,
        "! Bezeichnung des Kriteriums
        criterion TYPE string,
        "! Gemessene Werte zum Kriterium
        detail    TYPE string,
      END OF ty_result.

    "! Gruppe der Demo-Tabellen
    CONSTANTS c_group TYPE ztdp_group VALUE 'DEMO'.
    "! Auftragskopf, im Test auf Stufe 3
    CONSTANTS c_header TYPE ztdp_tabname VALUE 'ZTDP_DEMO_HDR'.
    "! Auftragsposition, im Test auf Stufe 1
    CONSTANTS c_item TYPE ztdp_tabname VALUE 'ZTDP_DEMO_ITM'.
    "! Steht nur während des abgebrochenen Laufs in den Einstellungen; hat keine generierte Klasse
    CONSTANTS c_dummy TYPE ztdp_tabname VALUE 'ZTDP_DEMO_ZZZ'.
    "! Die Views entstehen beim Generieren neu; deshalb werden sie dynamisch gelesen
    CONSTANTS c_view_header_state TYPE string VALUE `ZTDP_D1_DEMO_HDR`.
    "! Delta-View Stand der Position
    CONSTANTS c_view_item_state TYPE string VALUE `ZTDP_D1_DEMO_ITM`.
    "! Delta-View Abbild des Kopfs
    CONSTANTS c_view_header_image TYPE string VALUE `ZTDP_D2_DEMO_HDR`.
    "! Anzahl der Schreiber je Lastphase
    CONSTANTS c_writers TYPE i VALUE 4.
    "! Transaktionen je Schreiber
    CONSTANTS c_rounds TYPE i VALUE 40.
    "! Leere Läufe in Folge, nach denen der Übertragungsjob einer Lastphase endet
    CONSTANTS c_job_empty_runs TYPE i VALUE 20.
    "! Aufträge, die schon vor der Aktivierung bestehen
    CONSTANTS c_base_orders TYPE i VALUE 5.

    "! Ausgabe des Laufs
    DATA mo_out TYPE REF TO if_oo_adt_classrun_out.
    "! Ergebnisse aller geprüften Kriterien
    DATA mt_results TYPE STANDARD TABLE OF ty_result WITH EMPTY KEY.

    "! Ziele des Abnehmers: Kopf und Position über Stufe 1, Kopf zusätzlich aus der Historie
    DATA mt_header_state TYPE ty_headers.
    "! Ziel Position über Stufe 1
    DATA mt_item_state TYPE ty_items.
    "! Ziel Kopf, nachgespielt aus der Historie der Stufe 3
    DATA mt_header_image TYPE ty_headers.
    "! Zuletzt gelesener Batch je Ziel
    DATA mv_from_header_state TYPE ztdp_batchno.
    "! Zuletzt gelesener Batch des Ziels Position
    DATA mv_from_item_state TYPE ztdp_batchno.
    "! Zuletzt gelesener Batch des Ziels Kopf aus der Historie
    DATA mv_from_header_image TYPE ztdp_batchno.
    "! Startstand des Kopfs bei der Aktivierung
    DATA mv_init_header TYPE ztdp_batchno.
    "! Before-Images oder Löschsätze, deren Werte nicht zum nachgespielten Stand passten
    DATA mv_image_mismatches TYPE i.
    "! Gelesene Sätze der Historie
    DATA mv_image_rows TYPE i.

    "! Hält das Ergebnis eines Kriteriums fest und gibt es aus
    "! @parameter iv_criterion | Bezeichnung des Kriteriums
    "! @parameter iv_passed    | Kriterium erfüllt
    "! @parameter iv_detail    | Gemessene Werte
    METHODS expect
      IMPORTING
        iv_criterion TYPE string
        iv_passed    TYPE abap_bool
        iv_detail    TYPE string OPTIONAL.

    "! Einstellungen, Generieren, Bestand vor der Aktivierung, Aktivieren, Vollabzug
    "! @raising zcx_tdp | Generieren oder Aktivieren ist gescheitert
    METHODS setup
      RAISING
        zcx_tdp.

    "! Ein Übertragungsjob und mehrere Schreiber laufen gleichzeitig in eigenen Sitzungen.
    "! Geprüft wird, dass sie sich zeitlich wirklich überlappen.
    "! @parameter iv_phase | Lastphase; hält die Auftragsnummern auseinander
    METHODS parallel_load
      IMPORTING
        iv_phase TYPE i.

    "! Überträgt, bis das Log leer ist
    "! @raising zcx_tdp | Ein Lauf endete mit Fehler
    METHODS drain
      RAISING
        zcx_tdp.

    "! Liest das Delta seit dem letzten Stand und führt die drei Ziele nach
    "! @raising zcx_tdp                  | Lesefenster abgelehnt
    "! @raising cx_sy_create_data_error  | Delta-View fehlt
    "! @raising cx_sy_dynamic_osql_error | Delta-View nicht lesbar
    METHODS consume
      RAISING
        zcx_tdp
        cx_sy_create_data_error
        cx_sy_dynamic_osql_error.

    "! Vergleicht die drei Ziele des Abnehmers mit den Quelltabellen
    "! @parameter iv_step | Schritt des Tests, für die Ausgabe
    METHODS compare
      IMPORTING
        iv_step TYPE string.

    "! Ein Lauf bricht nach den echten Tabellen ab; nichts darf übertragen oder verloren sein
    "! @raising zcx_tdp | Einstellungen nicht lesbar
    METHODS aborted_run
      RAISING
        zcx_tdp.

    "! Cleanup-Lauf über die Historie; danach muss ein alter Stand für die Historie abgelehnt
    "! werden und über die Delta-Pointer-Tabelle lesbar bleiben
    "! @raising zcx_tdp | Cleanup gescheitert
    METHODS cleanup
      RAISING
        zcx_tdp.

    "! Änderungen in der eigenen Sitzung, damit nach dem Cleanup weitergelesen wird
    METHODS small_changes.

    "! Rückstand über dem Schwellwert und Verlust der Trigger; der Monitor muss beides zeigen
    "! @raising zcx_tdp                  | Prüfung oder Neuinitialisierung gescheitert
    "! @raising cx_sy_create_data_error  | Delta-View fehlt
    "! @raising cx_sy_dynamic_osql_error | Delta-View nicht lesbar
    METHODS monitor_lights
      RAISING
        zcx_tdp
        cx_sy_create_data_error
        cx_sy_dynamic_osql_error.

    "! Aktueller Inhalt der Quelltabelle Kopf
    "! @parameter rt_headers | Alle Auftragsköpfe
    METHODS source_headers
      RETURNING
        VALUE(rt_headers) TYPE ty_headers.

    "! Aktueller Inhalt der Quelltabelle Position
    "! @parameter rt_items | Alle Auftragspositionen
    METHODS source_items
      RETURNING
        VALUE(rt_items) TYPE ty_items.

    "! Liest eine Delta-View im Lesefenster
    "! @parameter iv_view     | Name der Delta-View
    "! @parameter is_window   | Lesefenster aus ZCL_TDP_WINDOW
    "! @parameter iv_order_by | Sortierung
    "! @parameter rr_rows     | Gelesene Zeilen im Zeilentyp der View
    "! @raising cx_sy_create_data_error  | Delta-View fehlt
    "! @raising cx_sy_dynamic_osql_error | Delta-View nicht lesbar
    METHODS read_view
      IMPORTING
        iv_view        TYPE string
        is_window      TYPE zcl_tdp_window=>ty_window
        iv_order_by    TYPE string
      RETURNING
        VALUE(rr_rows) TYPE REF TO data
      RAISING
        cx_sy_create_data_error
        cx_sy_dynamic_osql_error.

    "! Führt das Ziel Kopf aus der Delta-View Stand nach
    "! @parameter ir_rows | Zeilen der Delta-View
    METHODS apply_header_state
      IMPORTING
        ir_rows TYPE REF TO data.

    "! Führt das Ziel Position aus der Delta-View Stand nach
    "! @parameter ir_rows | Zeilen der Delta-View
    METHODS apply_item_state
      IMPORTING
        ir_rows TYPE REF TO data.

    "! Spielt die Historie der Stufe 3 auf das Ziel Kopf nach und prüft dabei Before-Images
    "! und Löschsätze gegen den nachgespielten Stand
    "! @parameter ir_rows | Zeilen der Delta-View Abbild in der Reihenfolge der Änderungen
    METHODS apply_header_image
      IMPORTING
        ir_rows TYPE REF TO data.

    "! Sätze im Log der Tabelle, über alle Mandanten
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter rv_rows    | Anzahl der Logsätze
    "! @raising zcx_tdp      | Logtabelle nicht lesbar
    METHODS log_rows
      IMPORTING
        iv_tabname     TYPE ztdp_tabname
      RETURNING
        VALUE(rv_rows) TYPE ztdp_row_count
      RAISING
        zcx_tdp.

    "! Ampel einer Prüfung, wie der Monitor sie zeigt; 0, wenn es kein Ergebnis gibt
    "! @parameter iv_tabname  | Quelltabelle
    "! @parameter iv_check_id | Kennung der Prüfung
    "! @parameter rv_light    | Ampelwert
    METHODS check_light
      IMPORTING
        iv_tabname      TYPE ztdp_tabname
        iv_check_id     TYPE ztdp_check_id
      RETURNING
        VALUE(rv_light) TYPE ztdp_criticality.

    "! Bezeichnung eines Ampelwerts für die Ausgabe
    "! @parameter iv_light | Ampelwert
    "! @parameter rv_text  | Grün, Gelb, Rot oder ohne Ergebnis
    METHODS light_text
      IMPORTING
        iv_light       TYPE ztdp_criticality
      RETURNING
        VALUE(rv_text) TYPE string.

ENDCLASS.


CLASS zcl_tdp_demo_accept IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    mo_out = out.
    DATA(lv_started_at) = utclong_current( ).

    TRY.
        setup( ).

        parallel_load( 1 ).
        drain( ).
        consume( ).
        compare( `Nach Lastphase 1` ) ##NO_TEXT.

        aborted_run( ).
        parallel_load( 2 ).
        drain( ).
        consume( ).
        compare( `Nach Abbruch und Lastphase 2` ) ##NO_TEXT.

        cleanup( ).
        small_changes( ).
        drain( ).
        consume( ).
        compare( `Nach dem Cleanup` ) ##NO_TEXT.

        monitor_lights( ).
        drain( ).
        consume( ).
        compare( `Am Ende` ) ##NO_TEXT.

      CATCH zcx_tdp INTO DATA(lx_tdp).
        ROLLBACK WORK.
        expect( iv_criterion = `Ablauf ohne Abbruch`
                iv_passed    = abap_false
                iv_detail    = lx_tdp->get_text( ) ) ##NO_TEXT.
        LOOP AT lx_tdp->details INTO DATA(lv_detail).
          out->write( |  { lv_detail }| ).
        ENDLOOP.
      CATCH cx_sy_create_data_error cx_sy_dynamic_osql_error INTO DATA(lx_dynamic).
        ROLLBACK WORK.
        expect( iv_criterion = `Ablauf ohne Abbruch`
                iv_passed    = abap_false
                iv_detail    = lx_dynamic->get_text( ) ) ##NO_TEXT.
    ENDTRY.

    " Die Attrappe darf nie stehen bleiben
    DELETE FROM ztdp_tab WHERE tabname = @c_dummy.
    DELETE FROM ztdp_stat WHERE tabname = @c_dummy.
    COMMIT WORK.

    DATA(lv_failed) = 0.
    LOOP AT mt_results TRANSPORTING NO FIELDS WHERE passed = abap_false.
      lv_failed += 1.
    ENDLOOP.
    DATA(lv_seconds) = round( val = utclong_diff( high = utclong_current( ) low = lv_started_at ) dec = 0 ).
    out->write( `----------------------------------------------------------------` ).
    out->write( |{ lines( mt_results ) } Kriterien geprüft, { lv_failed } nicht erfüllt, Dauer { lv_seconds } s.| ) ##NO_TEXT.
    out->write( COND string( WHEN lv_failed = 0 AND mt_results IS NOT INITIAL
                             THEN `Abnahme: bestanden`
                             ELSE `Abnahme: NICHT bestanden` ) ) ##NO_TEXT.
  ENDMETHOD.


  METHOD expect.
    APPEND VALUE #( passed = iv_passed criterion = iv_criterion detail = iv_detail ) TO mt_results.
    mo_out->write( |{ COND string( WHEN iv_passed = abap_true THEN `OK    ` ELSE `FEHLER` ) } { iv_criterion }| &&
                   |{ COND string( WHEN iv_detail IS NOT INITIAL THEN |: { iv_detail }| ) }| ).
  ENDMETHOD.


  METHOD setup.
    DATA lt_field_rows TYPE STANDARD TABLE OF ztdp_fld WITH EMPTY KEY.
    DATA lt_headers TYPE STANDARD TABLE OF ztdp_demo_hdr WITH EMPTY KEY.
    DATA lt_items TYPE STANDARD TABLE OF ztdp_demo_itm WITH EMPTY KEY.

    DATA(lo_config) = NEW zcl_tdp_config( ).
    DATA(lo_activator) = NEW zcl_tdp_activator( ).
    DATA(lo_dictionary) = zcl_tdp_db_factory=>get_dictionary( ).
    DATA(lt_tables) = VALUE ty_tabnames( ( c_header ) ( c_item ) ).

    " Die Gruppe muss es geben; eine Attrappe aus einem abgebrochenen Lauf wird entfernt
    lo_config->get_group( c_group ).
    DELETE FROM ztdp_tab WHERE tabname = @c_dummy.
    DELETE FROM ztdp_stat WHERE tabname = @c_dummy.
    COMMIT WORK.

    LOOP AT lt_tables INTO DATA(lv_tabname).
      lo_config->get_table( lv_tabname ).

      SELECT SINGLE status FROM ztdp_stat
        WHERE tabname = @lv_tabname
        INTO @DATA(lv_status).
      IF sy-subrc = 0 AND ( lv_status = zif_tdp_constants=>status-active
                            OR lv_status = zif_tdp_constants=>status-gap ).
        lo_activator->deactivate( lv_tabname ).
        COMMIT WORK.
      ENDIF.

      " Kopf: Abbild mit 14 Tagen Haltefrist. Position: Stand. Alle Felder werden übertragen.
      DATA(lv_level) = COND ztdp_level( WHEN lv_tabname = c_header
                                        THEN zif_tdp_constants=>tdp_level-image
                                        ELSE zif_tdp_constants=>tdp_level-state ).
      DATA(lv_retention) = COND ztdp_retention_days( WHEN lv_tabname = c_header THEN 14 ).
      UPDATE ztdp_tab SET tdp_level     = @lv_level,
                          retention_his = @lv_retention,
                          thr_backlog   = 1000000
        WHERE tabname = @lv_tabname.
      lt_field_rows = CORRESPONDING #( lo_dictionary->propose_field_settings( lv_tabname ) ).
      DELETE FROM ztdp_fld WHERE tabname = @lv_tabname.
      INSERT ztdp_fld FROM TABLE @lt_field_rows.
      COMMIT WORK.

      DATA(ls_generated) = NEW zcl_tdp_generation( )->generate( lv_tabname ).
      mo_out->write( |{ lv_tabname }: Stufe { lv_level }, Objekte generiert.| ) ##NO_TEXT.
      LOOP AT ls_generated-messages INTO DATA(lv_message).
        mo_out->write( |  { lv_message }| ).
      ENDLOOP.
    ENDLOOP.

    " Bestand, den es schon vor der Aktivierung gibt: gemeinsame Aufträge und Altaufträge
    DELETE FROM ztdp_demo_itm.                          "#EC CI_NOWHERE
    DELETE FROM ztdp_demo_hdr.                          "#EC CI_NOWHERE
    DO zcl_tdp_demo_worker=>c_shared_orders TIMES.
      DATA(lv_shared) = zcl_tdp_demo_worker=>shared_order_id( sy-index - 1 ).
      APPEND VALUE #( order_id = lv_shared customer = 'SHARED' order_date = '20261201' order_status = 'A'
                      amount = 100 currency = 'EUR' note = 'Gemeinsamer Auftrag' ) TO lt_headers ##NO_TEXT.
      APPEND VALUE #( order_id = lv_shared item_no = '000010' material = 'M-00' quantity = 1 unit = 'ST' ) TO lt_items.
    ENDDO.
    DO c_base_orders TIMES.
      DATA(lv_base) = CONV ztdp_demo_hdr-order_id( |BASE{ sy-index WIDTH = 6 ALIGN = RIGHT PAD = '0' }| ).
      APPEND VALUE #( order_id = lv_base customer = 'BASE' order_date = '20261201' order_status = 'A'
                      amount = 50 currency = 'EUR' note = 'Altauftrag' ) TO lt_headers ##NO_TEXT.
      APPEND VALUE #( order_id = lv_base item_no = '000010' material = 'M-00' quantity = 2 unit = 'ST' ) TO lt_items.
      APPEND VALUE #( order_id = lv_base item_no = '000020' material = 'M-09' quantity = 3 unit = 'ST' ) TO lt_items.
    ENDDO.
    INSERT ztdp_demo_hdr FROM TABLE @lt_headers.
    INSERT ztdp_demo_itm FROM TABLE @lt_items.
    COMMIT WORK.

    LOOP AT lt_tables INTO lv_tabname.
      lo_activator->activate( lv_tabname ).
    ENDLOOP.
    COMMIT WORK.

    " Initialisierung des Abnehmers: Startstand merken, dann die Quelltabellen vollständig lesen
    SELECT SINGLE init_batch FROM ztdp_stat WHERE tabname = @c_header INTO @mv_init_header.
    SELECT SINGLE init_batch FROM ztdp_stat WHERE tabname = @c_item INTO @mv_from_item_state.
    mv_from_header_state = mv_init_header.
    mv_from_header_image = mv_init_header.
    mt_header_state = source_headers( ).
    mt_header_image = mt_header_state.
    mt_item_state   = source_items( ).
    mo_out->write( |Aktiviert bei Batch { mv_init_header }. Vollabzug: { lines( mt_header_state ) } Köpfe, | &&
                   |{ lines( mt_item_state ) } Positionen.| ) ##NO_TEXT.
  ENDMETHOD.


  METHOD parallel_load.
    DATA lt_tasks TYPE cl_abap_parallel=>t_in_inst_tab.

    " Der Übertragungsjob steht vorn: Reichen die freien Workprozesse nicht für alle Aufgaben,
    " startet er trotzdem zusammen mit den ersten Schreibern
    APPEND NEW zcl_tdp_demo_worker( iv_role   = zcl_tdp_demo_worker=>c_role-transfer
                                    iv_rounds = c_job_empty_runs ) TO lt_tasks.
    DO c_writers TIMES.
      APPEND NEW zcl_tdp_demo_worker( iv_role   = zcl_tdp_demo_worker=>c_role-writer
                                      iv_number = sy-index
                                      iv_phase  = iv_phase
                                      iv_rounds = c_rounds ) TO lt_tasks.
    ENDDO.

    NEW cl_abap_parallel( p_num_tasks = lines( lt_tasks ) )->run_inst(
      EXPORTING p_in_tab  = lt_tasks
      IMPORTING p_out_tab = DATA(lt_done) ).

    DATA(lv_changes) = 0.
    DATA(lv_errors) = ``.
    DATA lo_job TYPE REF TO zcl_tdp_demo_worker.
    DATA lt_workers TYPE STANDARD TABLE OF REF TO zcl_tdp_demo_worker WITH EMPTY KEY.

    LOOP AT lt_done INTO DATA(ls_done).
      IF ls_done-inst IS NOT BOUND.
        lv_errors = |{ lv_errors } Aufgabe { sy-tabix }: { ls_done-message }.| ##NO_TEXT.
        CONTINUE.
      ENDIF.
      DATA(lo_worker) = CAST zcl_tdp_demo_worker( ls_done-inst ).
      APPEND lo_worker TO lt_workers.
      IF lo_worker->mv_error IS NOT INITIAL.
        lv_errors = |{ lv_errors } { lo_worker->mv_role }{ lo_worker->mv_number }: { lo_worker->mv_error }.|.
      ENDIF.
      IF lo_worker->mv_role = zcl_tdp_demo_worker=>c_role-writer.
        lv_changes += lo_worker->mv_count.
      ELSE.
        lo_job = lo_worker.
      ENDIF.
    ENDLOOP.

    " Wie viele Schreiber liefen zeitgleich mit dem Übertragungsjob, und wie viele Aufgaben
    " liefen höchstens gleichzeitig? Gezählt wird jeweils zum Beginn einer Aufgabe.
    DATA(lv_overlapping) = 0.
    DATA(lv_parallel) = 0.
    LOOP AT lt_workers INTO DATA(lo_one).
      IF lo_job IS BOUND AND lo_one <> lo_job
         AND lo_one->mv_started_at < lo_job->mv_ended_at
         AND lo_one->mv_ended_at > lo_job->mv_started_at.
        lv_overlapping += 1.
      ENDIF.

      DATA(lv_running) = 0.
      LOOP AT lt_workers INTO DATA(lo_other).
        IF lo_other->mv_started_at <= lo_one->mv_started_at
           AND lo_other->mv_ended_at > lo_one->mv_started_at.
          lv_running += 1.
        ENDIF.
      ENDLOOP.
      lv_parallel = nmax( val1 = lv_parallel
                          val2 = lv_running ).
    ENDLOOP.

    DATA(lv_runs) = COND i( WHEN lo_job IS BOUND THEN lo_job->mv_count ).
    DATA(lv_log_rows) = COND int8( WHEN lo_job IS BOUND THEN lo_job->mv_log_rows ).

    mo_out->write( |Lastphase { iv_phase }: { c_writers } Schreiber, { lv_changes } Änderungsanweisungen; | &&
                   |der Job hat währenddessen in { lv_runs } Läufen { lv_log_rows } Logsätze übertragen. | &&
                   |Höchstens { lv_parallel } von { lines( lt_tasks ) } Aufgaben liefen gleichzeitig.| ) ##NO_TEXT.
    expect( iv_criterion = |Lastphase { iv_phase }: alle Aufgaben ohne Fehler|
            iv_passed    = xsdbool( lv_errors IS INITIAL )
            iv_detail    = lv_errors ) ##NO_TEXT.
    expect( iv_criterion = |Lastphase { iv_phase }: Schreiber und Übertragungsjob liefen gleichzeitig|
            iv_passed    = xsdbool( lv_overlapping > 0 AND lv_runs > 0 )
            iv_detail    = |{ lv_overlapping } von { c_writers } Schreibern überlappen den Job, | &&
                           |{ lv_runs } Läufe mit Batch| ) ##NO_TEXT.
  ENDMETHOD.


  METHOD drain.
    DATA(lo_transfer) = NEW zcl_tdp_transfer( ).
    DO 20 TIMES.
      DATA(ls_run) = lo_transfer->run( c_group ).
      IF ls_run-run_result <> zif_tdp_constants=>run_result-success.
        RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno = '011'
                                                iv_v1    = c_group
                                                iv_text  = ls_run-message_text ).
      ENDIF.
      IF ls_run-log_rows = 0.
        RETURN.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD consume.
    DATA(lo_window) = NEW zcl_tdp_window( ).

    " Stufe 1: Kopf und Position über die Delta-Pointer-Tabelle
    DATA(ls_window) = lo_window->for_state( iv_tabname = c_header
                                            iv_from    = mv_from_header_state ).
    apply_header_state( read_view( iv_view     = c_view_header_state
                                   is_window   = ls_window
                                   iv_order_by = `ORDER_ID` ) ).
    mv_from_header_state = ls_window-batch_to.

    ls_window = lo_window->for_state( iv_tabname = c_item
                                      iv_from    = mv_from_item_state ).
    apply_item_state( read_view( iv_view     = c_view_item_state
                                 is_window   = ls_window
                                 iv_order_by = `ORDER_ID, ITEM_NO` ) ).
    mv_from_item_state = ls_window-batch_to.

    " Stufe 3: Kopf aus der Historie, in der Reihenfolge Batch, laufende Nummer
    ls_window = lo_window->for_history( iv_tabname = c_header
                                        iv_from    = mv_from_header_image ).
    apply_header_image( read_view( iv_view     = c_view_header_image
                                   is_window   = ls_window
                                   iv_order_by = `TDP_BATCH, TDP_SEQ` ) ).
    mv_from_header_image = ls_window-batch_to.
  ENDMETHOD.


  METHOD compare.
    DATA(lt_headers) = source_headers( ).
    DATA(lt_items) = source_items( ).

    expect( iv_criterion = |{ iv_step }: Ziel Kopf aus Stufe 1 ist identisch mit der Quelltabelle|
            iv_passed    = xsdbool( mt_header_state = lt_headers )
            iv_detail    = |Quelle { lines( lt_headers ) }, Ziel { lines( mt_header_state ) } Sätze| ) ##NO_TEXT.
    expect( iv_criterion = |{ iv_step }: Ziel Position aus Stufe 1 ist identisch mit der Quelltabelle|
            iv_passed    = xsdbool( mt_item_state = lt_items )
            iv_detail    = |Quelle { lines( lt_items ) }, Ziel { lines( mt_item_state ) } Sätze| ) ##NO_TEXT.
    expect( iv_criterion = |{ iv_step }: Nachspielen der Historie (Stufe 3) ergibt den Stand der Quelltabelle|
            iv_passed    = xsdbool( mt_header_image = lt_headers )
            iv_detail    = |Quelle { lines( lt_headers ) }, Ziel { lines( mt_header_image ) } Sätze, | &&
                           |{ mv_image_rows } Sätze der Historie gelesen| ) ##NO_TEXT.
    expect( iv_criterion = |{ iv_step }: Before-Images und Löschsätze tragen die Werte vor der Änderung|
            iv_passed    = xsdbool( mv_image_mismatches = 0 )
            iv_detail    = |{ mv_image_mismatches } Abweichungen| ) ##NO_TEXT.
  ENDMETHOD.


  METHOD aborted_run.
    " Änderungen, die im Log liegen, wenn der Lauf abbricht; darunter eine Löschung von Altbestand
    DATA(lv_base_1) = CONV ztdp_demo_hdr-order_id( `BASE000001` ).
    DELETE FROM ztdp_demo_itm WHERE order_id = @lv_base_1.
    DELETE FROM ztdp_demo_hdr WHERE order_id = @lv_base_1.
    UPDATE ztdp_demo_hdr SET order_status = 'C', amount = amount + 5 WHERE order_id = 'BASE000002'.
    UPDATE ztdp_demo_itm SET quantity = quantity + 5 WHERE order_id = 'BASE000002' AND item_no = '000020'.
    INSERT ztdp_demo_hdr FROM @( VALUE #( order_id = 'ABORT00001' customer = 'ABORT' order_date = '20261213'
                                          order_status = 'A' amount = 7 currency = 'EUR' ) ).
    INSERT ztdp_demo_itm FROM @( VALUE #( order_id = 'ABORT00001' item_no = '000010' material = 'M-07'
                                          quantity = 7 unit = 'ST' ) ).
    COMMIT WORK.

    DATA(lv_log_before) = log_rows( c_header ) + log_rows( c_item ).
    SELECT SINGLE last_batch FROM ztdp_ctl WHERE group_id = @c_group INTO @DATA(lv_batch_before).

    " Eine Tabelle ohne generierte Klasse lässt den Lauf abbrechen, nachdem Kopf und Position
    " schon verarbeitet sind. Alles muss zurückgerollt werden.
    INSERT ztdp_tab FROM @( VALUE #( tabname = c_dummy group_id = c_group name_stem = 'DEMO_ZZZ'
                                     tdp_level = zif_tdp_constants=>tdp_level-state keep_dpt = abap_true ) ).
    INSERT ztdp_stat FROM @( VALUE #( tabname = c_dummy status = zif_tdp_constants=>status-active ) ).
    COMMIT WORK.

    DATA(ls_run) = NEW zcl_tdp_transfer( )->run( c_group ).

    DELETE FROM ztdp_tab WHERE tabname = @c_dummy.
    DELETE FROM ztdp_stat WHERE tabname = @c_dummy.
    COMMIT WORK.

    SELECT SINGLE last_batch FROM ztdp_ctl WHERE group_id = @c_group INTO @DATA(lv_batch_after).
    DATA(lv_log_after) = log_rows( c_header ) + log_rows( c_item ).

    expect( iv_criterion = `Abgebrochener Joblauf endet mit Fehler`
            iv_passed    = xsdbool( ls_run-run_result = zif_tdp_constants=>run_result-error )
            iv_detail    = CONV #( ls_run-message_text ) ) ##NO_TEXT.
    expect( iv_criterion = `Abgebrochener Joblauf vergibt keinen Batch`
            iv_passed    = xsdbool( lv_batch_after = lv_batch_before )
            iv_detail    = |Letzter Batch vorher { lv_batch_before }, nachher { lv_batch_after }| ) ##NO_TEXT.
    expect( iv_criterion = `Abgebrochener Joblauf lässt alle Logsätze im Log`
            iv_passed    = xsdbool( lv_log_after = lv_log_before AND lv_log_before > 0 )
            iv_detail    = |Logsätze vorher { lv_log_before }, nachher { lv_log_after }| ) ##NO_TEXT.

    " Der Monitor zeigt den fehlgeschlagenen Lauf, bis wieder einer gelingt
    NEW zcl_tdp_check( )->run( c_group ).
    DATA(lv_light) = check_light( iv_tabname = c_header iv_check_id = zcl_tdp_check=>c_check-run_errors ).
    expect( iv_criterion = `Monitor: fehlgeschlagener Lauf zeigt Gelb`
            iv_passed    = xsdbool( lv_light = zif_tdp_constants=>criticality-yellow )
            iv_detail    = |Prüfung RUN_ERRORS am Kopf: { light_text( lv_light ) }| ) ##NO_TEXT.

    ls_run = NEW zcl_tdp_transfer( )->run( c_group ).
    expect( iv_criterion = `Der nächste Lauf überträgt genau die liegengebliebenen Logsätze`
            iv_passed    = xsdbool( ls_run-run_result = zif_tdp_constants=>run_result-success
                                    AND ls_run-log_rows = lv_log_before )
            iv_detail    = |{ ls_run-log_rows } von { lv_log_before } Logsätzen, Batch { ls_run-batch_no }| ) ##NO_TEXT.

    NEW zcl_tdp_check( )->run( c_group ).
    lv_light = check_light( iv_tabname = c_header iv_check_id = zcl_tdp_check=>c_check-run_errors ).
    expect( iv_criterion = `Monitor: nach dem gelungenen Lauf wieder Grün`
            iv_passed    = xsdbool( lv_light = zif_tdp_constants=>criticality-green )
            iv_detail    = |Prüfung RUN_ERRORS am Kopf: { light_text( lv_light ) }| ) ##NO_TEXT.
  ENDMETHOD.


  METHOD cleanup.
    " Stichzeitpunkt in 15 Tagen: Die Haltefrist von 14 Tagen ist für alle Batches abgelaufen
    DATA(ls_run) = NEW zcl_tdp_cleanup( )->run( iv_group_id = c_group
                                                iv_now      = utclong_add( val  = utclong_current( )
                                                                           days = 15 ) ).
    expect( iv_criterion = `Cleanup-Lauf bereinigt die Historie`
            iv_passed    = xsdbool( ls_run-run_result = zif_tdp_constants=>run_result-success
                                    AND ls_run-his_deleted > 0 )
            iv_detail    = |{ ls_run-his_deleted } Sätze der Historie gelöscht { ls_run-message_text }| ) ##NO_TEXT.

    " Wer noch beim Startstand steht, darf die Historie nicht mehr lesen, die DPT aber schon
    DATA(lo_window) = NEW zcl_tdp_window( ).
    TRY.
        lo_window->for_history( iv_tabname = c_header iv_from = mv_init_header ).
        expect( iv_criterion = `Nach dem Cleanup wird ein alter Stand für die Historie abgelehnt`
                iv_passed    = abap_false
                iv_detail    = `Das Lesefenster wurde geliefert` ) ##NO_TEXT.
      CATCH zcx_tdp INTO DATA(lx_window).
        expect( iv_criterion = `Nach dem Cleanup wird ein alter Stand für die Historie abgelehnt`
                iv_passed    = abap_true
                iv_detail    = lx_window->get_text( ) ) ##NO_TEXT.
    ENDTRY.
    TRY.
        lo_window->for_state( iv_tabname = c_header iv_from = mv_init_header ).
        expect( iv_criterion = `Derselbe alte Stand bleibt über die Delta-Pointer-Tabelle lesbar`
                iv_passed    = abap_true ) ##NO_TEXT.
      CATCH zcx_tdp INTO lx_window.
        expect( iv_criterion = `Derselbe alte Stand bleibt über die Delta-Pointer-Tabelle lesbar`
                iv_passed    = abap_false
                iv_detail    = lx_window->get_text( ) ) ##NO_TEXT.
    ENDTRY.
  ENDMETHOD.


  METHOD small_changes.
    UPDATE ztdp_demo_hdr SET order_status = 'D', amount = amount + 1 WHERE order_id = 'BASE000003'.
    DELETE FROM ztdp_demo_itm WHERE order_id = 'BASE000004' AND item_no = '000020'.
    INSERT ztdp_demo_hdr FROM @( VALUE #( order_id = 'AFTERCLEAN' customer = 'CLEAN' order_date = '20261213'
                                          order_status = 'A' amount = 9 currency = 'EUR' ) ).
    INSERT ztdp_demo_itm FROM @( VALUE #( order_id = 'AFTERCLEAN' item_no = '000010' material = 'M-08'
                                          quantity = 9 unit = 'ST' ) ).
    COMMIT WORK.
  ENDMETHOD.


  METHOD monitor_lights.
    " Rückstand: Schwellwert 5 Logsätze, vier Änderungen am Kopf ergeben in Stufe 3 acht Logsätze
    UPDATE ztdp_tab SET thr_backlog = 5 WHERE tabname = @c_header.
    DO 4 TIMES.
      DATA(lv_shared) = zcl_tdp_demo_worker=>shared_order_id( sy-index - 1 ).
      UPDATE ztdp_demo_hdr SET amount = amount + 1 WHERE order_id = @lv_shared.
    ENDDO.
    COMMIT WORK.

    NEW zcl_tdp_check( )->run( c_group ).
    DATA(lv_light) = check_light( iv_tabname = c_header iv_check_id = zcl_tdp_check=>c_check-backlog ).
    expect( iv_criterion = `Monitor: Rückstand über dem Schwellwert zeigt Gelb`
            iv_passed    = xsdbool( lv_light = zif_tdp_constants=>criticality-yellow )
            iv_detail    = |Prüfung BACKLOG am Kopf: { light_text( lv_light ) }| ) ##NO_TEXT.
    SELECT SINGLE Criticality FROM zr_tdp_montable WHERE TableName = @c_header INTO @DATA(lv_table_light).
    expect( iv_criterion = `Monitor: die Ampel der Tabelle ist dabei nicht grün`
            iv_passed    = xsdbool( lv_table_light <> zif_tdp_constants=>criticality-green )
            iv_detail    = |Ampel Kopf: { light_text( lv_table_light ) }| ) ##NO_TEXT.

    UPDATE ztdp_tab SET thr_backlog = 1000000 WHERE tabname = @c_header.
    COMMIT WORK.
    drain( ).
    consume( ).

    " Verlust der Trigger an der Position
    DATA(lo_config) = NEW zcl_tdp_config( ).
    DATA(lo_activator) = NEW zcl_tdp_activator( ).
    zcl_tdp_db_factory=>get_db( )->drop_triggers( lo_activator->build_trigger_spec( lo_config->get_table( c_item ) ) ).

    " Diese Änderung erfasst niemand mehr
    UPDATE ztdp_demo_itm SET quantity = quantity + 100 WHERE order_id = 'BASE000005' AND item_no = '000010'.
    COMMIT WORK.

    NEW zcl_tdp_check( )->run( c_group ).
    lv_light = check_light( iv_tabname = c_item iv_check_id = zcl_tdp_check=>c_check-trigger ).
    SELECT SINGLE Status, Criticality FROM zr_tdp_montable WHERE TableName = @c_item INTO @DATA(ls_item).
    expect( iv_criterion = `Monitor: fehlende Trigger zeigen Rot`
            iv_passed    = xsdbool( lv_light = zif_tdp_constants=>criticality-red
                                    AND ls_item-Criticality = zif_tdp_constants=>criticality-red )
            iv_detail    = |Prüfung TRIGGER: { light_text( lv_light ) }, Ampel Position: { light_text( ls_item-Criticality ) }| ) ##NO_TEXT.
    expect( iv_criterion = `Monitor: die Tabelle steht auf dem Status Lücke`
            iv_passed    = xsdbool( ls_item-Status = zif_tdp_constants=>status-gap )
            iv_detail    = |Status { ls_item-Status }| ) ##NO_TEXT.
    TRY.
        NEW zcl_tdp_window( )->for_state( iv_tabname = c_item iv_from = mv_from_item_state ).
        expect( iv_criterion = `Mit Lücke wird das Lesen abgelehnt`
                iv_passed    = abap_false ) ##NO_TEXT.
      CATCH zcx_tdp INTO DATA(lx_gap).
        expect( iv_criterion = `Mit Lücke wird das Lesen abgelehnt`
                iv_passed    = abap_true
                iv_detail    = lx_gap->get_text( ) ) ##NO_TEXT.
    ENDTRY.

    " Neuinitialisierung: aktivieren, Startstand merken, Quelltabelle vollständig lesen
    lo_activator->activate( c_item ).
    COMMIT WORK.
    SELECT SINGLE init_batch FROM ztdp_stat WHERE tabname = @c_item INTO @mv_from_item_state.
    mt_item_state = source_items( ).

    NEW zcl_tdp_check( )->run( c_group ).
    lv_light = check_light( iv_tabname = c_item iv_check_id = zcl_tdp_check=>c_check-trigger ).
    SELECT SINGLE Status, Criticality FROM zr_tdp_montable WHERE TableName = @c_item INTO @ls_item.
    expect( iv_criterion = `Monitor: nach der Neuinitialisierung sind die Trigger wieder grün und die Tabelle aktiv`
            iv_passed    = xsdbool( lv_light = zif_tdp_constants=>criticality-green
                                    AND ls_item-Status = zif_tdp_constants=>status-active )
            iv_detail    = |Prüfung TRIGGER: { light_text( lv_light ) }, Status { ls_item-Status }, | &&
                           |Ampel Position: { light_text( ls_item-Criticality ) }| ) ##NO_TEXT.

    " Eine Änderung nach der Neuinitialisierung wird wieder erfasst
    UPDATE ztdp_demo_itm SET quantity = quantity + 1 WHERE order_id = 'BASE000005' AND item_no = '000020'.
    COMMIT WORK.
  ENDMETHOD.


  METHOD source_headers.
    " Der Vergleich braucht den ganzen Inhalt der Demo-Tabelle; sie wird bewusst vollständig gelesen.
    SELECT order_id, customer, order_date, order_status, amount, currency, note, changed_at
      FROM ztdp_demo_hdr
      INTO CORRESPONDING FIELDS OF TABLE @rt_headers.   "#EC CI_NOWHERE
  ENDMETHOD.


  METHOD source_items.
    " Der Vergleich braucht den ganzen Inhalt der Demo-Tabelle; sie wird bewusst vollständig gelesen.
    SELECT order_id, item_no, material, quantity, unit, item_text
      FROM ztdp_demo_itm
      INTO CORRESPONDING FIELDS OF TABLE @rt_items.     "#EC CI_NOWHERE
  ENDMETHOD.


  METHOD read_view.
    FIELD-SYMBOLS <lt_rows> TYPE STANDARD TABLE.

    CREATE DATA rr_rows TYPE STANDARD TABLE OF (iv_view) WITH EMPTY KEY.
    ASSIGN rr_rows->* TO <lt_rows>.
    IF is_window-batch_to <= is_window-batch_from.
      RETURN.
    ENDIF.

    DATA(lv_source) = |{ iv_view }( p_from = { is_window-batch_from }, p_to = { is_window-batch_to } )|.
    SELECT * FROM (lv_source)
      ORDER BY (iv_order_by)
      INTO TABLE @<lt_rows>.
  ENDMETHOD.


  METHOD apply_header_state.
    FIELD-SYMBOLS <lt_rows> TYPE STANDARD TABLE.
    DATA ls_header TYPE ztdp_demo_hdr.

    ASSIGN ir_rows->* TO <lt_rows>.
    LOOP AT <lt_rows> ASSIGNING FIELD-SYMBOL(<ls_row>).
      ASSIGN COMPONENT 'TDP_RECORDMODE' OF STRUCTURE <ls_row> TO FIELD-SYMBOL(<lv_mode>).
      CLEAR ls_header.
      MOVE-CORRESPONDING <ls_row> TO ls_header.

      " N und C als Upsert mit den Werten aus der View, D als Löschen
      IF <lv_mode> = zif_tdp_constants=>recordmode-deleted.
        DELETE TABLE mt_header_state WITH TABLE KEY order_id = ls_header-order_id.
      ELSE.
        INSERT ls_header INTO TABLE mt_header_state.
        IF sy-subrc <> 0.
          MODIFY TABLE mt_header_state FROM ls_header.
        ENDIF.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD apply_item_state.
    FIELD-SYMBOLS <lt_rows> TYPE STANDARD TABLE.
    DATA ls_item TYPE ztdp_demo_itm.

    ASSIGN ir_rows->* TO <lt_rows>.
    LOOP AT <lt_rows> ASSIGNING FIELD-SYMBOL(<ls_row>).
      ASSIGN COMPONENT 'TDP_RECORDMODE' OF STRUCTURE <ls_row> TO FIELD-SYMBOL(<lv_mode>).
      CLEAR ls_item.
      MOVE-CORRESPONDING <ls_row> TO ls_item.

      IF <lv_mode> = zif_tdp_constants=>recordmode-deleted.
        DELETE TABLE mt_item_state WITH TABLE KEY order_id = ls_item-order_id item_no = ls_item-item_no.
      ELSE.
        INSERT ls_item INTO TABLE mt_item_state.
        IF sy-subrc <> 0.
          MODIFY TABLE mt_item_state FROM ls_item.
        ENDIF.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD apply_header_image.
    FIELD-SYMBOLS <lt_rows> TYPE STANDARD TABLE.
    DATA ls_header TYPE ztdp_demo_hdr.

    ASSIGN ir_rows->* TO <lt_rows>.
    LOOP AT <lt_rows> ASSIGNING FIELD-SYMBOL(<ls_row>).
      ASSIGN COMPONENT 'TDP_RECORDMODE' OF STRUCTURE <ls_row> TO FIELD-SYMBOL(<lv_mode>).
      CLEAR ls_header.
      MOVE-CORRESPONDING <ls_row> TO ls_header.
      mv_image_rows += 1.

      CASE <lv_mode>.
        WHEN zif_tdp_constants=>recordmode-created OR zif_tdp_constants=>recordmode-after_image.
          " Die Werte kommen aus der Historie, nicht aus der Quelltabelle
          INSERT ls_header INTO TABLE mt_header_image.
          IF sy-subrc <> 0.
            MODIFY TABLE mt_header_image FROM ls_header.
          ENDIF.

        WHEN zif_tdp_constants=>recordmode-before_image OR zif_tdp_constants=>recordmode-deleted.
          " Beide tragen die Werte vor der Änderung: Sie müssen dem nachgespielten Stand gleichen.
          " Stimmt die Reihenfolge je Schlüssel nicht, fällt es hier auf.
          DATA(ls_current) = VALUE #( mt_header_image[ order_id = ls_header-order_id ] OPTIONAL ).
          IF ls_current <> ls_header.
            mv_image_mismatches += 1.
          ENDIF.
          IF <lv_mode> = zif_tdp_constants=>recordmode-deleted.
            DELETE TABLE mt_header_image WITH TABLE KEY order_id = ls_header-order_id.
          ENDIF.
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.


  METHOD log_rows.
    DATA(lo_config) = NEW zcl_tdp_config( ).
    DATA(ls_table) = lo_config->get_table( iv_tabname ).
    DATA(ls_names) = lo_config->get_naming( )->get_names( ls_table-name_stem ).
    rv_rows = zcl_tdp_db_factory=>get_statistics( ls_names-amdp_class )->get_counters( )-log_rows.
  ENDMETHOD.


  METHOD check_light.
    SELECT SINGLE Criticality FROM zc_tdp_moncheck
      WHERE TableName = @iv_tabname
        AND CheckId   = @iv_check_id
      INTO @rv_light.
  ENDMETHOD.


  METHOD light_text.
    rv_text = SWITCH #( iv_light
                        WHEN zif_tdp_constants=>criticality-green  THEN `Grün`
                        WHEN zif_tdp_constants=>criticality-yellow THEN `Gelb`
                        WHEN zif_tdp_constants=>criticality-red    THEN `Rot`
                        ELSE `kein Ergebnis` ) ##NO_TEXT.
  ENDMETHOD.

ENDCLASS.

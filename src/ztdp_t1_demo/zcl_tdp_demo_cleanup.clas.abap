"! Führt den Cleanup der Gruppe DEMO vor. Vorher ZCL_TDP_DEMO_GEN ausführen.
"! In ADT mit F9 ausführen.
"! <ul>
"! <li>Cleanup zum aktuellen Zeitpunkt: nichts ist abgelaufen</li>
"! <li>Cleanup mit einem Stichzeitpunkt in 15 Tagen: Die Historie der Einteilungen
"! (Haltefrist 14 Tage) ist dann abgelaufen und wird gelöscht</li>
"! <li>Danach lehnt die Prüfung des Lesefensters einen alten Stand für den Verlauf ab,
"! über die Delta-Pointer-Tabelle bleibt er lesbar</li>
"! </ul>
"! Nach diesem Lauf ist die Historie der Demo-Tabelle leer.
CLASS zcl_tdp_demo_cleanup DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    "! Gruppe der Demo-Tabellen
    CONSTANTS c_group TYPE ztdp_group VALUE 'DEMO'.
    "! Quelltabelle der Einteilungen, deren Historie der Cleanup löscht
    CONSTANTS c_schedule TYPE ztdp_tabname VALUE 'ZTDP_DEMO_SCH'.

    "! Ausgabe des laufenden Klassenlaufs
    DATA mo_out TYPE REF TO if_oo_adt_classrun_out.

    "! Führt den Cleanup der Gruppe aus und gibt das Ergebnis und die Zähler je Tabelle aus
    "! @parameter iv_step | Überschrift des Schritts in der Ausgabe
    "! @parameter iv_now  | Stichzeitpunkt, gegen den die Haltefristen gerechnet werden; leer heißt jetzt
    METHODS cleanup
      IMPORTING
        iv_step TYPE string
        iv_now  TYPE utclong OPTIONAL.

    "! Gibt das Lesefenster der Einteilungen ab einem Stand aus oder die Meldung, mit der es abgelehnt wird
    "! @parameter iv_from    | Stand des Abnehmers: der Batch, bis zu dem er schon gelesen hat
    "! @parameter iv_history | abap_true: Lesefenster für den Verlauf; abap_false: für den Stand
    METHODS show_window
      IMPORTING
        iv_from    TYPE ztdp_batchno
        iv_history TYPE abap_bool.

ENDCLASS.


CLASS zcl_tdp_demo_cleanup IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    mo_out = out.

    SELECT SINGLE init_batch, min_batch FROM ztdp_stat
      WHERE tabname = @c_schedule
      INTO @DATA(ls_before).
    out->write( |{ c_schedule }: aktiviert bei Batch { ls_before-init_batch }, ältester lesbarer Batch { ls_before-min_batch }.| ) ##NO_TEXT.
    show_window( iv_from = ls_before-init_batch iv_history = abap_true ).

    cleanup( `Cleanup zum aktuellen Zeitpunkt` ) ##NO_TEXT.
    cleanup( iv_step = `Cleanup mit Stichzeitpunkt in 15 Tagen` ##NO_TEXT
             iv_now  = utclong_add( val  = utclong_current( )
                                    days = 15 ) ).

    SELECT SINGLE min_batch FROM ztdp_stat
      WHERE tabname = @c_schedule
      INTO @DATA(lv_min_batch).
    out->write( |{ c_schedule }: ältester lesbarer Batch jetzt { lv_min_batch }.| ) ##NO_TEXT.

    " Derselbe Stand wie vorher: Verlauf nicht mehr lesbar, Stand über die Delta-Pointer-Tabelle schon
    show_window( iv_from = ls_before-init_batch iv_history = abap_true ).
    show_window( iv_from = ls_before-init_batch iv_history = abap_false ).
  ENDMETHOD.


  METHOD cleanup.
    DATA(ls_run) = NEW zcl_tdp_cleanup( )->run( iv_group_id = c_group
                                                iv_now      = iv_now ).

    mo_out->write( iv_step ).
    mo_out->write( |  Ergebnis { ls_run-run_result }, Historie gelöscht { ls_run-his_deleted }, | &&
                   |gelöschte Schlüssel entfernt { ls_run-dpt_deleted }, Verwaltungsdaten { ls_run-admin_deleted } { ls_run-message_text }| ) ##NO_TEXT.

    SELECT tabname, his_rows, dpt_rows, deleted_rows
      FROM ztdp_run_t
      WHERE run_id = @ls_run-run_id
      ORDER BY tabname
      INTO TABLE @DATA(lt_counters).
    mo_out->write( lt_counters ).
  ENDMETHOD.


  METHOD show_window.
    DATA(lv_kind) = COND string( WHEN iv_history = abap_true THEN `Verlauf` ELSE `Stand` ) ##NO_TEXT.
    TRY.
        DATA(lo_window) = NEW zcl_tdp_window( ).
        DATA(ls_window) = COND #( WHEN iv_history = abap_true
                                  THEN lo_window->for_history( iv_tabname = c_schedule iv_from = iv_from )
                                  ELSE lo_window->for_state( iv_tabname = c_schedule iv_from = iv_from ) ).
        mo_out->write( |  Lesefenster { lv_kind } ab Stand { iv_from }: Batch größer { ls_window-batch_from } bis { ls_window-batch_to }| ) ##NO_TEXT.
      CATCH zcx_tdp INTO DATA(lx_tdp).
        mo_out->write( |  Lesefenster { lv_kind } ab Stand { iv_from } abgelehnt: { lx_tdp->get_text( ) }| ) ##NO_TEXT.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

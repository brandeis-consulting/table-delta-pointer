"! Führt den Prüflauf der Gruppe DEMO vor. Vorher ZCL_TDP_DEMO_GEN ausführen.
"! In ADT mit F9 ausführen. Der Lauf ist wiederholbar.
"! <ul>
"! <li>Prüflauf im Normalzustand: alle Ampeln grün, Zähler in ZTDP_STAT</li>
"! <li>Die Trigger der Einteilungen werden entfernt, wie es nach einer Tabellenkonvertierung
"! oder Systemkopie vorkommt</li>
"! <li>Der nächste Prüflauf erkennt das und setzt die Tabelle auf den Status Lücke;
"! das Lesefenster wird abgelehnt, die Übertragung lässt die Tabelle aus</li>
"! <li>Die erneute Aktivierung initialisiert neu; danach ist wieder alles grün</li>
"! </ul>
CLASS zcl_tdp_demo_check DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    "! Gruppe der Demo-Tabellen
    CONSTANTS c_group TYPE ztdp_group VALUE 'DEMO'.
    "! Quelltabelle der Einteilungen, an der der Verlust der Trigger gezeigt wird
    CONSTANTS c_schedule TYPE ztdp_tabname VALUE 'ZTDP_DEMO_SCH'.

    "! Ausgabe des laufenden Klassenlaufs
    DATA mo_out TYPE REF TO if_oo_adt_classrun_out.

    "! Führt den Prüflauf der Gruppe aus und gibt Ergebnis, Status und Zähler je Tabelle sowie alle
    "! Prüfergebnisse aus, die nicht grün sind
    "! @parameter iv_step | Überschrift des Schritts in der Ausgabe
    METHODS check
      IMPORTING
        iv_step TYPE string.

    "! Führt den Übertragungsjob der Gruppe einmal aus und gibt Ergebnis, Batch und die Logsätze
    "! je Tabelle aus
    "! @parameter iv_step | Überschrift des Schritts in der Ausgabe
    METHODS transfer
      IMPORTING
        iv_step TYPE string.

    "! Gibt das Lesefenster für den Verlauf der Einteilungen ab dem Stand der Initialisierung aus
    "! oder die Meldung, mit der es abgelehnt wird
    METHODS show_window.

ENDCLASS.


CLASS zcl_tdp_demo_check IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    mo_out = out.

    TRY.
        " Eine Übertragung vorab, damit der Zeitpunkt der letzten Übertragung aktuell ist
        transfer( `Übertragung vorab` ) ##NO_TEXT.
        check( `Prüflauf im Normalzustand` ) ##NO_TEXT.
        show_window( ).

        " Trigger der Einteilungen entfernen, ohne den Status zu ändern
        DATA(lo_activator) = NEW zcl_tdp_activator( ).
        zcl_tdp_db_factory=>get_db( )->drop_triggers(
          lo_activator->build_trigger_spec( NEW zcl_tdp_config( )->get_table( c_schedule ) ) ).
        out->write( |Trigger von { c_schedule } entfernt.| ) ##NO_TEXT.

        " Diese Änderung erfasst niemand mehr
        UPDATE ztdp_demo_sch SET confirmed = @abap_false WHERE order_id = '2001'.
        UPDATE ztdp_demo_hdr SET order_status = 'C' WHERE order_id = '2001'.
        COMMIT WORK.

        check( `Prüflauf nach dem Verlust der Trigger` ) ##NO_TEXT.
        show_window( ).
        transfer( `Übertragung: Die Tabelle mit Lücke bleibt außen vor` ) ##NO_TEXT.

        lo_activator->activate( c_schedule ).
        COMMIT WORK.
        out->write( |{ c_schedule } neu initialisiert.| ) ##NO_TEXT.
        check( `Prüflauf nach der Neuinitialisierung` ) ##NO_TEXT.
        show_window( ).

      CATCH zcx_tdp INTO DATA(lx_tdp).
        ROLLBACK WORK.
        out->write( |Fehler: { lx_tdp->get_text( ) }| ) ##NO_TEXT.
    ENDTRY.
  ENDMETHOD.


  METHOD check.
    DATA(ls_run) = NEW zcl_tdp_check( )->run( c_group ).

    mo_out->write( iv_step ).
    mo_out->write( |  Ergebnis { ls_run-run_result }, Tabellen geprüft { ls_run-tables_checked }, | &&
                   |gelb { ls_run-tables_yellow }, rot { ls_run-tables_red } { ls_run-message_text }| ) ##NO_TEXT.

    SELECT s~tabname, s~status, s~criticality, s~log_rows, s~dpt_rows, s~dpt_deleted, s~his_rows
      FROM ztdp_stat AS s
      INNER JOIN ztdp_tab AS t ON t~tabname = s~tabname
      WHERE t~group_id = @c_group
      ORDER BY s~tabname
      INTO TABLE @DATA(lt_status).
    mo_out->write( lt_status ).

    " Nur was nicht grün ist
    SELECT c~tabname, c~check_id, c~criticality, c~message_text
      FROM ztdp_chk AS c
      INNER JOIN ztdp_tab AS t ON t~tabname = c~tabname
      WHERE t~group_id    = @c_group
        AND c~criticality <> @zif_tdp_constants=>criticality-green
      ORDER BY c~tabname, c~check_id
      INTO TABLE @DATA(lt_findings).
    IF lt_findings IS NOT INITIAL.
      mo_out->write( lt_findings ).
    ENDIF.
  ENDMETHOD.


  METHOD transfer.
    DATA(ls_run) = NEW zcl_tdp_transfer( )->run( c_group ).

    mo_out->write( iv_step ).
    mo_out->write( |  Ergebnis { ls_run-run_result }, Batch { ls_run-batch_no }, Logsätze { ls_run-log_rows } { ls_run-message_text }| ) ##NO_TEXT.

    SELECT tabname, log_rows FROM ztdp_run_t
      WHERE run_id = @ls_run-run_id
      ORDER BY tabname
      INTO TABLE @DATA(lt_counters).
    IF lt_counters IS NOT INITIAL.
      mo_out->write( lt_counters ).
    ENDIF.
  ENDMETHOD.


  METHOD show_window.
    SELECT SINGLE init_batch FROM ztdp_stat
      WHERE tabname = @c_schedule
      INTO @DATA(lv_from).
    TRY.
        DATA(ls_window) = NEW zcl_tdp_window( )->for_history( iv_tabname = c_schedule
                                                              iv_from    = lv_from ).
        mo_out->write( |  Lesefenster Verlauf ab Stand { lv_from }: Batch größer { ls_window-batch_from } bis { ls_window-batch_to }| ) ##NO_TEXT.
      CATCH zcx_tdp INTO DATA(lx_tdp).
        mo_out->write( |  Lesefenster Verlauf ab Stand { lv_from } abgelehnt: { lx_tdp->get_text( ) }| ) ##NO_TEXT.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

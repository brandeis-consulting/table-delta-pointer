"! Durchstich für den Generator auf den drei Demo-Tabellen.
"! In ADT mit F9 ausführen. Der Lauf ist wiederholbar.
"! <ul>
"! <li>schlägt die Feldeinstellungen aus dem Dictionary vor und speichert sie</li>
"! <li>generiert Logtabelle, Delta-Pointer-Tabelle, Übertragungsklasse und Delta-View,
"! zuerst für die neue Tabelle ZTDP_DEMO_SCH, dann für Kopf und Position</li>
"! <li>aktiviert die Trigger, ändert Demo-Daten und überträgt das Log</li>
"! </ul>
"! Scheitert das Generieren für eine Tabelle, bleiben die folgenden unberührt.
CLASS zcl_tdp_demo_gen DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    "! Liste von Quelltabellen
    TYPES ty_tabnames TYPE STANDARD TABLE OF ztdp_tabname WITH EMPTY KEY.

    "! Gruppe der Demo-Tabellen
    CONSTANTS c_group TYPE ztdp_group VALUE 'DEMO'.
    "! Quelltabelle der Auftragsköpfe (Stufe 1 Stand)
    CONSTANTS c_header TYPE ztdp_tabname VALUE 'ZTDP_DEMO_HDR'.
    "! Quelltabelle der Auftragspositionen (Stufe 1 Stand)
    CONSTANTS c_item TYPE ztdp_tabname VALUE 'ZTDP_DEMO_ITM'.
    "! Quelltabelle der Einteilungen (Stufe 2 Verlauf, Haltefrist der Historie 14 Tage)
    CONSTANTS c_schedule TYPE ztdp_tabname VALUE 'ZTDP_DEMO_SCH'.

    "! Ausgabe des laufenden Klassenlaufs
    DATA mo_out TYPE REF TO if_oo_adt_classrun_out.
    "! Demo-Tabellen in der Reihenfolge, in der sie eingestellt, generiert und aktiviert werden
    DATA mt_tables TYPE ty_tabnames.

    "! Schreibt die Einstellungen der Demo und schreibt sie fest: globale Einstellungen, Präfix ZTDP_,
    "! Gruppe DEMO, Tabelleneinstellungen und die aus dem Dictionary vorgeschlagenen Feldeinstellungen.
    "! Vorhandene Einträge mit denselben Schlüsseln werden überschrieben.
    "! @raising zcx_tdp | Konfiguration nicht lesbar oder kein Vorschlag für Namensstamm oder Felder möglich
    METHODS setup_settings
      RAISING
        zcx_tdp.

    "! Deaktiviert die Tabelle, falls nötig, und generiert ihre Objekte
    "! @parameter iv_tabname | Quelltabelle
    "! @raising zcx_tdp | Deaktivieren oder Generieren ist gescheitert
    METHODS regenerate
      IMPORTING
        iv_tabname TYPE ztdp_tabname
      RAISING
        zcx_tdp.

    "! Überträgt das Log und zeigt die Zähler je Tabelle
    "! @parameter iv_step | Überschrift des Schritts in der Ausgabe
    "! @raising zcx_tdp | Der Übertragungsjob der Gruppe endete nicht erfolgreich (Meldung 011)
    METHODS transfer
      IMPORTING
        iv_step TYPE string
      RAISING
        zcx_tdp.

ENDCLASS.


CLASS zcl_tdp_demo_gen IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    mo_out = out.
    " Die neue Tabelle zuerst: ein Fehler dort lässt Kopf und Position unberührt
    mt_tables = VALUE #( ( c_schedule ) ( c_header ) ( c_item ) ).

    TRY.
        setup_settings( ).

        LOOP AT mt_tables INTO DATA(lv_tabname).
          regenerate( lv_tabname ).
        ENDLOOP.

        DATA(lo_activator) = NEW zcl_tdp_activator( ).
        LOOP AT mt_tables INTO lv_tabname.
          lo_activator->activate( lv_tabname ).
        ENDLOOP.
        COMMIT WORK.
        out->write( `Trigger angelegt, alle drei Tabellen sind aktiv.` ) ##NO_TEXT.

        " Altbestand entfernen und sein Log übertragen, damit der Lauf wiederholbar ist.
        " Die Demo-Tabellen werden bewusst vollständig geleert.
        DELETE FROM ztdp_demo_sch.                      "#EC CI_NOWHERE
        DELETE FROM ztdp_demo_itm.                      "#EC CI_NOWHERE
        DELETE FROM ztdp_demo_hdr.                      "#EC CI_NOWHERE
        COMMIT WORK.
        transfer( `Vorlauf: Altbestand entfernt` ) ##NO_TEXT.

        " Schritt 1: Auftrag mit einer Position und zwei Einteilungen
        INSERT ztdp_demo_hdr FROM @( VALUE #(
          order_id = '2001' customer = 'K100' order_date = '20261213' order_status = 'A' amount = '100.00' currency = 'EUR' ) ).
        INSERT ztdp_demo_itm FROM @( VALUE #(
          order_id = '2001' item_no = '000010' material = 'M-01' quantity = 10 unit = 'ST' ) ).
        INSERT ztdp_demo_sch FROM TABLE @( VALUE #(
          order_id = '2001' item_no = '000010' unit = 'ST'
          ( sched_no = '0001' delivery_date = '20270111' quantity = 6 )
          ( sched_no = '0002' delivery_date = '20270118' quantity = 4 ) ) ).
        COMMIT WORK.
        transfer( `Schritt 1: Auftrag 2001 mit einer Position und zwei Einteilungen angelegt` ) ##NO_TEXT.

        " Schritt 2: Einteilung 1 ändern, Einteilung 2 löschen, Einteilung 3 anlegen, Kopf ändern
        UPDATE ztdp_demo_sch SET confirmed = @abap_true
          WHERE order_id = '2001' AND item_no = '000010' AND sched_no = '0001'.
        DELETE FROM ztdp_demo_sch
          WHERE order_id = '2001' AND item_no = '000010' AND sched_no = '0002'.
        INSERT ztdp_demo_sch FROM @( VALUE #(
          order_id = '2001' item_no = '000010' sched_no = '0003' delivery_date = '20270125' quantity = 4 unit = 'ST' ) ).
        UPDATE ztdp_demo_hdr SET order_status = 'B' WHERE order_id = '2001'.
        COMMIT WORK.
        transfer( `Schritt 2: Einteilung 1 geändert, 2 gelöscht, 3 angelegt, Kopf geändert` ) ##NO_TEXT.

      CATCH zcx_tdp INTO DATA(lx_tdp).
        ROLLBACK WORK.
        out->write( |Fehler: { lx_tdp->get_text( ) }| ) ##NO_TEXT.
        LOOP AT lx_tdp->details INTO DATA(lv_detail).
          out->write( |  { lv_detail }| ).
        ENDLOOP.
    ENDTRY.
  ENDMETHOD.


  METHOD setup_settings.
    DATA lt_field_rows TYPE STANDARD TABLE OF ztdp_fld WITH EMPTY KEY.

    DATA(ls_global) = VALUE ztdp_global( settings_id     = zif_tdp_constants=>settings_id
                                         retention_run   = 90
                                         cleanup_int_min = 1440
                                         check_int_min   = 60
                                         prefix_log      = zcl_tdp_naming=>c_default_prefixes-log
                                         prefix_dpt      = zcl_tdp_naming=>c_default_prefixes-dpt
                                         prefix_his      = zcl_tdp_naming=>c_default_prefixes-his
                                         gen_package     = 'ZTDP_T2_GEN' ).
    MODIFY ztdp_global FROM @ls_global.

    " Das eigene Präfix wird für den Namensstamm entfernt: ZTDP_DEMO_SCH wird zu DEMO_SCH
    DATA(ls_prefix) = VALUE ztdp_pfx( prefix = 'ZTDP_' description = 'Demo-Tabellen des Table Delta Pointer' ) ##NO_TEXT.
    MODIFY ztdp_pfx FROM @ls_prefix.

    DATA(ls_group) = VALUE ztdp_grp( group_id     = c_group
                                     description  = 'Demo: Auftragskopf, Position und Einteilung'
                                     interval_min = 5
                                     max_log_rows = 1000000
                                     active       = abap_true ) ##NO_TEXT.
    MODIFY ztdp_grp FROM @ls_group.

    DATA(lo_naming) = NEW zcl_tdp_config( )->get_naming( ).
    DATA(lo_dictionary) = zcl_tdp_db_factory=>get_dictionary( ).

    LOOP AT mt_tables INTO DATA(lv_tabname).
      DATA(ls_table) = VALUE ztdp_tab( tabname       = lv_tabname
                                       group_id      = c_group
                                       name_stem     = lo_naming->propose_stem( lv_tabname )
                                       tdp_level     = zif_tdp_constants=>tdp_level-state
                                       keep_dpt      = abap_true
                                       retention_del = 90
                                       trigger_type  = zif_tdp_constants=>trigger_type-row
                                       error_mode    = zif_tdp_constants=>error_mode-abort
                                       thr_backlog   = 1000000
                                       thr_log_age   = 30 ).
      " Die Einteilungen führen zusätzlich den Verlauf (Stufe 2) mit 14 Tagen Haltefrist
      IF lv_tabname = c_schedule.
        ls_table-tdp_level     = zif_tdp_constants=>tdp_level-history.
        ls_table-retention_his = 14.
      ENDIF.
      MODIFY ztdp_tab FROM @ls_table.

      " Feldeinstellungen so, wie sie die Pflege beim Anlegen einer Tabelle vorschlägt
      DATA(lt_fields) = lo_dictionary->propose_field_settings( lv_tabname ).
      lt_field_rows = CORRESPONDING #( lt_fields ).
      DELETE FROM ztdp_fld WHERE tabname = @lv_tabname.
      INSERT ztdp_fld FROM TABLE @lt_field_rows.
      mo_out->write( |{ lv_tabname }: Stufe { ls_table-tdp_level }, Namensstamm { ls_table-name_stem }, | &&
                     |{ lines( lt_fields ) } Felder vorgeschlagen.| ) ##NO_TEXT.
    ENDLOOP.

    COMMIT WORK.
  ENDMETHOD.


  METHOD regenerate.
    " Generieren ist nur ohne Trigger zulässig; in den Status Aktiv und Lücke zuerst deaktivieren
    SELECT SINGLE status FROM ztdp_stat
      WHERE tabname = @iv_tabname
      INTO @DATA(lv_status).
    IF lv_status = zif_tdp_constants=>status-active OR lv_status = zif_tdp_constants=>status-gap.
      NEW zcl_tdp_activator( )->deactivate( iv_tabname ).
      COMMIT WORK.
    ENDIF.

    DATA(ls_result) = NEW zcl_tdp_generation( )->generate( iv_tabname ).

    mo_out->write( |{ iv_tabname }: Objekte generiert, Transportauftrag { ls_result-transport }.| ) ##NO_TEXT.
    LOOP AT ls_result-messages INTO DATA(lv_message).
      mo_out->write( |  { lv_message }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD transfer.
    DATA(ls_run) = NEW zcl_tdp_transfer( )->run( c_group ).

    mo_out->write( iv_step ).
    mo_out->write( |  Übertragung: Ergebnis { ls_run-run_result }, Batch { ls_run-batch_no }, Logsätze { ls_run-log_rows } { ls_run-message_text }| ) ##NO_TEXT.
    IF ls_run-run_result <> zif_tdp_constants=>run_result-success.
      RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno = '011'
                                              iv_v1    = c_group
                                              iv_text  = ls_run-message_text ).
    ENDIF.

    SELECT tabname, log_rows, dpt_rows, his_rows, cnt_n, cnt_c, cnt_d
      FROM ztdp_run_t
      WHERE run_id = @ls_run-run_id
      ORDER BY tabname
      INTO TABLE @DATA(lt_counters).
    mo_out->write( lt_counters ).
  ENDMETHOD.

ENDCLASS.

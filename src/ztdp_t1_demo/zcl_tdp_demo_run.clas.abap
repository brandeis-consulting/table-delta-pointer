"! Durchstich für Stufe 1 auf den Demo-Tabellen ZTDP_DEMO_HDR und ZTDP_DEMO_ITM.
"! In ADT mit F9 ausführen. Der Lauf ist wiederholbar.
"! Voraussetzung: ZCL_TDP_DEMO_GEN ist einmal gelaufen. Diese Klasse generiert nichts; sie braucht die
"! generierten Objekte der beiden Tabellen, darunter die Delta-Views ZTDP_D1_DEMO_HDR und ZTDP_D1_DEMO_ITM.
"! <ul>
"! <li>schreibt die Einstellungen der Gruppe DEMO</li>
"! <li>legt Sequenz und Trigger auf den beiden Demo-Tabellen an</li>
"! <li>ändert Demo-Daten, überträgt das Log und zeigt das Delta</li>
"! </ul>
CLASS zcl_tdp_demo_run DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    "! Gruppe der Demo-Tabellen
    CONSTANTS c_group TYPE ztdp_group VALUE 'DEMO'.
    "! Quelltabelle der Auftragsköpfe
    CONSTANTS c_header TYPE ztdp_tabname VALUE 'ZTDP_DEMO_HDR'.
    "! Quelltabelle der Auftragspositionen
    CONSTANTS c_item TYPE ztdp_tabname VALUE 'ZTDP_DEMO_ITM'.

    "! Ausgabe des laufenden Klassenlaufs
    DATA mo_out TYPE REF TO if_oo_adt_classrun_out.

    "! Schreibt die Einstellungen der Demo und schreibt sie fest: globale Einstellungen, Präfix ZTDP_,
    "! Gruppe DEMO, Kopf und Position in Stufe 1 Stand und ihre Feldeinstellungen (alle Felder
    "! übertragen und änderungsrelevant). Vorhandene Einträge mit denselben Schlüsseln werden überschrieben.
    METHODS setup_settings.

    "! Aktiviert die Erfassung für Kopf und Position und schreibt fest
    "! @raising zcx_tdp | Das Aktivieren einer der beiden Tabellen ist gescheitert
    METHODS activate
      RAISING
        zcx_tdp.

    "! Überträgt das Log und liefert den letzten Batch der Gruppe
    "! @parameter iv_step       | Überschrift des Schritts in der Ausgabe
    "! @parameter rv_last_batch | Letzter Batch der Gruppe nach der Übertragung
    "! @raising zcx_tdp | Der Übertragungsjob der Gruppe endete nicht erfolgreich (Meldung 011)
    METHODS transfer
      IMPORTING
        iv_step              TYPE string
      RETURNING
        VALUE(rv_last_batch) TYPE ztdp_batchno
      RAISING
        zcx_tdp.

    "! Liest die Delta-Views Stand (Stufe 1) von Kopf und Position und gibt die Sätze aus
    "! @parameter iv_from | Untergrenze: gelesen wird mit Batch größer als dieser Wert
    "! @parameter iv_to   | Obergrenze: gelesen wird bis einschließlich dieses Batches
    METHODS show_delta
      IMPORTING
        iv_from TYPE ztdp_batchno
        iv_to   TYPE ztdp_batchno.

ENDCLASS.


CLASS zcl_tdp_demo_run IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    mo_out = out.

    TRY.
        setup_settings( ).
        activate( ).

        " Altbestand entfernen und sein Log übertragen, damit der Lauf wiederholbar ist.
        " Die Demo-Tabellen werden bewusst vollständig geleert.
        DELETE FROM ztdp_demo_itm.                      "#EC CI_NOWHERE
        DELETE FROM ztdp_demo_hdr.                      "#EC CI_NOWHERE
        COMMIT WORK.
        DATA(lv_from) = transfer( `Vorlauf: Altbestand entfernt` ) ##NO_TEXT.

        " Schritt 1: zwei Aufträge mit Positionen anlegen
        INSERT ztdp_demo_hdr FROM TABLE @( VALUE #(
          ( order_id = '1001' customer = 'K100' order_date = '20261213' order_status = 'A' amount = '100.00' currency = 'EUR' )
          ( order_id = '1002' customer = 'K200' order_date = '20261213' order_status = 'A' amount = '250.00' currency = 'EUR' ) ) ).
        INSERT ztdp_demo_itm FROM TABLE @( VALUE #(
          ( order_id = '1001' item_no = '000010' material = 'M-01' quantity = 1 unit = 'ST' )
          ( order_id = '1001' item_no = '000020' material = 'M-02' quantity = 2 unit = 'ST' )
          ( order_id = '1002' item_no = '000010' material = 'M-01' quantity = 5 unit = 'ST' ) ) ).
        COMMIT WORK.
        DATA(lv_to) = transfer( `Schritt 1: Aufträge 1001 und 1002 angelegt` ) ##NO_TEXT.
        show_delta( iv_from = lv_from iv_to = lv_to ).
        lv_from = lv_to.

        " Schritt 2: 1001 ändern, 1002 löschen, 1003 anlegen
        UPDATE ztdp_demo_hdr SET order_status = 'B' WHERE order_id = '1001'.
        UPDATE ztdp_demo_itm SET quantity = 7 WHERE order_id = '1001' AND item_no = '000010'.
        DELETE FROM ztdp_demo_itm WHERE order_id = '1002'.
        DELETE FROM ztdp_demo_hdr WHERE order_id = '1002'.
        INSERT ztdp_demo_hdr FROM @( VALUE #(
          order_id = '1003' customer = 'K300' order_date = '20261213' order_status = 'A' amount = '75.50' currency = 'EUR' ) ).
        COMMIT WORK.
        lv_to = transfer( `Schritt 2: 1001 geändert, 1002 gelöscht, 1003 angelegt` ) ##NO_TEXT.
        show_delta( iv_from = lv_from iv_to = lv_to ).

      CATCH zcx_tdp INTO DATA(lx_tdp).
        ROLLBACK WORK.
        out->write( |Fehler: { lx_tdp->get_text( ) }| ) ##NO_TEXT.
    ENDTRY.
  ENDMETHOD.


  METHOD setup_settings.
    DATA(ls_global) = VALUE ztdp_global( settings_id     = zif_tdp_constants=>settings_id
                                         retention_run   = 90
                                         cleanup_int_min = 1440
                                         check_int_min   = 60
                                         prefix_log      = zcl_tdp_naming=>c_default_prefixes-log
                                         prefix_dpt      = zcl_tdp_naming=>c_default_prefixes-dpt
                                         prefix_his      = zcl_tdp_naming=>c_default_prefixes-his
                                         gen_package     = 'ZTDP_T2_GEN' ).
    MODIFY ztdp_global FROM @ls_global.

    " Das eigene Präfix wird für den Namensstamm entfernt: ZTDP_DEMO_HDR wird zu DEMO_HDR
    DATA(ls_prefix) = VALUE ztdp_pfx( prefix = 'ZTDP_' description = 'Demo-Tabellen des Table Delta Pointer' ) ##NO_TEXT.
    MODIFY ztdp_pfx FROM @ls_prefix.

    DATA(ls_group) = VALUE ztdp_grp( group_id     = c_group
                                     description  = 'Demo: Auftragskopf und Auftragsposition'
                                     interval_min = 5
                                     max_log_rows = 1000000
                                     active       = abap_true ) ##NO_TEXT.
    MODIFY ztdp_grp FROM @ls_group.

    DATA(lo_naming) = NEW zcl_tdp_config( )->get_naming( ).
    DATA lt_tables TYPE STANDARD TABLE OF ztdp_tab WITH EMPTY KEY.
    lt_tables = VALUE #( tdp_level     = zif_tdp_constants=>tdp_level-state
                         group_id      = c_group
                         keep_dpt      = abap_true
                         retention_del = 90
                         trigger_type  = zif_tdp_constants=>trigger_type-row
                         error_mode    = zif_tdp_constants=>error_mode-abort
                         thr_backlog   = 1000000
                         thr_log_age   = 30
                         ( tabname = c_header name_stem = lo_naming->propose_stem( c_header ) )
                         ( tabname = c_item   name_stem = lo_naming->propose_stem( c_item ) ) ).
    MODIFY ztdp_tab FROM TABLE @lt_tables.

    DATA lt_fields TYPE STANDARD TABLE OF ztdp_fld WITH EMPTY KEY.
    lt_fields = VALUE #( transfer = abap_true relevant = abap_true
                         tabname = c_header
                         ( fieldname = 'CLIENT'       field_pos = 1 is_key = abap_true )
                         ( fieldname = 'ORDER_ID'     field_pos = 2 is_key = abap_true )
                         ( fieldname = 'CUSTOMER'     field_pos = 3 )
                         ( fieldname = 'ORDER_DATE'   field_pos = 4 )
                         ( fieldname = 'ORDER_STATUS' field_pos = 5 )
                         ( fieldname = 'AMOUNT'       field_pos = 6 )
                         ( fieldname = 'CURRENCY'     field_pos = 7 )
                         ( fieldname = 'NOTE'         field_pos = 8 )
                         ( fieldname = 'CHANGED_AT'   field_pos = 9 )
                         tabname = c_item
                         ( fieldname = 'CLIENT'       field_pos = 1 is_key = abap_true )
                         ( fieldname = 'ORDER_ID'     field_pos = 2 is_key = abap_true )
                         ( fieldname = 'ITEM_NO'      field_pos = 3 is_key = abap_true )
                         ( fieldname = 'MATERIAL'     field_pos = 4 )
                         ( fieldname = 'QUANTITY'     field_pos = 5 )
                         ( fieldname = 'UNIT'         field_pos = 6 )
                         ( fieldname = 'ITEM_TEXT'    field_pos = 7 ) ).
    MODIFY ztdp_fld FROM TABLE @lt_fields.

    COMMIT WORK.
    mo_out->write( |Einstellungen der Gruppe { c_group } geschrieben.| ) ##NO_TEXT.
  ENDMETHOD.


  METHOD activate.
    DATA(lo_activator) = NEW zcl_tdp_activator( ).
    lo_activator->activate( c_header ).
    lo_activator->activate( c_item ).
    COMMIT WORK.
    mo_out->write( `Sequenz und Trigger angelegt, beide Tabellen sind aktiv.` ) ##NO_TEXT.
  ENDMETHOD.


  METHOD transfer.
    DATA(ls_run) = NEW zcl_tdp_transfer( )->run( c_group ).

    mo_out->write( |{ iv_step }| ).
    mo_out->write( |  Übertragung: Ergebnis { ls_run-run_result }, Batch { ls_run-batch_no }, Logsätze { ls_run-log_rows } { ls_run-message_text }| ) ##NO_TEXT.
    IF ls_run-run_result <> zif_tdp_constants=>run_result-success.
      RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno = '011'
                                              iv_v1    = c_group
                                              iv_text  = ls_run-message_text ).
    ENDIF.

    SELECT SINGLE last_batch FROM ztdp_ctl WHERE group_id = @c_group INTO @rv_last_batch.
  ENDMETHOD.


  METHOD show_delta.
    SELECT order_id, tdp_batch, tdp_recordmode, customer, order_status, amount, currency
      FROM ztdp_d1_demo_hdr( p_from = @iv_from, p_to = @iv_to )
      ORDER BY order_id
      INTO TABLE @DATA(lt_header).
    mo_out->write( |  Delta Kopf, Batch größer { iv_from } bis { iv_to }:| ) ##NO_TEXT.
    mo_out->write( lt_header ).

    SELECT order_id, item_no, tdp_batch, tdp_recordmode, material, quantity, unit
      FROM ztdp_d1_demo_itm( p_from = @iv_from, p_to = @iv_to )
      ORDER BY order_id, item_no
      INTO TABLE @DATA(lt_item).
    mo_out->write( |  Delta Position, Batch größer { iv_from } bis { iv_to }:| ) ##NO_TEXT.
    mo_out->write( lt_item ).
  ENDMETHOD.

ENDCLASS.

"! Durchstich für Stufe 3 (Abbild) auf dem Auftragskopf ZTDP_DEMO_HDR.
"! In ADT mit F9 ausführen. Voraussetzung: ZCL_TDP_DEMO_GEN ist einmal gelaufen
"! (Gruppe, Einstellungen und Feldliste sind angelegt). Der Lauf ist wiederholbar;
"! ein späterer Lauf von ZCL_TDP_DEMO_GEN stellt den Kopf wieder auf Stufe 1.
"! <ul>
"! <li>stellt den Kopf auf Stufe 3 und nimmt das Feld NOTE aus dem Abbild</li>
"! <li>generiert die Objekte neu: Logtabelle und Historie mit den Feldwerten, View ZTDP_D2_DEMO_HDR</li>
"! <li>aktiviert die Trigger, legt einen Auftrag an, ändert und löscht ihn und überträgt das Log</li>
"! <li>liest das Abbild über die View: N, dann B und A, dann D, jeweils mit den Werten</li>
"! </ul>
CLASS zcl_tdp_demo_image DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    "! Gruppe der Demo-Tabellen
    CONSTANTS c_group TYPE ztdp_group VALUE 'DEMO'.
    "! Quelltabelle der Auftragsköpfe, die hier auf Stufe 3 Abbild gestellt wird
    CONSTANTS c_header TYPE ztdp_tabname VALUE 'ZTDP_DEMO_HDR'.
    "! Entsteht erst beim Generieren; deshalb wird sie dynamisch gelesen
    CONSTANTS c_view TYPE string VALUE `ZTDP_D2_DEMO_HDR`.

    "! Ausgabe des laufenden Klassenlaufs
    DATA mo_out TYPE REF TO if_oo_adt_classrun_out.

    "! Deaktiviert den Kopf, falls nötig, stellt ihn auf Stufe 3 und generiert die Objekte neu
    "! @raising zcx_tdp | Einstellungen des Kopfs fehlen oder Deaktivieren oder Generieren ist gescheitert
    METHODS regenerate
      RAISING
        zcx_tdp.

    "! Überträgt das Log der Gruppe und zeigt die Zähler des Kopfs
    "! @parameter iv_step | Überschrift des Schritts in der Ausgabe
    "! @raising zcx_tdp | Der Übertragungsjob der Gruppe endete nicht erfolgreich (Meldung 011)
    METHODS transfer
      IMPORTING
        iv_step TYPE string
      RAISING
        zcx_tdp.

    "! Liest die View auf die Historie im geprüften Lesefenster
    "! @parameter iv_from | Stand des Abnehmers: der Batch, bis zu dem er schon gelesen hat
    METHODS show_image
      IMPORTING
        iv_from TYPE ztdp_batchno.

ENDCLASS.


CLASS zcl_tdp_demo_image IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    mo_out = out.

    TRY.
        regenerate( ).

        NEW zcl_tdp_activator( )->activate( c_header ).
        COMMIT WORK.
        " Startstand des Abnehmers: der Batch, bei dem aktiviert wurde
        SELECT SINGLE init_batch FROM ztdp_stat
          WHERE tabname = @c_header
          INTO @DATA(lv_from).
        out->write( |{ c_header }: aktiv in Stufe 3, Startstand des Abnehmers ist Batch { lv_from }.| ) ##NO_TEXT.

        " Altbestand dieses Auftrags entfernen und sein Log übertragen, damit der Lauf wiederholbar ist
        DELETE FROM ztdp_demo_hdr WHERE order_id = '3001'.
        COMMIT WORK.
        transfer( `Vorlauf: Altbestand des Auftrags 3001 entfernt` ) ##NO_TEXT.

        INSERT ztdp_demo_hdr FROM @( VALUE #(
          order_id = '3001' customer = 'K300' order_date = '20261213' order_status = 'A'
          amount = '100.00' currency = 'EUR' note = 'Abbild-Demo' ) ) ##NO_TEXT.
        COMMIT WORK.
        transfer( `Schritt 1: Auftrag 3001 angelegt (Status A, 100,00 EUR)` ) ##NO_TEXT.

        UPDATE ztdp_demo_hdr SET order_status = 'B', amount = '250.00'
          WHERE order_id = '3001'.
        COMMIT WORK.
        transfer( `Schritt 2: Auftrag 3001 geändert (Status B, 250,00 EUR)` ) ##NO_TEXT.

        DELETE FROM ztdp_demo_hdr WHERE order_id = '3001'.
        COMMIT WORK.
        transfer( `Schritt 3: Auftrag 3001 gelöscht` ) ##NO_TEXT.

        show_image( lv_from ).

      CATCH zcx_tdp INTO DATA(lx_tdp).
        ROLLBACK WORK.
        out->write( |Fehler: { lx_tdp->get_text( ) }| ) ##NO_TEXT.
        LOOP AT lx_tdp->details INTO DATA(lv_detail).
          out->write( |  { lv_detail }| ).
        ENDLOOP.
    ENDTRY.
  ENDMETHOD.


  METHOD regenerate.
    " Wirft eine Ausnahme, wenn die Einstellungen fehlen
    DATA(ls_table) = NEW zcl_tdp_config( )->get_table( c_header ).

    " Einstellungen, die die generierten Objekte bestimmen, ändert man nur ohne Trigger
    SELECT SINGLE status FROM ztdp_stat
      WHERE tabname = @c_header
      INTO @DATA(lv_status).
    IF lv_status = zif_tdp_constants=>status-active OR lv_status = zif_tdp_constants=>status-gap.
      NEW zcl_tdp_activator( )->deactivate( c_header ).
      COMMIT WORK.
    ENDIF.

    " Stufe 3 mit 14 Tagen Haltefrist; die Notiz gehört nicht ins Abbild
    UPDATE ztdp_tab SET tdp_level     = @zif_tdp_constants=>tdp_level-image,
                        retention_his = 14
      WHERE tabname = @c_header.
    UPDATE ztdp_fld SET transfer = @abap_false
      WHERE tabname   = @c_header
        AND fieldname = 'NOTE'.
    COMMIT WORK.
    mo_out->write( |{ c_header }: von Stufe { ls_table-tdp_level } auf Stufe 3 gestellt, Feld NOTE wird nicht übertragen.| ) ##NO_TEXT.

    DATA(ls_result) = NEW zcl_tdp_generation( )->generate( c_header ).
    mo_out->write( |{ c_header }: Objekte generiert, Transportauftrag { ls_result-transport }.| ) ##NO_TEXT.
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

    " Je Änderung zwei Logsätze (B und A), gezählt als eine Änderung
    SELECT tabname, log_rows, dpt_rows, his_rows, cnt_n, cnt_c, cnt_d
      FROM ztdp_run_t
      WHERE run_id  = @ls_run-run_id
        AND tabname = @c_header
      INTO TABLE @DATA(lt_counters).
    IF lt_counters IS NOT INITIAL.
      mo_out->write( lt_counters ).
    ENDIF.
  ENDMETHOD.


  METHOD show_image.
    DATA lr_rows TYPE REF TO data.
    FIELD-SYMBOLS <lt_rows> TYPE STANDARD TABLE.

    TRY.
        " Die Prüfung des Lesefensters ist Pflicht: Nach einem Cleanup fehlten sonst Änderungen
        DATA(ls_window) = NEW zcl_tdp_window( )->for_history( iv_tabname = c_header
                                                              iv_from    = iv_from ).
        mo_out->write( |Abbild aus { c_view }, Batch größer { ls_window-batch_from } bis { ls_window-batch_to }:| ) ##NO_TEXT.

        CREATE DATA lr_rows TYPE STANDARD TABLE OF (c_view) WITH EMPTY KEY.
        ASSIGN lr_rows->* TO <lt_rows>.
        DATA(lv_source) = |{ c_view }( p_from = { ls_window-batch_from }, p_to = { ls_window-batch_to } )|.
        SELECT * FROM (lv_source)
          ORDER BY ('TDP_BATCH, TDP_SEQ')
          INTO TABLE @<lt_rows>.
        mo_out->write( <lt_rows> ).

      CATCH zcx_tdp INTO DATA(lx_tdp).
        mo_out->write( |Lesefenster abgelehnt: { lx_tdp->get_text( ) }| ) ##NO_TEXT.
      CATCH cx_sy_create_data_error cx_sy_dynamic_osql_error INTO DATA(lx_dynamic).
        mo_out->write( |Die View { c_view } ließ sich nicht lesen: { lx_dynamic->get_text( ) }| ) ##NO_TEXT.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

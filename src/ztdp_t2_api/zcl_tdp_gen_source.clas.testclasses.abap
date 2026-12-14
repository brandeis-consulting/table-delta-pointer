"! Die Tests prüfen nur den erzeugten Quelltext; sie legen nichts an und greifen nicht auf die Datenbank zu
CLASS ltc_source DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    DATA mo_cut TYPE REF TO zcl_tdp_gen_source.

    "! Legt vor jedem Test eine neue Instanz der geprüften Klasse an
    METHODS setup.

    "! Beschreibung wie für die Demo-Tabelle ZTDP_DEMO_ITM in Stufe 1
    METHODS item_spec
      RETURNING
        VALUE(rs_spec) TYPE zif_tdp_generator=>ty_spec.

    "! Dieselbe Tabelle in Stufe 2
    METHODS history_spec
      RETURNING
        VALUE(rs_spec) TYPE zif_tdp_generator=>ty_spec.

    "! Dieselbe Tabelle in Stufe 3
    METHODS image_spec
      RETURNING
        VALUE(rs_spec) TYPE zif_tdp_generator=>ty_spec.

    "! Alle Zeilen in einer Zeile, Leerraum auf ein Leerzeichen verdichtet
    METHODS flat
      IMPORTING
        it_lines       TYPE string_table
      RETURNING
        VALUE(rv_text) TYPE string.

    "! Der verdichtete Quelltext muss den Ausschnitt enthalten
    METHODS assert_contains
      IMPORTING
        it_lines TYPE string_table
        iv_part  TYPE string.

    "! Die Beschreibung muss mit der genannten Nachricht abgelehnt werden
    METHODS assert_msgno
      IMPORTING
        is_spec  TYPE zif_tdp_generator=>ty_spec
        iv_msgno TYPE symsgno.

    METHODS transfer_reads_log_once FOR TESTING RAISING zcx_tdp.
    METHODS transfer_merges_on_all_keys FOR TESTING RAISING zcx_tdp.
    METHODS transfer_deletes_fixed_set FOR TESTING RAISING zcx_tdp.
    METHODS cleanup_deletes_from_dpt FOR TESTING RAISING zcx_tdp.
    METHODS view_joins_without_client FOR TESTING RAISING zcx_tdp.
    METHODS view_annotates_quantity FOR TESTING RAISING zcx_tdp.
    METHODS view_without_data_fields FOR TESTING RAISING zcx_tdp.
    METHODS amount_without_ref_is_skipped FOR TESTING RAISING zcx_tdp.
    METHODS no_line_exceeds_limit FOR TESTING RAISING zcx_tdp.
    METHODS level_1_has_no_history FOR TESTING RAISING zcx_tdp.
    METHODS level_2_writes_history FOR TESTING RAISING zcx_tdp.
    METHODS level_2_cleans_history FOR TESTING RAISING zcx_tdp.
    METHODS level_2_history_view FOR TESTING RAISING zcx_tdp.
    METHODS level_3_reads_field_values FOR TESTING RAISING zcx_tdp.
    METHODS level_3_writes_field_values FOR TESTING RAISING zcx_tdp.
    METHODS level_3_view_shows_values FOR TESTING RAISING zcx_tdp.
    METHODS level_3_follows_field_list FOR TESTING RAISING zcx_tdp.
    METHODS level_3_keeps_state_and_dpt FOR TESTING RAISING zcx_tdp.
    METHODS after_image_counts_as_change FOR TESTING RAISING zcx_tdp.
    METHODS rejects_invalid_name FOR TESTING.
    METHODS rejects_unknown_level FOR TESTING.
    METHODS rejects_missing_dpt FOR TESTING.
    METHODS rejects_client_only_key FOR TESTING.

ENDCLASS.


CLASS ltc_source IMPLEMENTATION.

  METHOD setup.
    mo_cut = NEW #( ).
  ENDMETHOD.


  METHOD item_spec.
    rs_spec = VALUE #( tabname    = 'ZTDP_DEMO_ITM'
                       tdp_level  = zif_tdp_constants=>tdp_level-state
                       keep_dpt   = abap_true
                       log_table  = 'ZDL_DEMO_ITM'
                       dpt_table  = 'ZDP_DEMO_ITM'
                       view_state = 'ZTDP_D1_DEMO_ITM'
                       amdp_class = 'ZCL_TDP_A_DEMO_ITM'
                       fields     = VALUE #(
                         ( fieldname = 'CLIENT'    is_key = abap_true is_client = abap_true )
                         ( fieldname = 'ORDER_ID'  is_key = abap_true )
                         ( fieldname = 'ITEM_NO'   is_key = abap_true )
                         ( fieldname = 'MATERIAL'  in_view = abap_true )
                         ( fieldname = 'QUANTITY'  in_view = abap_true is_quantity = abap_true ref_field = 'UNIT' )
                         ( fieldname = 'UNIT'      in_view = abap_true )
                         ( fieldname = 'ITEM_TEXT' in_view = abap_true ) ) ).
  ENDMETHOD.


  METHOD history_spec.
    rs_spec = item_spec( ).
    rs_spec-tdp_level    = zif_tdp_constants=>tdp_level-history.
    rs_spec-his_table    = 'ZDH_DEMO_ITM'.
    rs_spec-view_history = 'ZTDP_D2_DEMO_ITM'.
  ENDMETHOD.


  METHOD image_spec.
    rs_spec = history_spec( ).
    rs_spec-tdp_level = zif_tdp_constants=>tdp_level-image.
  ENDMETHOD.


  METHOD flat.
    rv_text = condense( concat_lines_of( table = it_lines sep = ` ` ) ).
  ENDMETHOD.


  METHOD assert_contains.
    DATA(lv_text) = flat( it_lines ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = lv_text sub = iv_part ) >= 0 )
                                      msg = |Erwartet: { iv_part }| ).
  ENDMETHOD.


  METHOD assert_msgno.
    TRY.
        mo_cut->build( is_spec ).
        cl_abap_unit_assert=>fail( |Erwartet war die Nachricht { iv_msgno }| ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = iv_msgno act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.


  METHOD transfer_reads_log_once.
    DATA(ls_sources) = mo_cut->build( item_spec( ) ).

    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `lt_log = SELECT tdp_seq, "CLIENT", "ORDER_ID", "ITEM_NO", tdp_recordmode, tdp_changed_at ` &&
                                `FROM zdl_demo_itm ORDER BY tdp_seq LIMIT :iv_max_rows WITH HINT( NO_INLINE );` ).
  ENDMETHOD.


  METHOD transfer_merges_on_all_keys.
    DATA(ls_sources) = mo_cut->build( item_spec( ) ).

    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `MERGE INTO zdp_demo_itm AS p` ).
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `ON p."CLIENT" = s."CLIENT" AND p."ORDER_ID" = s."ORDER_ID" AND p."ITEM_NO" = s."ITEM_NO" WHEN MATCHED` ).
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `PARTITION BY "CLIENT", "ORDER_ID", "ITEM_NO" ORDER BY tdp_seq DESC ) AS rn,` ).
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `INSERT ( "CLIENT", "ORDER_ID", "ITEM_NO", tdp_batch, tdp_created_batch, tdp_deleted, tdp_changed_at ) ` &&
                                `VALUES ( s."CLIENT", s."ORDER_ID", s."ITEM_NO", :iv_batch,` ).
  ENDMETHOD.


  METHOD transfer_deletes_fixed_set.
    DATA(ls_sources) = mo_cut->build( item_spec( ) ).

    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `DELETE FROM zdl_demo_itm WHERE tdp_seq IN ( SELECT tdp_seq FROM :lt_log );` ).
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `IF :lv_deleted <> :ev_log_rows THEN SIGNAL SQL_ERROR_CODE 10001` ).
  ENDMETHOD.


  METHOD cleanup_deletes_from_dpt.
    DATA(ls_sources) = mo_cut->build( item_spec( ) ).

    assert_contains( it_lines = ls_sources-cleanup
                     iv_part  = `DELETE FROM zdp_demo_itm WHERE tdp_deleted = 'X' AND tdp_batch < :iv_del_batch; ev_dpt_deleted = ::ROWCOUNT;` ).
  ENDMETHOD.


  METHOD view_joins_without_client.
    DATA(ls_sources) = mo_cut->build( item_spec( ) ).

    assert_contains( it_lines = ls_sources-view
                     iv_part  = `define view entity ZTDP_D1_DEMO_ITM with parameters p_from : ztdp_batchno, p_to : ztdp_batchno ` &&
                                `as select from zdp_demo_itm as dpt left outer join ztdp_demo_itm as src ` &&
                                `on src.order_id = dpt.order_id and src.item_no = dpt.item_no { key dpt.order_id, key dpt.item_no, dpt.tdp_batch,` ).
    assert_contains( it_lines = ls_sources-view
                     iv_part  = `or src.order_id is not null )` ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-view ) CS 'client' )
                                       msg = 'Das Mandantenfeld gehört nicht in die View' ).
  ENDMETHOD.


  METHOD view_annotates_quantity.
    DATA(ls_sources) = mo_cut->build( item_spec( ) ).

    assert_contains( it_lines = ls_sources-view
                     iv_part  = `as tdp_recordmode, src.material, @Semantics.quantity.unitOfMeasure: 'unit' src.quantity, src.unit, src.item_text } where` ).
  ENDMETHOD.


  METHOD view_without_data_fields.
    DATA(ls_spec) = item_spec( ).
    LOOP AT ls_spec-fields ASSIGNING FIELD-SYMBOL(<ls_field>).
      <ls_field>-in_view = abap_false.
    ENDLOOP.

    DATA(ls_sources) = mo_cut->build( ls_spec ).

    assert_contains( it_lines = ls_sources-view
                     iv_part  = `preserving type ) as tdp_recordmode } where` ).
  ENDMETHOD.


  METHOD amount_without_ref_is_skipped.
    DATA(ls_spec) = item_spec( ).
    " Währungsschlüssel liegt in einer anderen Tabelle
    APPEND VALUE #( fieldname = 'AMOUNT' in_view = abap_true is_amount = abap_true ) TO ls_spec-fields.

    DATA(ls_sources) = mo_cut->build( ls_spec ).

    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-view ) CS 'src.amount' ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( ls_sources-messages ) ).
    assert_contains( it_lines = ls_sources-view
                     iv_part  = `src.item_text } where` ).

    " In Stufe 3 fehlt das Feld auch in der View auf die Historie; gemeldet wird es nur einmal
    ls_spec-tdp_level    = zif_tdp_constants=>tdp_level-image.
    ls_spec-his_table    = 'ZDH_DEMO_ITM'.
    ls_spec-view_history = 'ZTDP_D2_DEMO_ITM'.
    ls_sources = mo_cut->build( ls_spec ).

    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-view_history ) CS 'his.amount' ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( ls_sources-messages ) ).
    assert_contains( it_lines = ls_sources-view_history
                     iv_part  = `his.item_text } where` ).
  ENDMETHOD.


  METHOD no_line_exceeds_limit.
    DATA(ls_spec) = image_spec( ).
    " Viele lange Schlüsselfelder dürfen keine überlange Quelltextzeile ergeben
    DO 12 TIMES.
      INSERT VALUE #( fieldname = |KEY_FIELD_WITH_A_LONG_NAME_{ sy-index WIDTH = 2 ALIGN = RIGHT PAD = '0' }|
                      is_key    = abap_true ) INTO ls_spec-fields INDEX 2.
    ENDDO.

    DATA(ls_sources) = mo_cut->build( ls_spec ).

    DATA(lt_all) = ls_sources-transfer.
    APPEND LINES OF ls_sources-cleanup TO lt_all.
    APPEND LINES OF ls_sources-view TO lt_all.
    APPEND LINES OF ls_sources-view_history TO lt_all.
    LOOP AT lt_all INTO DATA(lv_line).
      cl_abap_unit_assert=>assert_true( act = xsdbool( strlen( lv_line ) <= 120 )
                                        msg = |Zeile zu lang: { lv_line }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD level_1_has_no_history.
    DATA(ls_sources) = mo_cut->build( item_spec( ) ).

    cl_abap_unit_assert=>assert_initial( ls_sources-view_history ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-transfer ) CS 'zdh_' ) ).
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `ev_dpt_rows = 0; ev_his_rows = 0;` ).
    assert_contains( it_lines = ls_sources-cleanup
                     iv_part  = `ev_his_deleted = 0;` ).

    " Die Initialisierung leert Log und Delta-Pointer-Tabelle
    assert_contains( it_lines = ls_sources-reset
                     iv_part  = `DELETE FROM zdl_demo_itm; ev_deleted = ::ROWCOUNT; ` &&
                                `DELETE FROM zdp_demo_itm; ev_deleted = :ev_deleted + ::ROWCOUNT;` ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-reset ) CS 'zdh_' ) ).
  ENDMETHOD.


  METHOD level_2_writes_history.
    DATA(ls_sources) = mo_cut->build( history_spec( ) ).

    " Jeder Logsatz kommt mit dem Batch des Laufs in die Historie, vor dem Fortschreiben der DPT
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `INSERT INTO zdh_demo_itm ( "CLIENT", "ORDER_ID", "ITEM_NO", tdp_batch, tdp_seq, tdp_recordmode, tdp_changed_at ) ` &&
                                `SELECT "CLIENT", "ORDER_ID", "ITEM_NO", :iv_batch, tdp_seq, tdp_recordmode, tdp_changed_at FROM :lt_log; ` &&
                                `ev_his_rows = ::ROWCOUNT;` ).
    DATA(lv_text) = flat( ls_sources-transfer ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_text sub = `INSERT INTO zdh_demo_itm` )
                                               < find( val = lv_text sub = `MERGE INTO zdp_demo_itm` ) ) ).
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `DELETE FROM zdl_demo_itm WHERE tdp_seq IN ( SELECT tdp_seq FROM :lt_log );` ).
    " Feldwerte gibt es erst in Stufe 3
    cl_abap_unit_assert=>assert_false( act = xsdbool( lv_text CS '"MATERIAL"' ) ).
  ENDMETHOD.


  METHOD level_2_cleans_history.
    DATA(ls_sources) = mo_cut->build( history_spec( ) ).

    assert_contains( it_lines = ls_sources-cleanup
                     iv_part  = `DELETE FROM zdh_demo_itm WHERE tdp_batch < :iv_min_batch; ev_his_deleted = ::ROWCOUNT;` ).
    assert_contains( it_lines = ls_sources-cleanup
                     iv_part  = `DELETE FROM zdp_demo_itm WHERE tdp_deleted = 'X' AND tdp_batch < :iv_del_batch;` ).

    " Die Initialisierung leert alle drei Tabellen ohne Bedingung
    assert_contains( it_lines = ls_sources-reset
                     iv_part  = `DELETE FROM zdl_demo_itm; ev_deleted = ::ROWCOUNT; ` &&
                                `DELETE FROM zdp_demo_itm; ev_deleted = :ev_deleted + ::ROWCOUNT; ` &&
                                `DELETE FROM zdh_demo_itm; ev_deleted = :ev_deleted + ::ROWCOUNT;` ).
  ENDMETHOD.


  METHOD level_2_history_view.
    DATA(ls_sources) = mo_cut->build( history_spec( ) ).

    assert_contains( it_lines = ls_sources-view_history
                     iv_part  = `@EndUserText.label: 'TDP Delta Verlauf: ZTDP_DEMO_ITM' ` &&
                                `define view entity ZTDP_D2_DEMO_ITM with parameters p_from : ztdp_batchno, p_to : ztdp_batchno ` &&
                                `as select from zdh_demo_itm as his { key his.tdp_batch, key his.tdp_seq, his.order_id, his.item_no, ` &&
                                `his.tdp_recordmode, his.tdp_changed_at } where his.tdp_batch > $parameters.p_from and his.tdp_batch <= $parameters.p_to` ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-view_history ) CS 'client' )
                                       msg = 'Das Mandantenfeld gehört nicht in die View' ).
    " Die Delta-View für den Stand gibt es weiterhin
    cl_abap_unit_assert=>assert_not_initial( ls_sources-view ).

    " Beide Views verlangen eine Berechtigung; die Zugriffskontrolle prüft ZTDP_DLT für die Quelltabelle
    assert_contains( it_lines = ls_sources-view         iv_part = `@AccessControl.authorizationCheck: #CHECK` ).
    assert_contains( it_lines = ls_sources-view_history iv_part = `@AccessControl.authorizationCheck: #CHECK` ).
    cl_abap_unit_assert=>assert_equals(
      exp = `( ) = aspect pfcg_auth( ZTDP_DLT, ZTDP_TABLE = 'ZTDP_DEMO_ITM', ACTVT = '03' )`
      act = mo_cut->access_condition( 'ZTDP_DEMO_ITM' ) ).
  ENDMETHOD.


  METHOD level_3_reads_field_values.
    DATA(ls_sources) = mo_cut->build( image_spec( ) ).

    " Die Logsätze tragen die Felder des Abbilds
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `lt_log = SELECT tdp_seq, "CLIENT", "ORDER_ID", "ITEM_NO", tdp_recordmode, tdp_changed_at, ` &&
                                `"MATERIAL", "QUANTITY", "UNIT", "ITEM_TEXT" ` &&
                                `FROM zdl_demo_itm ORDER BY tdp_seq LIMIT :iv_max_rows WITH HINT( NO_INLINE );` ).
  ENDMETHOD.


  METHOD level_3_writes_field_values.
    DATA(ls_sources) = mo_cut->build( image_spec( ) ).

    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `INSERT INTO zdh_demo_itm ( "CLIENT", "ORDER_ID", "ITEM_NO", tdp_batch, tdp_seq, tdp_recordmode, tdp_changed_at, ` &&
                                `"MATERIAL", "QUANTITY", "UNIT", "ITEM_TEXT" ) ` &&
                                `SELECT "CLIENT", "ORDER_ID", "ITEM_NO", :iv_batch, tdp_seq, tdp_recordmode, tdp_changed_at, ` &&
                                `"MATERIAL", "QUANTITY", "UNIT", "ITEM_TEXT" FROM :lt_log; ev_his_rows = ::ROWCOUNT;` ).
  ENDMETHOD.


  METHOD level_3_view_shows_values.
    DATA(ls_sources) = mo_cut->build( image_spec( ) ).

    " Die Werte kommen aus der Historie, nicht aus der Quelltabelle
    assert_contains( it_lines = ls_sources-view_history
                     iv_part  = `@EndUserText.label: 'TDP Delta Abbild: ZTDP_DEMO_ITM' ` &&
                                `define view entity ZTDP_D2_DEMO_ITM with parameters p_from : ztdp_batchno, p_to : ztdp_batchno ` &&
                                `as select from zdh_demo_itm as his { key his.tdp_batch, key his.tdp_seq, his.order_id, his.item_no, ` &&
                                `his.tdp_recordmode, his.tdp_changed_at, his.material, ` &&
                                `@Semantics.quantity.unitOfMeasure: 'unit' his.quantity, his.unit, his.item_text } ` &&
                                `where his.tdp_batch > $parameters.p_from and his.tdp_batch <= $parameters.p_to` ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-view_history ) CS 'ztdp_demo_itm as' )
                                       msg = 'Die View auf die Historie liest die Quelltabelle nicht' ).
  ENDMETHOD.


  METHOD level_3_follows_field_list.
    " Ein Feld, das laut Feldliste nicht übertragen wird, gehört nicht zum Abbild
    DATA(ls_spec) = image_spec( ).
    ls_spec-fields[ fieldname = 'ITEM_TEXT' ]-in_view = abap_false.

    DATA(ls_sources) = mo_cut->build( ls_spec ).

    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-transfer ) CS 'ITEM_TEXT' ) ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( flat( ls_sources-view_history ) CS 'item_text' ) ).
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `tdp_changed_at, "MATERIAL", "QUANTITY", "UNIT" FROM zdl_demo_itm` ).
    assert_contains( it_lines = ls_sources-view_history
                     iv_part  = `his.quantity, his.unit } where` ).
  ENDMETHOD.


  METHOD level_3_keeps_state_and_dpt.
    DATA(ls_sources) = mo_cut->build( image_spec( ) ).

    " Die Delta-Pointer-Tabelle bleibt die Rückfallebene, mit unveränderter View für den Stand
    cl_abap_unit_assert=>assert_equals( exp = mo_cut->build( item_spec( ) )-view
                                        act = ls_sources-view ).
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `MERGE INTO zdp_demo_itm AS p` ).
    " Cleanup, Initialisierung und Zähler behandeln die Historie wie in Stufe 2
    DATA(ls_history) = mo_cut->build( history_spec( ) ).
    cl_abap_unit_assert=>assert_equals( exp = ls_history-cleanup  act = ls_sources-cleanup ).
    cl_abap_unit_assert=>assert_equals( exp = ls_history-reset    act = ls_sources-reset ).
    cl_abap_unit_assert=>assert_equals( exp = ls_history-counters act = ls_sources-counters ).
  ENDMETHOD.


  METHOD after_image_counts_as_change.
    DATA(ls_sources) = mo_cut->build( image_spec( ) ).

    " Je Änderung entstehen zwei Logsätze; gezählt wird sie einmal, über das After-Image
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `COALESCE( SUM( CASE tdp_recordmode WHEN 'C' THEN 1 WHEN 'A' THEN 1 ELSE 0 END ), 0 ),` ).
    " Für die Delta-Pointer-Tabelle zählt der letzte Logsatz je Schlüssel; nur D heißt gelöscht
    assert_contains( it_lines = ls_sources-transfer
                     iv_part  = `p.tdp_deleted = CASE WHEN s.tdp_recordmode = 'D' THEN 'X' ELSE '' END,` ).
  ENDMETHOD.


  METHOD rejects_invalid_name.
    DATA(ls_spec) = item_spec( ).
    ls_spec-fields[ 2 ]-fieldname = 'ORDER_ID"; DROP'.

    assert_msgno( is_spec = ls_spec iv_msgno = '013' ).

    " Auch in die Zugriffskontrolle geht nur ein geprüfter Tabellenname ein
    TRY.
        mo_cut->access_condition( `ZTDP' ) OR ( 'X` ).
        cl_abap_unit_assert=>fail( 'Unzulässiger Tabellenname wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '013' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.


  METHOD rejects_unknown_level.
    DATA(ls_spec) = history_spec( ).
    ls_spec-tdp_level = '4'.

    assert_msgno( is_spec = ls_spec iv_msgno = '017' ).
  ENDMETHOD.


  METHOD rejects_missing_dpt.
    DATA(ls_spec) = history_spec( ).
    ls_spec-keep_dpt = abap_false.

    assert_msgno( is_spec = ls_spec iv_msgno = '017' ).
  ENDMETHOD.


  METHOD rejects_client_only_key.
    DATA(ls_spec) = item_spec( ).
    DELETE ls_spec-fields WHERE is_key = abap_true AND is_client = abap_false.

    assert_msgno( is_spec = ls_spec iv_msgno = '014' ).
  ENDMETHOD.

ENDCLASS.

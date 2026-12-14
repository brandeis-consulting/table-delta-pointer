"! Die Tests legen nichts an und ändern nichts: Sie prüfen den erzeugten SQL-Text
"! und lesen den Datenbankkatalog.
CLASS ltc_db DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    DATA mo_cut TYPE REF TO zif_tdp_db.

    "! Legt vor jedem Test eine neue Instanz der geprüften Klasse an
    METHODS setup.
    "! Beschreibung der Trigger für die Demo-Tabelle ZTDP_DEMO_HDR in Stufe 1
    METHODS demo_spec
      RETURNING
        VALUE(rs_spec) TYPE zif_tdp_db=>ty_trigger_spec.
    "! Dieselbe Tabelle in Stufe 3 mit zwei Feldern im Abbild
    METHODS image_spec
      RETURNING
        VALUE(rs_spec) TYPE zif_tdp_db=>ty_trigger_spec.
    "! Baut die drei Anweisungen und liefert eine davon: 1 INSERT, 2 UPDATE, 3 DELETE
    METHODS statement
      IMPORTING
        is_spec       TYPE zif_tdp_db=>ty_trigger_spec
        iv_index      TYPE i
      RETURNING
        VALUE(rv_sql) TYPE string
      RAISING
        zcx_tdp.

    METHODS insert_trigger_sql FOR TESTING RAISING zcx_tdp.
    METHODS update_trigger_sql FOR TESTING RAISING zcx_tdp.
    METHODS delete_trigger_sql FOR TESTING RAISING zcx_tdp.
    METHODS update_of_includes_keys FOR TESTING RAISING zcx_tdp.
    METHODS image_insert_has_new_values FOR TESTING RAISING zcx_tdp.
    METHODS image_update_before_and_after FOR TESTING RAISING zcx_tdp.
    METHODS image_delete_has_old_values FOR TESTING RAISING zcx_tdp.
    METHODS image_only_in_level_3 FOR TESTING RAISING zcx_tdp.
    METHODS image_skips_key_fields FOR TESTING RAISING zcx_tdp.
    METHODS invalid_name_rejected FOR TESTING.
    METHODS missing_keys_rejected FOR TESTING.
    METHODS unsupported_settings_rejected FOR TESTING.
    METHODS catalog_is_readable FOR TESTING RAISING zcx_tdp.

    "! Die Beschreibung muss mit der genannten Nachricht abgelehnt werden
    METHODS assert_rejected
      IMPORTING
        is_spec  TYPE zif_tdp_db=>ty_trigger_spec
        iv_msgno TYPE symsgno.
ENDCLASS.


CLASS ltc_db IMPLEMENTATION.

  METHOD setup.
    mo_cut = NEW zcl_tdp_db( ).
  ENDMETHOD.


  METHOD demo_spec.
    rs_spec = VALUE #( tabname        = 'ZTDP_DEMO_HDR'
                       log_table      = 'ZDL_DEMO_HDR'
                       trigger_insert = 'ZTDP_T_DEMO_HDR_I'
                       trigger_update = 'ZTDP_T_DEMO_HDR_U'
                       trigger_delete = 'ZTDP_T_DEMO_HDR_D'
                       key_fields     = VALUE #( ( 'CLIENT' ) ( 'ORDER_ID' ) )
                       tdp_level      = zif_tdp_constants=>tdp_level-state
                       trigger_type   = zif_tdp_constants=>trigger_type-row
                       error_mode     = zif_tdp_constants=>error_mode-abort ).
  ENDMETHOD.


  METHOD image_spec.
    rs_spec = demo_spec( ).
    rs_spec-tdp_level    = zif_tdp_constants=>tdp_level-image.
    rs_spec-image_fields = VALUE #( ( 'ORDER_STATUS' ) ( 'AMOUNT' ) ).
  ENDMETHOD.


  METHOD statement.
    DATA(lt_statements) = mo_cut->build_trigger_statements( is_spec ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( lt_statements ) ).
    rv_sql = lt_statements[ iv_index ].
  ENDMETHOD.


  METHOD insert_trigger_sql.
    cl_abap_unit_assert=>assert_equals(
      exp = |CREATE TRIGGER "ZTDP_T_DEMO_HDR_I" AFTER INSERT ON "ZTDP_DEMO_HDR"\n| &&
            |REFERENCING NEW ROW AS n FOR EACH ROW\n| &&
            |BEGIN\n| &&
            |  INSERT INTO "ZDL_DEMO_HDR" ( "TDP_SEQ", "CLIENT", "ORDER_ID", "TDP_RECORDMODE", "TDP_CHANGED_AT" ) | &&
            |VALUES ( "ZTDP_SEQ".NEXTVAL, :n."CLIENT", :n."ORDER_ID", 'N', CURRENT_UTCTIMESTAMP );\n| &&
            |END;|
      act = statement( is_spec = demo_spec( ) iv_index = 1 ) ).
  ENDMETHOD.


  METHOD update_trigger_sql.
    DATA(lv_sql) = statement( is_spec = demo_spec( ) iv_index = 2 ).

    cl_abap_unit_assert=>assert_char_cp( exp = `*AFTER UPDATE ON "ZTDP_DEMO_HDR"*` act = lv_sql ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*REFERENCING OLD ROW AS o, NEW ROW AS n FOR EACH ROW*` act = lv_sql ).
    " Schlüsseländerung: alter Schlüssel gelöscht, neuer angelegt
    cl_abap_unit_assert=>assert_char_cp(
      exp = `*IF :o."CLIENT" <> :n."CLIENT" OR :o."ORDER_ID" <> :n."ORDER_ID" THEN*` &&
            `:o."ORDER_ID", 'D'*:n."ORDER_ID", 'N'*ELSE*:n."ORDER_ID", 'C'*END IF;*`
      act = lv_sql ).
    " Before- und After-Image gibt es nur in Stufe 3
    cl_abap_unit_assert=>assert_char_np( exp = `*'B'*` act = lv_sql ).
    cl_abap_unit_assert=>assert_char_np( exp = `*'A'*` act = lv_sql ).
  ENDMETHOD.


  METHOD delete_trigger_sql.
    DATA(lv_sql) = statement( is_spec = demo_spec( ) iv_index = 3 ).

    cl_abap_unit_assert=>assert_char_cp(
      exp = `*"ZTDP_T_DEMO_HDR_D" AFTER DELETE ON "ZTDP_DEMO_HDR"*REFERENCING OLD ROW AS o FOR EACH ROW*:o."ORDER_ID", 'D'*`
      act = lv_sql ).
  ENDMETHOD.


  METHOD update_of_includes_keys.
    DATA(ls_spec) = demo_spec( ).
    ls_spec-relevant_fields = VALUE #( ( 'ORDER_STATUS' ) ( 'ORDER_ID' ) ( 'AMOUNT' ) ).

    cl_abap_unit_assert=>assert_char_cp(
      exp = `*AFTER UPDATE OF "CLIENT", "ORDER_ID", "ORDER_STATUS", "AMOUNT" ON "ZTDP_DEMO_HDR"*`
      act = statement( is_spec = ls_spec iv_index = 2 ) ).
  ENDMETHOD.


  METHOD image_insert_has_new_values.
    cl_abap_unit_assert=>assert_equals(
      exp = |CREATE TRIGGER "ZTDP_T_DEMO_HDR_I" AFTER INSERT ON "ZTDP_DEMO_HDR"\n| &&
            |REFERENCING NEW ROW AS n FOR EACH ROW\n| &&
            |BEGIN\n| &&
            |  INSERT INTO "ZDL_DEMO_HDR" ( "TDP_SEQ", "CLIENT", "ORDER_ID", "TDP_RECORDMODE", "TDP_CHANGED_AT", | &&
            |"ORDER_STATUS", "AMOUNT" ) | &&
            |VALUES ( "ZTDP_SEQ".NEXTVAL, :n."CLIENT", :n."ORDER_ID", 'N', CURRENT_UTCTIMESTAMP, | &&
            |:n."ORDER_STATUS", :n."AMOUNT" );\n| &&
            |END;|
      act = statement( is_spec = image_spec( ) iv_index = 1 ) ).
  ENDMETHOD.


  METHOD image_update_before_and_after.
    DATA(lv_sql) = statement( is_spec = image_spec( ) iv_index = 2 ).

    " Ohne Schlüsseländerung: erst B mit den alten, dann A mit den neuen Werten; kein C
    cl_abap_unit_assert=>assert_char_cp(
      exp = `*ELSE*:o."ORDER_ID", 'B', CURRENT_UTCTIMESTAMP, :o."ORDER_STATUS", :o."AMOUNT" );*` &&
            `:n."ORDER_ID", 'A', CURRENT_UTCTIMESTAMP, :n."ORDER_STATUS", :n."AMOUNT" );*END IF;*`
      act = lv_sql ).
    cl_abap_unit_assert=>assert_char_np( exp = `*'C'*` act = lv_sql ).
    " Schlüsseländerung: D mit den alten, N mit den neuen Werten
    cl_abap_unit_assert=>assert_char_cp(
      exp = `*THEN*:o."ORDER_ID", 'D', CURRENT_UTCTIMESTAMP, :o."ORDER_STATUS", :o."AMOUNT" );*` &&
            `:n."ORDER_ID", 'N', CURRENT_UTCTIMESTAMP, :n."ORDER_STATUS", :n."AMOUNT" );*ELSE*`
      act = lv_sql ).
  ENDMETHOD.


  METHOD image_delete_has_old_values.
    cl_abap_unit_assert=>assert_char_cp(
      exp = `*AFTER DELETE ON "ZTDP_DEMO_HDR"*:o."ORDER_ID", 'D', CURRENT_UTCTIMESTAMP, :o."ORDER_STATUS", :o."AMOUNT" );*`
      act = statement( is_spec = image_spec( ) iv_index = 3 ) ).
  ENDMETHOD.


  METHOD image_only_in_level_3.
    " In Stufe 2 hat die Logtabelle keine Spalten für Feldwerte
    DATA(ls_spec) = image_spec( ).
    ls_spec-tdp_level = zif_tdp_constants=>tdp_level-history.

    DATA(lt_statements) = mo_cut->build_trigger_statements( ls_spec ).

    cl_abap_unit_assert=>assert_equals( exp = mo_cut->build_trigger_statements( demo_spec( ) )
                                        act = lt_statements ).
  ENDMETHOD.


  METHOD image_skips_key_fields.
    " Ein Schlüsselfeld oder ein doppelt genanntes Feld darf nicht zweimal in der Spaltenliste stehen
    DATA(ls_spec) = image_spec( ).
    ls_spec-image_fields = VALUE #( ( 'ORDER_ID' ) ( 'AMOUNT' ) ( 'AMOUNT' ) ).

    cl_abap_unit_assert=>assert_char_cp(
      exp = `*( "TDP_SEQ", "CLIENT", "ORDER_ID", "TDP_RECORDMODE", "TDP_CHANGED_AT", "AMOUNT" )*`
      act = statement( is_spec = ls_spec iv_index = 1 ) ).
  ENDMETHOD.


  METHOD invalid_name_rejected.
    DATA(ls_spec) = demo_spec( ).
    ls_spec-log_table = 'X"; DROP TABLE'.
    assert_rejected( is_spec = ls_spec iv_msgno = '013' ).

    ls_spec = demo_spec( ).
    ls_spec-key_fields = VALUE #( ( 'CLIENT' ) ( 'A B' ) ).
    assert_rejected( is_spec = ls_spec iv_msgno = '013' ).

    ls_spec = image_spec( ).
    ls_spec-image_fields = VALUE #( ( 'AMOUNT" ); DROP' ) ).
    assert_rejected( is_spec = ls_spec iv_msgno = '013' ).
  ENDMETHOD.


  METHOD missing_keys_rejected.
    DATA(ls_spec) = demo_spec( ).
    CLEAR ls_spec-key_fields.
    assert_rejected( is_spec = ls_spec iv_msgno = '014' ).
  ENDMETHOD.


  METHOD unsupported_settings_rejected.
    DATA(ls_spec) = demo_spec( ).
    ls_spec-trigger_type = zif_tdp_constants=>trigger_type-statement.
    assert_rejected( is_spec = ls_spec iv_msgno = '017' ).

    ls_spec = demo_spec( ).
    ls_spec-error_mode = zif_tdp_constants=>error_mode-swallow.
    assert_rejected( is_spec = ls_spec iv_msgno = '017' ).
  ENDMETHOD.


  METHOD catalog_is_readable.
    " Nur lesend: Die Abfragen auf SEQUENCES und TRIGGERS müssen fehlerfrei laufen
    DATA(lv_sequence_exists) = mo_cut->sequence_exists( ).
    DATA(lt_triggers) = mo_cut->get_triggers( 'ZTDP_DEMO_HDR' ).

    " Ist die Demo-Tabelle aktiv, müssen ihre Trigger als gültig gelesen werden.
    " Ohne Trigger sagt der Test nur, dass die Abfragen laufen.
    LOOP AT lt_triggers INTO DATA(ls_trigger) WHERE name CP 'ZTDP_T_DEMO_HDR_*'.
      cl_abap_unit_assert=>assert_equals( exp = abap_true
                                          act = ls_trigger-is_valid
                                          msg = |Trigger { ls_trigger-name } wird nicht als gültig gelesen| ).
      cl_abap_unit_assert=>assert_not_initial( ls_trigger-definition ).
      cl_abap_unit_assert=>assert_equals( exp = abap_true
                                          act = lv_sequence_exists
                                          msg = 'Trigger vorhanden, aber die Sequenz fehlt' ).
    ENDLOOP.
  ENDMETHOD.


  METHOD assert_rejected.
    TRY.
        mo_cut->build_trigger_statements( is_spec ).
        cl_abap_unit_assert=>fail( 'Angaben wurden nicht abgelehnt' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = iv_msgno act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

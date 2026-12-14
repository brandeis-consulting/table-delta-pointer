"! Feldliste wie für ZTDP_DEMO_ITM, dazu ein Feld ohne Einstellung und ein Feld mit großem Inhalt
CLASS ltd_dictionary DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_tdp_dictionary.
ENDCLASS.

CLASS ltd_dictionary IMPLEMENTATION.

  METHOD zif_tdp_dictionary~get_fields.
    rt_fields = VALUE #(
      ( fieldname = 'CLIENT'    field_pos = 1 is_key = abap_true is_client = abap_true datatype = 'CLNT' )
      ( fieldname = 'ORDER_ID'  field_pos = 2 is_key = abap_true datatype = 'CHAR' )
      ( fieldname = 'ITEM_NO'   field_pos = 3 is_key = abap_true datatype = 'NUMC' )
      ( fieldname = 'MATERIAL'  field_pos = 4 datatype = 'CHAR' )
      ( fieldname = 'QUANTITY'  field_pos = 5 datatype = 'QUAN' is_quantity = abap_true ref_field = 'UNIT' )
      ( fieldname = 'UNIT'      field_pos = 6 datatype = 'UNIT' )
      ( fieldname = 'ITEM_TEXT' field_pos = 7 datatype = 'SSTR' )
      ( fieldname = 'LONG_TEXT' field_pos = 8 datatype = 'STRG' is_lob = abap_true )
      ( fieldname = 'NEW_FIELD' field_pos = 9 datatype = 'CHAR' ) ).
  ENDMETHOD.

  METHOD zif_tdp_dictionary~propose_field_settings.
    RETURN.
  ENDMETHOD.

ENDCLASS.


"! Merkt sich die Beschreibung und legt nichts an
CLASS ltd_generator DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_tdp_generator.
    DATA ms_spec TYPE zif_tdp_generator=>ty_spec READ-ONLY.
    DATA mv_calls TYPE i READ-ONLY.
    DATA mv_fail TYPE abap_bool.
    DATA mt_messages TYPE string_table.
ENDCLASS.

CLASS ltd_generator IMPLEMENTATION.

  METHOD zif_tdp_generator~build_sources.
    RETURN.
  ENDMETHOD.

  METHOD zif_tdp_generator~generate.
    mv_calls += 1.
    ms_spec = is_spec.
    IF mv_fail = abap_true.
      RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno = '021'
                                              iv_v1    = is_spec-tabname
                                              iv_text  = `Aktivierung fehlgeschlagen` ).
    ENDIF.
    rs_result = VALUE #( transport = 'TESTK900001'
                         messages  = mt_messages ).
  ENDMETHOD.

ENDCLASS.


"! Prüft Beschreibung für den Generator, Statuswechsel und Laufprotokoll gegen Doubles der Tabellen
CLASS ltc_generation DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CONSTANTS c_tabname TYPE ztdp_tabname VALUE 'ZTDP_DEMO_ITM'.

    CLASS-DATA go_environment TYPE REF TO if_osql_test_environment.

    DATA mo_generator TYPE REF TO ltd_generator.
    DATA mo_cut TYPE REF TO zcl_tdp_generation.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    "! Legt den Statussatz der Testtabelle mit dem Status und dem Aktivierungsbatch 7 an
    METHODS set_table_status
      IMPORTING
        iv_status TYPE ztdp_status.

    METHODS spec_has_names_and_package FOR TESTING RAISING zcx_tdp.
    METHODS spec_keys_from_dictionary FOR TESTING RAISING zcx_tdp.
    METHODS spec_view_fields_per_setting FOR TESTING RAISING zcx_tdp.
    METHODS unknown_field_setting_fails FOR TESTING.
    METHODS missing_settings_fail FOR TESTING.
    METHODS generate_sets_status_generated FOR TESTING RAISING zcx_tdp.
    METHODS generate_logs_warning FOR TESTING RAISING zcx_tdp.
    METHODS generate_refuses_active_table FOR TESTING.
    METHODS generate_refuses_gap_table FOR TESTING.
    METHODS failed_generation_sets_error FOR TESTING.
    METHODS outdated_resets_generated FOR TESTING.
    METHODS outdated_keeps_other_status FOR TESTING.
    METHODS generate_clears_outdated FOR TESTING RAISING zcx_tdp.

ENDCLASS.


CLASS ltc_generation IMPLEMENTATION.

  METHOD class_setup.
    go_environment = cl_osql_test_environment=>create( VALUE #(
      ( 'ZTDP_TAB' ) ( 'ZTDP_FLD' ) ( 'ZTDP_GLOBAL' ) ( 'ZTDP_PFX' )
      ( 'ZTDP_STAT' ) ( 'ZTDP_RUN' ) ( 'ZTDP_RUN_T' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    go_environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    DATA lt_tables TYPE STANDARD TABLE OF ztdp_tab WITH EMPTY KEY.
    DATA lt_fields TYPE STANDARD TABLE OF ztdp_fld WITH EMPTY KEY.
    DATA lt_global TYPE STANDARD TABLE OF ztdp_global WITH EMPTY KEY.

    go_environment->clear_doubles( ).

    lt_tables = VALUE #( ( tabname   = c_tabname
                           group_id  = 'DEMO'
                           name_stem = 'DEMO_ITM'
                           tdp_level = zif_tdp_constants=>tdp_level-state
                           keep_dpt  = abap_true ) ).
    go_environment->insert_test_data( lt_tables ).

    lt_global = VALUE #( ( settings_id = zif_tdp_constants=>settings_id
                           gen_package = 'ZTDP_T2_GEN' ) ).
    go_environment->insert_test_data( lt_global ).

    lt_fields = VALUE #( tabname = c_tabname relevant = abap_true transfer = abap_true
                         ( fieldname = 'CLIENT'    field_pos = 1 is_key = abap_true )
                         ( fieldname = 'ORDER_ID'  field_pos = 2 is_key = abap_true )
                         ( fieldname = 'ITEM_NO'   field_pos = 3 is_key = abap_true )
                         ( fieldname = 'MATERIAL'  field_pos = 4 )
                         ( fieldname = 'QUANTITY'  field_pos = 5 )
                         ( fieldname = 'UNIT'      field_pos = 6 )
                         ( fieldname = 'ITEM_TEXT' field_pos = 7 )
                         ( fieldname = 'LONG_TEXT' field_pos = 8 ) ).
    " ITEM_TEXT wird laut Einstellung nicht übertragen, LONG_TEXT hat großen Inhalt
    lt_fields[ fieldname = 'ITEM_TEXT' ]-transfer = abap_false.
    go_environment->insert_test_data( lt_fields ).

    mo_generator = NEW #( ).
    mo_cut = NEW #( io_dictionary = NEW ltd_dictionary( )
                    io_generator  = mo_generator ).
  ENDMETHOD.


  METHOD set_table_status.
    DATA lt_stat TYPE STANDARD TABLE OF ztdp_stat WITH EMPTY KEY.

    lt_stat = VALUE #( ( tabname = c_tabname status = iv_status init_batch = 7 ) ).
    go_environment->insert_test_data( lt_stat ).
  ENDMETHOD.


  METHOD spec_has_names_and_package.
    DATA(ls_spec) = mo_cut->build_spec( iv_tabname   = c_tabname
                                        iv_transport = 'TESTK900001' ).

    cl_abap_unit_assert=>assert_equals( exp = 'ZDL_DEMO_ITM'       act = ls_spec-log_table ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZDP_DEMO_ITM'       act = ls_spec-dpt_table ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZDH_DEMO_ITM'       act = ls_spec-his_table ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_D1_DEMO_ITM'   act = ls_spec-view_state ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_D2_DEMO_ITM'   act = ls_spec-view_history ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZCL_TDP_A_DEMO_ITM' act = ls_spec-amdp_class ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_T2_GEN'        act = ls_spec-package ).
    cl_abap_unit_assert=>assert_equals( exp = 'TESTK900001'        act = ls_spec-transport ).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>tdp_level-state act = ls_spec-tdp_level ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = ls_spec-keep_dpt ).
  ENDMETHOD.


  METHOD spec_keys_from_dictionary.
    DATA(ls_spec) = mo_cut->build_spec( c_tabname ).

    cl_abap_unit_assert=>assert_equals( exp = 9 act = lines( ls_spec-fields ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zif_tdp_generator=>ty_field( fieldname = 'CLIENT' is_key = abap_true is_client = abap_true )
      act = ls_spec-fields[ 1 ] ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zif_tdp_generator=>ty_field( fieldname = 'ITEM_NO' is_key = abap_true )
      act = ls_spec-fields[ 3 ] ).
  ENDMETHOD.


  METHOD spec_view_fields_per_setting.
    DATA(ls_spec) = mo_cut->build_spec( c_tabname ).

    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zif_tdp_generator=>ty_field( fieldname = 'QUANTITY' in_view = abap_true
                                               is_quantity = abap_true ref_field = 'UNIT' )
      act = ls_spec-fields[ fieldname = 'QUANTITY' ] ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true  act = ls_spec-fields[ fieldname = 'MATERIAL' ]-in_view ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_spec-fields[ fieldname = 'ITEM_TEXT' ]-in_view
                                        msg = 'Laut Einstellung nicht übertragen' ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_spec-fields[ fieldname = 'LONG_TEXT' ]-in_view
                                        msg = 'Felder mit großem Inhalt werden nie übertragen' ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_spec-fields[ fieldname = 'NEW_FIELD' ]-in_view
                                        msg = 'Feld ohne Einstellung wird nicht übertragen' ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_spec-fields[ fieldname = 'ORDER_ID' ]-in_view
                                        msg = 'Schlüsselfelder stehen ohnehin in der View' ).
  ENDMETHOD.


  METHOD unknown_field_setting_fails.
    DATA lt_fields TYPE STANDARD TABLE OF ztdp_fld WITH EMPTY KEY.

    lt_fields = VALUE #( ( tabname = c_tabname fieldname = 'GONE' field_pos = 20 transfer = abap_true ) ).
    go_environment->insert_test_data( lt_fields ).

    TRY.
        mo_cut->build_spec( c_tabname ).
        cl_abap_unit_assert=>fail( 'Einstellung zu einem Feld, das es nicht gibt, wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '024' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.


  METHOD missing_settings_fail.
    go_environment->get_double( 'ZTDP_FLD' )->clear( ).

    TRY.
        mo_cut->build_spec( c_tabname ).
        cl_abap_unit_assert=>fail( 'Tabelle ohne Feldeinstellungen wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '014' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.


  METHOD generate_sets_status_generated.
    DATA(ls_result) = mo_cut->generate( c_tabname ).

    cl_abap_unit_assert=>assert_equals( exp = 'TESTK900001' act = ls_result-transport ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = mo_generator->mv_calls ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZDL_DEMO_ITM' act = mo_generator->ms_spec-log_table ).

    SELECT SINGLE status FROM ztdp_stat WHERE tabname = @c_tabname INTO @DATA(lv_status).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>status-generated act = lv_status ).

    SELECT r~run_type, r~run_result, r~group_id, t~tabname
      FROM ztdp_run AS r
      INNER JOIN ztdp_run_t AS t ON t~run_id = r~run_id
      INTO TABLE @DATA(lt_log).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lt_log ) ).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_type-generate    act = lt_log[ 1 ]-run_type ).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_result-success   act = lt_log[ 1 ]-run_result ).
    cl_abap_unit_assert=>assert_equals( exp = 'DEMO'    act = lt_log[ 1 ]-group_id ).
    cl_abap_unit_assert=>assert_equals( exp = c_tabname act = lt_log[ 1 ]-tabname ).
  ENDMETHOD.


  METHOD generate_logs_warning.
    " Der Status aus einem früheren Lauf bleibt bis auf Status und Text erhalten
    set_table_status( zif_tdp_constants=>status-generated ).
    mo_generator->mt_messages = VALUE #( ( `Feld AMOUNT: Referenzfeld fehlt` ) ).

    mo_cut->generate( c_tabname ).

    SELECT SINGLE run_result, message_text FROM ztdp_run INTO @DATA(ls_run).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_result-warning act = ls_run-run_result ).
    cl_abap_unit_assert=>assert_equals( exp = 'Feld AMOUNT: Referenzfeld fehlt' act = ls_run-message_text ).

    SELECT SINGLE status, init_batch FROM ztdp_stat WHERE tabname = @c_tabname INTO @DATA(ls_stat).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>status-generated act = ls_stat-status ).
    cl_abap_unit_assert=>assert_equals( exp = 7 act = ls_stat-init_batch ).
  ENDMETHOD.


  METHOD generate_refuses_active_table.
    set_table_status( zif_tdp_constants=>status-active ).

    TRY.
        mo_cut->generate( c_tabname ).
        cl_abap_unit_assert=>fail( 'Aktive Tabelle wurde neu generiert' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '019' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = mo_generator->mv_calls ).
  ENDMETHOD.


  METHOD generate_refuses_gap_table.
    " Im Status Lücke bestehen die Trigger noch und können in die Logtabelle schreiben
    set_table_status( zif_tdp_constants=>status-gap ).

    TRY.
        mo_cut->generate( c_tabname ).
        cl_abap_unit_assert=>fail( 'Tabelle im Status Lücke wurde neu generiert' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '008' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = mo_generator->mv_calls ).
  ENDMETHOD.


  METHOD failed_generation_sets_error.
    mo_generator->mv_fail = abap_true.

    TRY.
        mo_cut->generate( c_tabname ).
        cl_abap_unit_assert=>fail( 'Fehler des Generators wurde verschluckt' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '021' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.

    SELECT SINGLE status, criticality FROM ztdp_stat WHERE tabname = @c_tabname INTO @DATA(ls_stat).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>status-error    act = ls_stat-status ).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>criticality-red act = ls_stat-criticality ).

    SELECT SINGLE run_result FROM ztdp_run INTO @DATA(lv_result).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_result-error act = lv_result ).
  ENDMETHOD.


  METHOD outdated_resets_generated.
    set_table_status( zif_tdp_constants=>status-generated ).

    cl_abap_unit_assert=>assert_true( zcl_tdp_generation=>mark_outdated( c_tabname ) ).

    SELECT SINGLE status, status_text, init_batch FROM ztdp_stat WHERE tabname = @c_tabname INTO @DATA(ls_stat).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>status-new_entry act = ls_stat-status ).
    cl_abap_unit_assert=>assert_char_cp( exp = '*neu generiert*' act = ls_stat-status_text ).
    " Die übrigen Angaben des Statussatzes bleiben stehen
    cl_abap_unit_assert=>assert_equals( exp = 7 act = ls_stat-init_batch ).
  ENDMETHOD.


  METHOD outdated_keeps_other_status.
    " Mit Triggern sind die Einstellungen gesperrt; der Status darf nicht kippen
    set_table_status( zif_tdp_constants=>status-active ).

    cl_abap_unit_assert=>assert_false( zcl_tdp_generation=>mark_outdated( c_tabname ) ).

    SELECT SINGLE status FROM ztdp_stat WHERE tabname = @c_tabname INTO @DATA(lv_status).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>status-active act = lv_status ).

    " Ohne Statussatz gibt es nichts zurückzusetzen
    cl_abap_unit_assert=>assert_false( zcl_tdp_generation=>mark_outdated( 'ZTDP_DEMO_HDR' ) ).
  ENDMETHOD.


  METHOD generate_clears_outdated.
    set_table_status( zif_tdp_constants=>status-generated ).
    zcl_tdp_generation=>mark_outdated( c_tabname ).

    mo_cut->generate( c_tabname ).

    SELECT SINGLE status, status_text FROM ztdp_stat WHERE tabname = @c_tabname INTO @DATA(ls_stat).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>status-generated act = ls_stat-status ).
    cl_abap_unit_assert=>assert_initial( ls_stat-status_text ).
  ENDMETHOD.

ENDCLASS.

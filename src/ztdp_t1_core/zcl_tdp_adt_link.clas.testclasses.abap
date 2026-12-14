"! Link und Vorhandensein. Das Vorhandensein wird am echten Objektkatalog geprüft (nur lesend).
CLASS ltc_link DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    TYPES:
      "! Elemente der View, die die Berechnung liest
      BEGIN OF ty_original,
        adtpath    TYPE c LENGTH 120,
        objecttype TYPE c LENGTH 4,
        objectname TYPE ztdp_object_name,
      END OF ty_original,
      "! Virtuelle Elemente der View
      BEGIN OF ty_calculated,
        adturl            TYPE c LENGTH 255,
        objectexists      TYPE abap_boolean,
        existscriticality TYPE int1,
      END OF ty_calculated.

    DATA mo_cut TYPE REF TO zcl_tdp_adt_link.

    METHODS setup.

    METHODS url_has_system_and_path FOR TESTING.
    METHODS url_needs_both_parts FOR TESTING.
    METHODS asks_for_needed_elements FOR TESTING RAISING cx_sadl_exit.
    METHODS calculates_link_and_existence FOR TESTING RAISING cx_sadl_exit.
    METHODS calculates_only_what_is_asked FOR TESTING RAISING cx_sadl_exit.

ENDCLASS.


CLASS ltc_link IMPLEMENTATION.

  METHOD setup.
    mo_cut = NEW #( ).
  ENDMETHOD.


  METHOD url_has_system_and_path.
    cl_abap_unit_assert=>assert_equals(
      exp = `adt://A4H/sap/bc/adt/ddic/tables/zdl_vbak`
      act = zcl_tdp_adt_link=>build_url( iv_system_id = 'A4H'
                                         iv_path      = '/sap/bc/adt/ddic/tables/zdl_vbak' ) ).
  ENDMETHOD.


  METHOD url_needs_both_parts.
    cl_abap_unit_assert=>assert_initial( zcl_tdp_adt_link=>build_url( iv_system_id = ''
                                                                      iv_path      = '/sap/bc/adt/x' ) ).
    cl_abap_unit_assert=>assert_initial( zcl_tdp_adt_link=>build_url( iv_system_id = 'A4H'
                                                                      iv_path      = '' ) ).
  ENDMETHOD.


  METHOD asks_for_needed_elements.
    mo_cut->if_sadl_exit_calc_element_read~get_calculation_info(
      EXPORTING it_requested_calc_elements = VALUE #( ( `ADTURL` ) )
                iv_entity                  = `ZC_TDP_ARTIFACT`
      IMPORTING et_requested_orig_elements = DATA(lt_for_url) ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE if_sadl_exit_calc_element_read=>tt_elements( ( `ADTPATH` ) )
      act = lt_for_url ).

    " Ampel und Kennzeichen brauchen dieselben Angaben; sie werden nur einmal angefordert
    mo_cut->if_sadl_exit_calc_element_read~get_calculation_info(
      EXPORTING it_requested_calc_elements = VALUE #( ( `EXISTSCRITICALITY` ) ( `OBJECTEXISTS` ) )
                iv_entity                  = `ZC_TDP_ARTIFACT`
      IMPORTING et_requested_orig_elements = DATA(lt_for_exists) ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE if_sadl_exit_calc_element_read=>tt_elements( ( `OBJECTNAME` ) ( `OBJECTTYPE` ) )
      act = lt_for_exists ).
  ENDMETHOD.


  METHOD calculates_link_and_existence.
    DATA lt_original TYPE STANDARD TABLE OF ty_original WITH EMPTY KEY.
    DATA lt_calculated TYPE STANDARD TABLE OF ty_calculated WITH EMPTY KEY.

    lt_original = VALUE #(
      ( adtpath = '/sap/bc/adt/ddic/tables/ztdp_tab'    objecttype = 'TABL' objectname = 'ZTDP_TAB' )
      ( adtpath = '/sap/bc/adt/ddic/tables/zdh_nowhere' objecttype = 'TABL' objectname = 'ZDH_NOWHERE' ) ).
    lt_calculated = VALUE #( ( ) ( ) ).

    mo_cut->if_sadl_exit_calc_element_read~calculate(
      EXPORTING it_original_data           = lt_original
                it_requested_calc_elements = VALUE #( ( `ADTURL` ) ( `EXISTSCRITICALITY` ) ( `OBJECTEXISTS` ) )
      CHANGING  ct_calculated_data         = lt_calculated ).

    " Der Link beginnt mit der Kennung des Systems, in dem der Test läuft
    cl_abap_unit_assert=>assert_char_cp( exp = 'adt://+++/sap/bc/adt/ddic/tables/ztdp_tab'
                                         act = lt_calculated[ 1 ]-adturl ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lt_calculated[ 1 ]-objectexists ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lt_calculated[ 1 ]-existscriticality ).

    cl_abap_unit_assert=>assert_char_cp( exp = 'adt://+++/sap/bc/adt/ddic/tables/zdh_nowhere'
                                         act = lt_calculated[ 2 ]-adturl ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lt_calculated[ 2 ]-objectexists ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lt_calculated[ 2 ]-existscriticality ).
  ENDMETHOD.


  METHOD calculates_only_what_is_asked.
    DATA lt_original TYPE STANDARD TABLE OF ty_original WITH EMPTY KEY.
    DATA lt_calculated TYPE STANDARD TABLE OF ty_calculated WITH EMPTY KEY.

    lt_original = VALUE #( ( adtpath = '/sap/bc/adt/ddic/tables/ztdp_tab' objecttype = 'TABL' objectname = 'ZTDP_TAB' ) ).
    lt_calculated = VALUE #( ( ) ).

    mo_cut->if_sadl_exit_calc_element_read~calculate(
      EXPORTING it_original_data           = lt_original
                it_requested_calc_elements = VALUE #( ( `ADTURL` ) )
      CHANGING  ct_calculated_data         = lt_calculated ).

    cl_abap_unit_assert=>assert_not_initial( lt_calculated[ 1 ]-adturl ).
    cl_abap_unit_assert=>assert_initial( lt_calculated[ 1 ]-objectexists ).
    cl_abap_unit_assert=>assert_initial( lt_calculated[ 1 ]-existscriticality ).
  ENDMETHOD.

ENDCLASS.


"! Die View ZI_TDP_TABLEOBJECTS bildet die Namen in CDS, ZCL_TDP_NAMING in ABAP.
"! Der Test hält beide gleich, mit vorgeschlagenen und mit eigenen Präfixen.
CLASS ltc_names DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CONSTANTS c_stem TYPE ztdp_namestem VALUE 'DEMO_HDR'.

    CLASS-DATA go_environment TYPE REF TO if_cds_test_environment.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    "! Vergleicht die Namen aus der View mit denen, die ZCL_TDP_NAMING zu den Präfixen bildet
    METHODS assert_same_names
      IMPORTING
        is_prefixes TYPE zcl_tdp_naming=>ty_prefixes.

    METHODS default_prefixes_without_row FOR TESTING.
    METHODS default_prefixes_if_empty FOR TESTING.
    METHODS own_prefixes FOR TESTING.
    METHODS history_only_from_level_2 FOR TESTING.

ENDCLASS.


CLASS ltc_names IMPLEMENTATION.

  METHOD class_setup.
    go_environment = cl_cds_test_environment=>create( i_for_entity = 'ZI_TDP_TABLEOBJECTS' ).
  ENDMETHOD.


  METHOD class_teardown.
    go_environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    DATA lt_tables TYPE STANDARD TABLE OF ztdp_tab WITH EMPTY KEY.

    go_environment->clear_doubles( ).
    lt_tables = VALUE #( ( tabname   = 'ZTDP_DEMO_HDR'
                           name_stem = c_stem
                           tdp_level = zif_tdp_constants=>tdp_level-image ) ).
    go_environment->insert_test_data( lt_tables ).
  ENDMETHOD.


  METHOD assert_same_names.
    TRY.
        DATA(ls_expected) = NEW zcl_tdp_naming( is_prefixes = is_prefixes )->get_names( c_stem ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>fail( lx_tdp->get_text( ) ).
    ENDTRY.

    SELECT SINGLE LogTable, DptTable, HistoryTable, TransferClass, ViewState, ViewHistory
      FROM zi_tdp_tableobjects
      WHERE TableName = 'ZTDP_DEMO_HDR'
      INTO @DATA(ls_actual).

    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = ls_expected-log_table    act = ls_actual-LogTable ).
    cl_abap_unit_assert=>assert_equals( exp = ls_expected-dpt_table    act = ls_actual-DptTable ).
    cl_abap_unit_assert=>assert_equals( exp = ls_expected-his_table    act = ls_actual-HistoryTable ).
    cl_abap_unit_assert=>assert_equals( exp = ls_expected-amdp_class   act = ls_actual-TransferClass ).
    cl_abap_unit_assert=>assert_equals( exp = ls_expected-view_state   act = ls_actual-ViewState ).
    cl_abap_unit_assert=>assert_equals( exp = ls_expected-view_history act = ls_actual-ViewHistory ).
  ENDMETHOD.


  METHOD default_prefixes_without_row.
    " Ohne globale Einstellungen gelten ZDL_, ZDP_ und ZDH_
    assert_same_names( VALUE #( ) ).
  ENDMETHOD.


  METHOD default_prefixes_if_empty.
    DATA lt_global TYPE STANDARD TABLE OF ztdp_global WITH EMPTY KEY.

    lt_global = VALUE #( ( settings_id = zif_tdp_constants=>settings_id ) ).
    go_environment->insert_test_data( lt_global ).

    assert_same_names( VALUE #( ) ).
  ENDMETHOD.


  METHOD own_prefixes.
    DATA lt_global TYPE STANDARD TABLE OF ztdp_global WITH EMPTY KEY.

    lt_global = VALUE #( ( settings_id = zif_tdp_constants=>settings_id
                           prefix_log  = 'ZXL_'
                           prefix_dpt  = 'ZXP_'
                           prefix_his  = 'ZXH_' ) ).
    go_environment->insert_test_data( lt_global ).

    assert_same_names( VALUE #( log = 'ZXL_' dpt = 'ZXP_' his = 'ZXH_' ) ).
  ENDMETHOD.


  METHOD history_only_from_level_2.
    " Die Liste der Objekte liest die echten Einstellungen; hier zählt nur die Regel der View:
    " Für jede eingestellte Tabelle gibt es Historie und View darauf genau ab Stufe 2
    SELECT art~TableName, art~ArtifactKind, tab~tdp_level
      FROM zi_tdp_artifact AS art
      INNER JOIN ztdp_tab AS tab ON tab~tabname = art~TableName
      WHERE art~ArtifactKind IN ( 'H', 'W' )
      INTO TABLE @DATA(lt_history).
    LOOP AT lt_history INTO DATA(ls_history).
      cl_abap_unit_assert=>assert_true( act = xsdbool( ls_history-tdp_level >= zif_tdp_constants=>tdp_level-history )
                                        msg = |{ ls_history-TableName }: Historie in Stufe { ls_history-tdp_level }| ).
    ENDLOOP.

    SELECT COUNT(*) FROM ztdp_tab WHERE tdp_level >= @zif_tdp_constants=>tdp_level-history INTO @DATA(lv_tables).
    cl_abap_unit_assert=>assert_equals( exp = 2 * lv_tables act = lines( lt_history ) ).
  ENDMETHOD.

ENDCLASS.

"! Prüft die Auswahl der Gruppen aus den Jobparametern und die Fehlermeldung an den Job
CLASS ltc_job_groups DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CLASS-DATA go_environment TYPE REF TO if_osql_test_environment.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.

    "! Drei aktive Gruppen und eine inaktive
    METHODS setup.

    METHODS all_active_without_selection FOR TESTING.
    METHODS single_value_selects_one FOR TESTING.
    METHODS pattern_selects_matching FOR TESTING.
    METHODS inactive_group_is_never_run FOR TESTING.
    METHODS no_failure_no_exception FOR TESTING.
    METHODS first_failure_is_raised FOR TESTING.

ENDCLASS.


CLASS ltc_job_groups IMPLEMENTATION.

  METHOD class_setup.
    go_environment = cl_osql_test_environment=>create( VALUE #( ( 'ZTDP_GRP' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    go_environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    DATA lt_groups TYPE STANDARD TABLE OF ztdp_grp WITH EMPTY KEY.

    go_environment->clear_doubles( ).
    lt_groups = VALUE #( ( group_id = 'SD_ORDER' active = abap_true )
                         ( group_id = 'SD_DELIV' active = abap_true )
                         ( group_id = 'MM_STOCK' active = abap_true )
                         ( group_id = 'SD_OLD'   active = abap_false ) ).
    go_environment->insert_test_data( lt_groups ).
  ENDMETHOD.


  METHOD all_active_without_selection.
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zcl_tdp_job_groups=>ty_groups( ( 'MM_STOCK' ) ( 'SD_DELIV' ) ( 'SD_ORDER' ) )
      act = zcl_tdp_job_groups=>selected_groups( VALUE #( ) ) ).

    " Ein Parameter ohne Wert, wie ihn eine Vorlage ohne Vorschlag liefert, schränkt nicht ein
    cl_abap_unit_assert=>assert_equals(
      exp = 3
      act = lines( zcl_tdp_job_groups=>selected_groups( VALUE #(
              ( selname = zcl_tdp_job_groups=>c_parameter_group kind = if_apj_dt_exec_object=>select_option ) ) ) ) ).
  ENDMETHOD.


  METHOD single_value_selects_one.
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zcl_tdp_job_groups=>ty_groups( ( 'SD_ORDER' ) )
      act = zcl_tdp_job_groups=>selected_groups( VALUE #(
              ( selname = zcl_tdp_job_groups=>c_parameter_group kind = if_apj_dt_exec_object=>select_option
                sign = 'I' option = 'EQ' low = 'SD_ORDER' ) ) ) ).
  ENDMETHOD.


  METHOD pattern_selects_matching.
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zcl_tdp_job_groups=>ty_groups( ( 'SD_DELIV' ) ( 'SD_ORDER' ) )
      act = zcl_tdp_job_groups=>selected_groups( VALUE #(
              ( selname = zcl_tdp_job_groups=>c_parameter_group kind = if_apj_dt_exec_object=>select_option
                sign = 'I' option = 'CP' low = 'SD*' ) ) ) ).
  ENDMETHOD.


  METHOD inactive_group_is_never_run.
    cl_abap_unit_assert=>assert_initial(
      zcl_tdp_job_groups=>selected_groups( VALUE #(
        ( selname = zcl_tdp_job_groups=>c_parameter_group kind = if_apj_dt_exec_object=>select_option
          sign = 'I' option = 'EQ' low = 'SD_OLD' ) ) ) ).
  ENDMETHOD.


  METHOD no_failure_no_exception.
    TRY.
        zcl_tdp_job_groups=>raise_if_failed( VALUE #( ) ).
      CATCH cx_apj_rt_content INTO DATA(lx_job).
        cl_abap_unit_assert=>fail( lx_job->get_text( ) ).
    ENDTRY.
  ENDMETHOD.


  METHOD first_failure_is_raised.
    TRY.
        zcl_tdp_job_groups=>raise_if_failed( VALUE #(
          ( group_id = 'SD_ORDER' message_text = 'Konsistenzgruppe SD_ORDER ist durch einen anderen Lauf gesperrt' )
          ( group_id = 'MM_STOCK' message_text = 'Zweiter Fehler' ) ) ).
        cl_abap_unit_assert=>fail( 'Fehlgeschlagene Gruppe wurde nicht gemeldet' ).
      CATCH cx_apj_rt_content INTO DATA(lx_job).
        cl_abap_unit_assert=>assert_equals( exp = '045' act = lx_job->if_t100_message~t100key-msgno ).
        cl_abap_unit_assert=>assert_true( xsdbool( lx_job->get_text( ) CS 'SD_ORDER ist durch einen anderen Lauf gesperrt' ) ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

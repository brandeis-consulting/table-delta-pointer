"! Prüft die Lesefenster für Stand und Verlauf und die Ablehnung nicht lesbarer Stände
CLASS ltc_window DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CONSTANTS c_state_table TYPE ztdp_tabname VALUE 'ZTDP_DEMO_ITM'.
    CONSTANTS c_history_table TYPE ztdp_tabname VALUE 'ZTDP_DEMO_SCH'.

    CLASS-DATA go_environment TYPE REF TO if_osql_test_environment.

    DATA mo_cut TYPE REF TO zcl_tdp_window.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.

    "! Gruppe auf Batch 20; beide Tabellen aktiv seit Batch 5, Historie lesbar ab Batch 12
    METHODS setup.

    "! Setzt den Status einer der beiden Testtabellen um
    METHODS set_status
      IMPORTING
        iv_tabname TYPE ztdp_tabname
        iv_status  TYPE ztdp_status.

    METHODS state_window_up_to_last_batch FOR TESTING RAISING zcx_tdp.
    METHODS state_from_activation_is_ok FOR TESTING RAISING zcx_tdp.
    METHODS state_before_activation_fails FOR TESTING.
    METHODS history_window_within_limit FOR TESTING RAISING zcx_tdp.
    METHODS history_beyond_retention_fails FOR TESTING.
    METHODS history_needs_level_2 FOR TESTING.
    METHODS inactive_table_fails FOR TESTING.
    METHODS gap_status_fails FOR TESTING.
    METHODS unknown_table_fails FOR TESTING.

ENDCLASS.


CLASS ltc_window IMPLEMENTATION.

  METHOD class_setup.
    go_environment = cl_osql_test_environment=>create( VALUE #(
      ( 'ZTDP_TAB' ) ( 'ZTDP_STAT' ) ( 'ZTDP_CTL' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    go_environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    DATA lt_tables TYPE STANDARD TABLE OF ztdp_tab WITH EMPTY KEY.
    DATA lt_stat TYPE STANDARD TABLE OF ztdp_stat WITH EMPTY KEY.
    DATA lt_ctl TYPE STANDARD TABLE OF ztdp_ctl WITH EMPTY KEY.

    go_environment->clear_doubles( ).

    lt_tables = VALUE #( group_id = 'DEMO'
                         ( tabname = c_state_table   tdp_level = zif_tdp_constants=>tdp_level-state )
                         ( tabname = c_history_table tdp_level = zif_tdp_constants=>tdp_level-history ) ).
    go_environment->insert_test_data( lt_tables ).

    lt_stat = VALUE #( status = zif_tdp_constants=>status-active init_batch = 5
                       ( tabname = c_state_table   min_batch = 6 )
                       ( tabname = c_history_table min_batch = 12 ) ).
    go_environment->insert_test_data( lt_stat ).

    lt_ctl = VALUE #( ( group_id = 'DEMO' last_batch = 20 ) ).
    go_environment->insert_test_data( lt_ctl ).

    mo_cut = NEW #( ).
  ENDMETHOD.


  METHOD set_status.
    UPDATE ztdp_stat SET status = @iv_status WHERE tabname = @iv_tabname.
  ENDMETHOD.


  METHOD state_window_up_to_last_batch.
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zcl_tdp_window=>ty_window( batch_from = 17 batch_to = 20 )
      act = mo_cut->for_state( iv_tabname = c_state_table iv_from = 17 ) ).
  ENDMETHOD.


  METHOD state_from_activation_is_ok.
    " Der Stand bei der Aktivierung ist der früheste lesbare; ein neuer Abnehmer beginnt dort
    DATA(lv_start) = mo_cut->start_batch( c_state_table ).
    cl_abap_unit_assert=>assert_equals( exp = 5 act = lv_start ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zcl_tdp_window=>ty_window( batch_from = 5 batch_to = 20 )
      act = mo_cut->for_state( iv_tabname = c_state_table iv_from = lv_start ) ).
  ENDMETHOD.


  METHOD state_before_activation_fails.
    TRY.
        mo_cut->for_state( iv_tabname = c_state_table iv_from = 4 ).
        cl_abap_unit_assert=>fail( 'Stand vor der Aktivierung wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '029' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.


  METHOD history_window_within_limit.
    " Ältester lesbarer Batch ist 12; ein Abnehmer auf Stand 11 liest ab Batch 12
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zcl_tdp_window=>ty_window( batch_from = 11 batch_to = 20 )
      act = mo_cut->for_history( iv_tabname = c_history_table iv_from = 11 ) ).
  ENDMETHOD.


  METHOD history_beyond_retention_fails.
    " Ein Abnehmer auf Stand 10 bräuchte Batch 11, der schon bereinigt ist
    TRY.
        mo_cut->for_history( iv_tabname = c_history_table iv_from = 10 ).
        cl_abap_unit_assert=>fail( 'Stand außerhalb der Haltefrist wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '009' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.

    " Über die Delta-Pointer-Tabelle bleibt derselbe Stand lesbar
    TRY.
        cl_abap_unit_assert=>assert_equals(
          exp = VALUE zcl_tdp_window=>ty_window( batch_from = 10 batch_to = 20 )
          act = mo_cut->for_state( iv_tabname = c_history_table iv_from = 10 ) ).
      CATCH zcx_tdp INTO lx_tdp.
        cl_abap_unit_assert=>fail( lx_tdp->get_text( ) ).
    ENDTRY.
  ENDMETHOD.


  METHOD history_needs_level_2.
    TRY.
        mo_cut->for_history( iv_tabname = c_state_table iv_from = 17 ).
        cl_abap_unit_assert=>fail( 'Verlauf für eine Tabelle der Stufe 1 wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '028' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.


  METHOD inactive_table_fails.
    set_status( iv_tabname = c_state_table iv_status = zif_tdp_constants=>status-generated ).

    TRY.
        mo_cut->for_state( iv_tabname = c_state_table iv_from = 17 ).
        cl_abap_unit_assert=>fail( 'Nicht aktive Tabelle wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '008' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.


  METHOD gap_status_fails.
    set_status( iv_tabname = c_history_table iv_status = zif_tdp_constants=>status-gap ).

    TRY.
        mo_cut->for_history( iv_tabname = c_history_table iv_from = 17 ).
        cl_abap_unit_assert=>fail( 'Tabelle mit Lücke wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '008' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.


  METHOD unknown_table_fails.
    TRY.
        mo_cut->for_state( iv_tabname = 'ZTDP_NOT_SET_UP' iv_from = 0 ).
        cl_abap_unit_assert=>fail( 'Tabelle ohne Einstellungen wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '001' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

"! Prüft die Übersetzung von Haltefristen in Batch-Grenzen und die Bereinigung der Verwaltungsdaten.
"! Der Aufruf der generierten Klassen je Tabelle ist hier nicht abgedeckt: Die Gruppe im Test
"! hat keine aktive Tabelle.
CLASS ltc_cleanup DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CONSTANTS c_group TYPE ztdp_group VALUE 'UT_CLEANUP'.

    CLASS-DATA go_environment TYPE REF TO if_osql_test_environment.

    DATA mo_cut TYPE REF TO zcl_tdp_cleanup.
    DATA mv_now TYPE utclong.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.

    "! Gruppe mit vier Batches, festgeschrieben vor 40, 20, 10 und 1 Tagen
    METHODS setup.

    "! Zeitpunkt, der die angegebene Zahl von Tagen vor dem Stichzeitpunkt des Tests liegt
    METHODS days_ago
      IMPORTING
        iv_days       TYPE i
      RETURNING
        VALUE(rv_at)  TYPE utclong.

    "! Ersetzt die Haltefristen im Test: Laufprotokoll global, Historie und gelöschte Schlüssel
    "! an der einen eingestellten Tabelle der Gruppe
    METHODS set_retention
      IMPORTING
        iv_run TYPE ztdp_retention_days
        iv_his TYPE ztdp_retention_days
        iv_del TYPE ztdp_retention_days.

    METHODS expired_is_last_before_limit FOR TESTING.
    METHODS nothing_expired_gives_zero FOR TESTING.
    METHODS zero_days_means_keep FOR TESTING.
    METHODS run_removes_old_admin_data FOR TESTING.
    METHODS run_without_retention_keeps FOR TESTING.
    METHODS run_is_logged FOR TESTING.
    METHODS unknown_group_is_logged_error FOR TESTING.

ENDCLASS.


CLASS ltc_cleanup IMPLEMENTATION.

  METHOD class_setup.
    go_environment = cl_osql_test_environment=>create( VALUE #(
      ( 'ZTDP_GRP' ) ( 'ZTDP_TAB' ) ( 'ZTDP_STAT' ) ( 'ZTDP_BATCH' )
      ( 'ZTDP_RUN' ) ( 'ZTDP_RUN_T' ) ( 'ZTDP_GLOBAL' ) ( 'ZTDP_PFX' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    go_environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    DATA lt_groups TYPE STANDARD TABLE OF ztdp_grp WITH EMPTY KEY.
    DATA lt_batches TYPE STANDARD TABLE OF ztdp_batch WITH EMPTY KEY.
    DATA lt_runs TYPE STANDARD TABLE OF ztdp_run WITH EMPTY KEY.
    DATA lt_run_tables TYPE STANDARD TABLE OF ztdp_run_t WITH EMPTY KEY.

    go_environment->clear_doubles( ).
    mv_now = utclong_current( ).

    lt_groups = VALUE #( ( group_id = c_group active = abap_true ) ).
    go_environment->insert_test_data( lt_groups ).

    lt_batches = VALUE #( group_id = c_group
                          ( batch_no = 1 committed_at = days_ago( 40 ) )
                          ( batch_no = 2 committed_at = days_ago( 20 ) )
                          ( batch_no = 3 committed_at = days_ago( 10 ) )
                          ( batch_no = 4 committed_at = days_ago( 1 ) ) ).
    go_environment->insert_test_data( lt_batches ).

    " Ein alter und ein junger Lauf, jeweils mit einer Tabellenzeile
    lt_runs = VALUE #( group_id = c_group run_type = zif_tdp_constants=>run_type-transfer
                       ( run_id = '00000000000000000000000000000001' started_at = days_ago( 100 ) )
                       ( run_id = '00000000000000000000000000000002' started_at = days_ago( 10 ) ) ).
    go_environment->insert_test_data( lt_runs ).
    lt_run_tables = VALUE #( tabname = 'ZTDP_DEMO_ITM'
                             ( run_id = '00000000000000000000000000000001' )
                             ( run_id = '00000000000000000000000000000002' ) ).
    go_environment->insert_test_data( lt_run_tables ).

    set_retention( iv_run = 90 iv_his = 14 iv_del = 30 ).

    mo_cut = NEW #( ).
  ENDMETHOD.


  METHOD days_ago.
    rv_at = utclong_add( val  = mv_now
                         days = 0 - iv_days ).
  ENDMETHOD.


  METHOD set_retention.
    DATA lt_global TYPE STANDARD TABLE OF ztdp_global WITH EMPTY KEY.
    DATA lt_tables TYPE STANDARD TABLE OF ztdp_tab WITH EMPTY KEY.

    go_environment->get_double( 'ZTDP_GLOBAL' )->clear( ).
    go_environment->get_double( 'ZTDP_TAB' )->clear( ).

    lt_global = VALUE #( ( settings_id = zif_tdp_constants=>settings_id retention_run = iv_run ) ).
    go_environment->insert_test_data( lt_global ).

    " Die Tabelle ist eingestellt, aber nicht aktiv: Sie bestimmt nur, wie weit das
    " Batch-Verzeichnis zurückreichen muss
    lt_tables = VALUE #( ( tabname       = 'ZTDP_DEMO_ITM'
                           group_id      = c_group
                           name_stem     = 'DEMO_ITM'
                           tdp_level     = zif_tdp_constants=>tdp_level-history
                           retention_his = iv_his
                           retention_del = iv_del ) ).
    go_environment->insert_test_data( lt_tables ).
  ENDMETHOD.


  METHOD expired_is_last_before_limit.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = mo_cut->expired_batch( iv_group_id = c_group iv_days = 14 iv_now = mv_now ) ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = mo_cut->expired_batch( iv_group_id = c_group iv_days = 5 iv_now = mv_now ) ).
    " In 30 Tagen sind auch die jüngeren Batches abgelaufen
    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = mo_cut->expired_batch( iv_group_id = c_group iv_days = 14
                                                                     iv_now      = utclong_add( val = mv_now days = 30 ) ) ).
  ENDMETHOD.


  METHOD nothing_expired_gives_zero.
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = mo_cut->expired_batch( iv_group_id = c_group iv_days = 60 iv_now = mv_now ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = mo_cut->expired_batch( iv_group_id = 'UT_OTHER' iv_days = 5 iv_now = mv_now ) ).
  ENDMETHOD.


  METHOD zero_days_means_keep.
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = mo_cut->expired_batch( iv_group_id = c_group iv_days = 0 iv_now = mv_now ) ).
  ENDMETHOD.


  METHOD run_removes_old_admin_data.
    DATA(ls_run) = mo_cut->run( iv_group_id = c_group iv_now = mv_now ).

    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_result-success act = ls_run-run_result
                                        msg = ls_run-message_text ).
    " Ein Lauf mit seiner Tabellenzeile (älter als 90 Tage) und ein Batch (älter als 30 Tage)
    cl_abap_unit_assert=>assert_equals( exp = 3 act = ls_run-admin_deleted ).

    SELECT COUNT(*) FROM ztdp_run WHERE run_id = '00000000000000000000000000000001' INTO @DATA(lv_old_run).
    SELECT COUNT(*) FROM ztdp_run_t WHERE run_id = '00000000000000000000000000000001' INTO @DATA(lv_old_run_table).
    SELECT COUNT(*) FROM ztdp_run WHERE run_id = '00000000000000000000000000000002' INTO @DATA(lv_new_run).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = lv_old_run ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = lv_old_run_table ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lv_new_run ).

    " Das Batch-Verzeichnis reicht noch so weit zurück wie die längste Haltefrist (30 Tage)
    SELECT batch_no FROM ztdp_batch WHERE group_id = @c_group ORDER BY batch_no INTO TABLE @DATA(lt_batches).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( lt_batches ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lt_batches[ 1 ]-batch_no ).
  ENDMETHOD.


  METHOD run_without_retention_keeps.
    set_retention( iv_run = 0 iv_his = 0 iv_del = 0 ).

    DATA(ls_run) = mo_cut->run( iv_group_id = c_group iv_now = mv_now ).

    cl_abap_unit_assert=>assert_equals( exp = 0 act = ls_run-admin_deleted ).
    SELECT COUNT(*) FROM ztdp_batch WHERE group_id = @c_group INTO @DATA(lv_batches).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = lv_batches ).
  ENDMETHOD.


  METHOD run_is_logged.
    DATA(ls_run) = mo_cut->run( iv_group_id = c_group iv_now = mv_now ).

    SELECT SINGLE run_type, run_result, group_id FROM ztdp_run
      WHERE run_id = @ls_run-run_id
      INTO @DATA(ls_log).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_type-cleanup       act = ls_log-run_type ).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_result-success     act = ls_log-run_result ).
    cl_abap_unit_assert=>assert_equals( exp = c_group act = ls_log-group_id ).
  ENDMETHOD.


  METHOD unknown_group_is_logged_error.
    DATA(ls_run) = mo_cut->run( iv_group_id = 'UT_NOGROUP' iv_now = mv_now ).

    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_result-error act = ls_run-run_result ).
    cl_abap_unit_assert=>assert_not_initial( ls_run-message_text ).

    SELECT SINGLE run_result FROM ztdp_run
      WHERE run_id = @ls_run-run_id
      INTO @DATA(lv_result).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>run_result-error act = lv_result ).
    " Nichts wurde gelöscht
    SELECT COUNT(*) FROM ztdp_batch WHERE group_id = @c_group INTO @DATA(lv_batches).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = lv_batches ).
  ENDMETHOD.

ENDCLASS.

"! Prüft die Bewertung einer Tabelle. Das Einsammeln der Fakten und das Fortschreiben
"! des Status sind hier nicht abgedeckt; sie brauchen Trigger und generierte Objekte.
CLASS ltc_evaluate DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CONSTANTS:
      BEGIN OF c_light,
        red    TYPE ztdp_criticality VALUE 1,
        yellow TYPE ztdp_criticality VALUE 2,
        green  TYPE ztdp_criticality VALUE 3,
      END OF c_light.

    DATA mo_cut TYPE REF TO zcl_tdp_check.
    DATA mv_now TYPE utclong.

    METHODS setup.

    "! Tabelle der Stufe 2, bei der alles in Ordnung ist
    METHODS healthy
      RETURNING
        VALUE(rs_facts) TYPE zcl_tdp_check=>ty_facts.

    "! Zeitpunkt, der die angegebene Zahl von Minuten vor dem Prüfzeitpunkt des Tests liegt
    METHODS minutes_ago
      IMPORTING
        iv_minutes   TYPE i
      RETURNING
        VALUE(rv_at) TYPE utclong.

    "! Bewertet die Fakten und erwartet für die genannte Prüfung einen Satz mit dieser Ampel
    METHODS assert_light
      IMPORTING
        is_facts    TYPE zcl_tdp_check=>ty_facts
        iv_check_id TYPE ztdp_check_id
        iv_light    TYPE ztdp_criticality.

    "! Bewertet die Fakten und erwartet, dass die genannte Prüfung keinen Satz liefert
    METHODS assert_absent
      IMPORTING
        is_facts    TYPE zcl_tdp_check=>ty_facts
        iv_check_id TYPE ztdp_check_id.

    METHODS healthy_table_is_all_green FOR TESTING.
    METHODS missing_trigger_is_red FOR TESTING.
    METHODS missing_sequence_is_red FOR TESTING.
    METHODS missing_object_is_red FOR TESTING.
    METHODS field_list_differences FOR TESTING.
    METHODS transfer_overdue FOR TESTING.
    METHODS transfer_before_first_run FOR TESTING.
    METHODS backlog_over_threshold FOR TESTING.
    METHODS log_age_over_threshold FOR TESTING.
    METHODS history_beyond_retention FOR TESTING.
    METHODS batch_ahead_of_group_is_red FOR TESTING.
    METHODS cleanup_overdue FOR TESTING.
    METHODS failed_runs FOR TESTING.
    METHODS gap_and_error_status_are_red FOR TESTING.
    METHODS checks_without_basis_are_left FOR TESTING.

ENDCLASS.


CLASS ltc_evaluate IMPLEMENTATION.

  METHOD setup.
    mv_now = utclong_current( ).
    " Die Bewertung greift weder auf die Datenbankschicht noch auf das Dictionary zu
    mo_cut = NEW #( ).
  ENDMETHOD.


  METHOD minutes_ago.
    rv_at = utclong_add( val     = mv_now
                         minutes = 0 - iv_minutes ).
  ENDMETHOD.


  METHOD healthy.
    rs_facts = VALUE #(
      now             = mv_now
      settings        = VALUE #( tabname       = 'ZTDP_DEMO_SCH'
                                 tdp_level     = zif_tdp_constants=>tdp_level-history
                                 retention_his = 14
                                 retention_del = 90
                                 thr_backlog   = 1000
                                 thr_log_age   = 30 )
      interval_min    = 5
      cleanup_int_min = 1440
      stat            = VALUE #( tabname          = 'ZTDP_DEMO_SCH'
                                 status           = zif_tdp_constants=>status-active
                                 activated_at     = minutes_ago( 2880 )
                                 last_transfer_at = minutes_ago( 2 )
                                 last_cleanup_at  = minutes_ago( 600 ) )
      last_batch      = 20
      triggers_valid  = 3
      sequence_exists = abap_true
      has_counters    = abap_true
      counters        = VALUE #( log_rows      = 10
                                 log_oldest_at = minutes_ago( 1 )
                                 dpt_rows      = 500
                                 dpt_max_batch = 20
                                 his_rows      = 900
                                 his_min_batch = 12
                                 his_max_batch = 20 )
      oldest_history_at = minutes_ago( 3 * 1440 ) ).
  ENDMETHOD.


  METHOD assert_light.
    DATA(lt_results) = mo_cut->evaluate( is_facts ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( line_exists( lt_results[ check_id = iv_check_id ] ) )
                                      msg = |Prüfung { iv_check_id } fehlt| ).
    cl_abap_unit_assert=>assert_equals( exp = iv_light
                                        act = lt_results[ check_id = iv_check_id ]-criticality
                                        msg = |{ iv_check_id }: { lt_results[ check_id = iv_check_id ]-message_text }| ).
  ENDMETHOD.


  METHOD assert_absent.
    DATA(lt_results) = mo_cut->evaluate( is_facts ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( line_exists( lt_results[ check_id = iv_check_id ] ) )
                                       msg = |Prüfung { iv_check_id } sollte fehlen| ).
  ENDMETHOD.


  METHOD healthy_table_is_all_green.
    DATA(lt_results) = mo_cut->evaluate( healthy( ) ).

    cl_abap_unit_assert=>assert_equals( exp = 12 act = lines( lt_results ) ).
    LOOP AT lt_results INTO DATA(ls_result).
      cl_abap_unit_assert=>assert_equals( exp = c_light-green
                                          act = ls_result-criticality
                                          msg = |{ ls_result-check_id }: { ls_result-message_text }| ).
      cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_DEMO_SCH' act = ls_result-tabname ).
      cl_abap_unit_assert=>assert_not_initial( ls_result-message_text ).
      cl_abap_unit_assert=>assert_equals( exp = mv_now act = ls_result-checked_at ).
    ENDLOOP.
  ENDMETHOD.


  METHOD missing_trigger_is_red.
    DATA(ls_facts) = healthy( ).
    ls_facts-triggers_valid = 2.

    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-trigger iv_light = c_light-red ).
  ENDMETHOD.


  METHOD missing_sequence_is_red.
    DATA(ls_facts) = healthy( ).
    ls_facts-sequence_exists = abap_false.

    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-sequence iv_light = c_light-red ).
  ENDMETHOD.


  METHOD missing_object_is_red.
    DATA(ls_facts) = healthy( ).
    ls_facts-missing_object = 'ZCL_TDP_A_DEMO_SCH'.
    ls_facts-has_counters = abap_false.
    CLEAR ls_facts-counters.

    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-objects iv_light = c_light-red ).
    " Ohne Zähler gibt es keine Aussage zu Rückstand und Batch-Ständen
    assert_absent( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-backlog ).
    assert_absent( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-batch ).
  ENDMETHOD.


  METHOD field_list_differences.
    DATA(ls_facts) = healthy( ).
    ls_facts-new_fields = 1.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-fields iv_light = c_light-yellow ).

    ls_facts-missing_fields = 1.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-fields iv_light = c_light-red ).
  ENDMETHOD.


  METHOD transfer_overdue.
    DATA(ls_facts) = healthy( ).

    " Takt 5 Minuten: gelb über 15, rot über 50 Minuten
    ls_facts-stat-last_transfer_at = minutes_ago( 15 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_transfer iv_light = c_light-green ).
    ls_facts-stat-last_transfer_at = minutes_ago( 16 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_transfer iv_light = c_light-yellow ).
    ls_facts-stat-last_transfer_at = minutes_ago( 51 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_transfer iv_light = c_light-red ).
  ENDMETHOD.


  METHOD transfer_before_first_run.
    DATA(ls_facts) = healthy( ).
    CLEAR ls_facts-stat-last_transfer_at.

    " Seit der Aktivierung vor zwei Tagen lief nie eine Übertragung
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_transfer iv_light = c_light-red ).

    ls_facts-stat-activated_at = minutes_ago( 4 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_transfer iv_light = c_light-green ).
  ENDMETHOD.


  METHOD backlog_over_threshold.
    DATA(ls_facts) = healthy( ).

    ls_facts-counters-log_rows = 1000.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-backlog iv_light = c_light-green ).
    ls_facts-counters-log_rows = 1001.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-backlog iv_light = c_light-yellow ).
    ls_facts-counters-log_rows = 10001.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-backlog iv_light = c_light-red ).
  ENDMETHOD.


  METHOD log_age_over_threshold.
    DATA(ls_facts) = healthy( ).

    ls_facts-counters-log_oldest_at = minutes_ago( 31 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-log_age iv_light = c_light-yellow ).
    ls_facts-counters-log_oldest_at = minutes_ago( 301 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-log_age iv_light = c_light-red ).

    " Ein leeres Log ist in Ordnung
    CLEAR ls_facts-counters-log_oldest_at.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-log_age iv_light = c_light-green ).
  ENDMETHOD.


  METHOD history_beyond_retention.
    DATA(ls_facts) = healthy( ).

    " Haltefrist 14 Tage: gelb ab mehr als einem Tag darüber, rot ab mehr als sieben
    ls_facts-oldest_history_at = minutes_ago( 14 * 1440 + 600 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-history_age iv_light = c_light-green ).
    ls_facts-oldest_history_at = minutes_ago( 15 * 1440 + 60 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-history_age iv_light = c_light-yellow ).
    ls_facts-oldest_history_at = minutes_ago( 21 * 1440 + 60 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-history_age iv_light = c_light-red ).
  ENDMETHOD.


  METHOD batch_ahead_of_group_is_red.
    DATA(ls_facts) = healthy( ).
    ls_facts-counters-his_max_batch = 21.

    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-batch iv_light = c_light-red ).
  ENDMETHOD.


  METHOD cleanup_overdue.
    DATA(ls_facts) = healthy( ).

    " Takt täglich: gelb über zwei, rot über sieben Takten
    ls_facts-stat-last_cleanup_at = minutes_ago( 2 * 1440 + 10 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_cleanup iv_light = c_light-yellow ).
    ls_facts-stat-last_cleanup_at = minutes_ago( 7 * 1440 + 10 ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_cleanup iv_light = c_light-red ).
  ENDMETHOD.


  METHOD failed_runs.
    DATA(ls_facts) = healthy( ).

    ls_facts-failed_runs = 1.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-run_errors iv_light = c_light-yellow ).
    ls_facts-failed_runs = 3.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-run_errors iv_light = c_light-red ).
  ENDMETHOD.


  METHOD gap_and_error_status_are_red.
    DATA(ls_facts) = healthy( ).

    ls_facts-stat-status = zif_tdp_constants=>status-gap.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-status iv_light = c_light-red ).
    ls_facts-stat-status = zif_tdp_constants=>status-error.
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-status iv_light = c_light-red ).
  ENDMETHOD.


  METHOD checks_without_basis_are_left.
    DATA(ls_facts) = healthy( ).
    CLEAR: ls_facts-interval_min,
           ls_facts-cleanup_int_min,
           ls_facts-settings-thr_backlog,
           ls_facts-settings-thr_log_age,
           ls_facts-settings-retention_his.

    assert_absent( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_transfer ).
    assert_absent( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-last_cleanup ).
    assert_absent( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-backlog ).
    assert_absent( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-log_age ).
    assert_absent( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-history_age ).
    " Die übrigen Prüfungen gelten immer
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-trigger iv_light = c_light-green ).
    assert_light( is_facts = ls_facts iv_check_id = zcl_tdp_check=>c_check-batch iv_light = c_light-green ).
  ENDMETHOD.

ENDCLASS.

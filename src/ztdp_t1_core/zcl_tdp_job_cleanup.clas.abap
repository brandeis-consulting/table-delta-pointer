"! Anwendungsjob: setzt die Haltefristen der ausgewählten aktiven Konsistenzgruppen durch.
"! Scheitert eine Gruppe, laufen die übrigen trotzdem; der Job endet dann mit Fehler.
CLASS zcl_tdp_job_cleanup DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_apj_dt_exec_object.
    INTERFACES if_apj_rt_exec_object.

ENDCLASS.


CLASS zcl_tdp_job_cleanup IMPLEMENTATION.

  METHOD if_apj_dt_exec_object~get_parameters.
    zcl_tdp_job_groups=>get_parameters( IMPORTING et_parameter_def = et_parameter_def
                                                  et_parameter_val = et_parameter_val ).
  ENDMETHOD.


  METHOD if_apj_rt_exec_object~execute.
    DATA lt_failures TYPE zcl_tdp_job_groups=>ty_failures.

    DATA(lo_cleanup) = NEW zcl_tdp_cleanup( ).
    LOOP AT zcl_tdp_job_groups=>selected_groups( it_parameters ) INTO DATA(lv_group_id).
      DATA(ls_run) = lo_cleanup->run( lv_group_id ).
      IF ls_run-run_result = zif_tdp_constants=>run_result-error.
        APPEND VALUE #( group_id     = lv_group_id
                        message_text = ls_run-message_text ) TO lt_failures.
      ENDIF.
    ENDLOOP.

    zcl_tdp_job_groups=>raise_if_failed( lt_failures ).
  ENDMETHOD.

ENDCLASS.

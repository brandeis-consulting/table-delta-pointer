"! Liest den Tabellenstatus und führt die Aktion über EML aus.
"! Nichts wird festgeschrieben: Jeder Test endet mit ROLLBACK ENTITIES, deshalb läuft
"! kein Hintergrundprozess an. Die Übergabe in der Sicherungsphase prüft der Test nicht.
CLASS ltc_monitor DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    "! Quelltabelle, deren Status die Testdaten enthalten
    CONSTANTS c_table TYPE ztdp_tabname VALUE 'ZTDP_DEMO_HDR'.
    "! Gruppe der Quelltabelle in den Testdaten
    CONSTANTS c_group TYPE ztdp_group VALUE 'UT_GROUP'.

    "! Testumgebung, die die Datenbankzugriffe auf Testdaten umleitet
    CLASS-DATA go_environment TYPE REF TO if_osql_test_environment.

    "! Ersetzt die View des Monitors und die Statustabelle durch Testdoubles
    CLASS-METHODS class_setup.
    "! Baut die Testumgebung wieder ab
    CLASS-METHODS class_teardown.
    "! Stellt die Quelltabelle in den Testdaten auf Status Aktiv und leert die Vormerkungen
    METHODS setup.
    "! Verwirft alle Änderungen des Tests und leert die Vormerkungen
    METHODS teardown.

    "! Ersetzt die Testdaten durch die Quelltabelle mit dem angegebenen Status
    METHODS set_status
      IMPORTING
        iv_status TYPE ztdp_status.

    METHODS status_is_readable FOR TESTING.
    METHODS unknown_table_is_not_found FOR TESTING.
    METHODS check_is_queued_for_saving FOR TESTING.
    METHODS check_is_queued_once FOR TESTING.
    METHODS check_needs_capture FOR TESTING.

ENDCLASS.


CLASS ltc_monitor IMPLEMENTATION.

  METHOD class_setup.
    " Die View des RAP-Objekts und die Tabelle, aus der die Implementierung den Status liest
    go_environment = cl_osql_test_environment=>create( VALUE #( ( 'ZR_TDP_MONTABLE' ) ( 'ZTDP_STAT' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    go_environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    go_environment->clear_doubles( ).
    set_status( zif_tdp_constants=>status-active ).
    CLEAR lcl_buffer=>gt_check.
  ENDMETHOD.


  METHOD teardown.
    ROLLBACK ENTITIES.
    CLEAR lcl_buffer=>gt_check.
  ENDMETHOD.


  METHOD set_status.
    DATA lt_rows TYPE STANDARD TABLE OF zr_tdp_montable WITH EMPTY KEY.
    DATA lt_stat TYPE STANDARD TABLE OF ztdp_stat WITH EMPTY KEY.

    go_environment->clear_doubles( ).
    lt_rows = VALUE #( ( TableName = c_table
                         GroupId   = c_group
                         TdpLevel  = zif_tdp_constants=>tdp_level-image
                         Status    = iv_status
                         LastBatch = 28
                         LogRows   = 5 ) ).
    go_environment->insert_test_data( lt_rows ).
    lt_stat = VALUE #( ( tabname = c_table status = iv_status ) ).
    go_environment->insert_test_data( lt_stat ).
  ENDMETHOD.


  METHOD status_is_readable.
    READ ENTITIES OF zr_tdp_montable
      ENTITY TableStatus
        ALL FIELDS
        WITH VALUE #( ( TableName = c_table ) )
      RESULT DATA(lt_result)
      FAILED DATA(ls_failed).

    cl_abap_unit_assert=>assert_initial( ls_failed-tablestatus ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lt_result ) ).
    cl_abap_unit_assert=>assert_equals( exp = c_group act = lt_result[ 1 ]-GroupId ).
    cl_abap_unit_assert=>assert_equals( exp = 28 act = lt_result[ 1 ]-LastBatch ).
    cl_abap_unit_assert=>assert_equals( exp = 5 act = lt_result[ 1 ]-LogRows ).
  ENDMETHOD.


  METHOD unknown_table_is_not_found.
    READ ENTITIES OF zr_tdp_montable
      ENTITY TableStatus
        ALL FIELDS
        WITH VALUE #( ( TableName = 'ZTDP_NO_SUCH_TAB' ) )
      RESULT DATA(lt_result)
      FAILED DATA(ls_failed).

    cl_abap_unit_assert=>assert_initial( lt_result ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( ls_failed-tablestatus ) ).
    cl_abap_unit_assert=>assert_equals( exp = if_abap_behv=>cause-not_found
                                        act = ls_failed-tablestatus[ 1 ]-%fail-cause ).
  ENDMETHOD.


  METHOD check_is_queued_for_saving.
    MODIFY ENTITIES OF zr_tdp_montable
      ENTITY TableStatus
        EXECUTE checkNow
        FROM VALUE #( ( TableName = c_table ) )
      RESULT DATA(lt_result)
      FAILED DATA(ls_failed)
      REPORTED DATA(ls_reported).

    cl_abap_unit_assert=>assert_initial( ls_failed-tablestatus ).
    " Die Aktion selbst prüft nichts; sie merkt die Tabelle nur vor
    cl_abap_unit_assert=>assert_equals( exp = VALUE lcl_buffer=>ty_tabnames( ( c_table ) )
                                        act = lcl_buffer=>gt_check ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lt_result ) ).
    cl_abap_unit_assert=>assert_equals( exp = c_group act = lt_result[ 1 ]-%param-GroupId ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( ls_reported-tablestatus ) ).
    cl_abap_unit_assert=>assert_equals( exp = '050'
                                        act = ls_reported-tablestatus[ 1 ]-%msg->if_t100_message~t100key-msgno ).
  ENDMETHOD.


  METHOD check_is_queued_once.
    DO 2 TIMES.
      MODIFY ENTITIES OF zr_tdp_montable
        ENTITY TableStatus
          EXECUTE checkNow
          FROM VALUE #( ( TableName = c_table ) )
        FAILED DATA(ls_failed).
      cl_abap_unit_assert=>assert_initial( ls_failed-tablestatus ).
    ENDDO.

    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lcl_buffer=>gt_check ) ).
  ENDMETHOD.


  METHOD check_needs_capture.
    " Ohne Trigger gibt es nichts zu prüfen: Neu und Generiert sperren die Aktion
    set_status( zif_tdp_constants=>status-generated ).

    MODIFY ENTITIES OF zr_tdp_montable
      ENTITY TableStatus
        EXECUTE checkNow
        FROM VALUE #( ( TableName = c_table ) )
      FAILED DATA(ls_failed).

    cl_abap_unit_assert=>assert_not_initial( ls_failed-tablestatus ).
    cl_abap_unit_assert=>assert_initial( lcl_buffer=>gt_check ).

    " Aus dem Status Lücke heraus ist die Prüfung möglich
    set_status( zif_tdp_constants=>status-gap ).
    MODIFY ENTITIES OF zr_tdp_montable
      ENTITY TableStatus
        EXECUTE checkNow
        FROM VALUE #( ( TableName = c_table ) )
      FAILED ls_failed.
    cl_abap_unit_assert=>assert_initial( ls_failed-tablestatus ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lcl_buffer=>gt_check ) ).
  ENDMETHOD.

ENDCLASS.

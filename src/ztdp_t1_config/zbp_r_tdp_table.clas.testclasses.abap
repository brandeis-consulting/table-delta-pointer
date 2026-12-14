"! Spielt Entwurf, Vorbelegung, Feldvorschlag, Prüfungen und Aktionen über EML durch.
"! Nichts wird festgeschrieben: Jeder Test endet mit ROLLBACK ENTITIES, deshalb läuft auch
"! kein Hintergrundprozess an. Die Feldliste kommt aus dem echten Dictionary (nur lesend).
"! Die Prüfungen am Entwurf werden daran gemessen, ob er sich aktivieren lässt: Jedes ungültige
"! Szenario weicht in genau einem Punkt vom gültigen ab. Welche Meldung erscheint, zeigt
"! die Aktivierung über EML nicht; sie liefert nur eine allgemeine Meldung des Frameworks.
"! Änderungen am gespeicherten Stand laufen bis vor das Festschreiben (Simulation der Sicherung).
CLASS ltc_table DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    "! Nummern von Meldungen der Nachrichtenklasse ZTDP
    TYPES ty_numbers TYPE STANDARD TABLE OF symsgno WITH EMPTY KEY.

    "! Gruppe, die es in den Testdaten gibt
    CONSTANTS c_group TYPE ztdp_group VALUE 'UT_GROUP'.
    "! Tabelle ohne Einstellungen in den Testdaten
    CONSTANTS c_new_table TYPE ztdp_tabname VALUE 'ZTDP_DEMO_ITM'.
    "! Tabelle, die in den Testdaten schon eingestellt ist
    CONSTANTS c_saved_table TYPE ztdp_tabname VALUE 'ZTDP_DEMO_HDR'.

    "! Testumgebung, die die Datenbankzugriffe auf Testdaten umleitet
    CLASS-DATA go_environment TYPE REF TO if_osql_test_environment.

    "! Ersetzt die Views des RAP-Objekts und die direkt gelesenen Tabellen durch Testdoubles
    CLASS-METHODS class_setup.
    "! Baut die Testumgebung wieder ab
    CLASS-METHODS class_teardown.
    "! Füllt die Testdaten: eine Gruppe, das Präfix ZTDP_ und eine gespeicherte Tabelle im Status Generiert
    METHODS setup.
    "! Verwirft alle Änderungen des Tests und leert die Vormerkungen für die Sicherungsphase
    METHODS teardown.

    "! Legt einen Entwurf an und liefert, ob das gelang
    METHODS create_draft
      IMPORTING
        iv_tabname        TYPE ztdp_tabname
        iv_group_id       TYPE ztdp_group DEFAULT c_group
      RETURNING
        VALUE(rv_created) TYPE abap_bool.

    "! Setzt die Stufe im Entwurf der neuen Tabelle
    METHODS set_draft_level
      IMPORTING
        iv_level TYPE ztdp_level.

    "! Versucht, den Entwurf zu aktivieren, ohne festzuschreiben
    METHODS can_be_activated
      IMPORTING
        iv_tabname       TYPE ztdp_tabname
      RETURNING
        VALUE(rv_result) TYPE abap_bool.

    "! Spielt die Sicherung bis vor das Festschreiben durch
    "! @parameter ev_failed  | Die Sicherung wurde abgelehnt
    "! @parameter et_numbers | Nummern der Meldungen zu Tabelle und Feldern
    METHODS simulate_save
      EXPORTING
        ev_failed  TYPE abap_bool
        et_numbers TYPE ty_numbers.

    "! Ändert eine Feldeinstellung der gespeicherten Tabelle
    METHODS change_saved_field
      IMPORTING
        iv_transferred TYPE abap_bool DEFAULT abap_true
        iv_relevant    TYPE abap_bool DEFAULT abap_true.

    "! Setzt in den Testdaten den Status der gespeicherten Tabelle
    METHODS set_status
      IMPORTING
        iv_status TYPE ztdp_status.

    METHODS draft_gets_defaults FOR TESTING.
    METHODS draft_gets_field_list FOR TESTING.
    METHODS valid_draft_can_be_activated FOR TESTING.
    METHODS unknown_table_is_rejected FOR TESTING.
    METHODS unknown_group_is_rejected FOR TESTING.
    METHODS used_name_stem_is_rejected FOR TESTING.
    METHODS level_3_can_be_activated FOR TESTING.
    METHODS unknown_level_is_rejected FOR TESTING.
    METHODS history_needs_retention FOR TESTING.
    METHODS one_field_must_be_relevant FOR TESTING.
    METHODS action_is_queued_for_saving FOR TESTING.
    METHODS active_table_blocks_generate FOR TESTING.
    METHODS draft_has_no_actions FOR TESTING.
    METHODS level_change_outdates_objects FOR TESTING.
    METHODS transfer_change_outdates FOR TESTING.
    METHODS other_changes_keep_objects FOR TESTING.
    METHODS action_keeps_objects FOR TESTING.
    METHODS triggers_lock_level FOR TESTING.
    METHODS triggers_lock_fields FOR TESTING.

ENDCLASS.


CLASS ltc_table IMPLEMENTATION.

  METHOD class_setup.
    " Die Views des RAP-Objekts und die Tabellen, die die Implementierung direkt liest
    go_environment = cl_osql_test_environment=>create( VALUE #(
      ( 'ZR_TDP_TABLE' ) ( 'ZR_TDP_FIELD' ) ( 'ZTDP_TAB_D' ) ( 'ZTDP_FLD_D' )
      ( 'ZTDP_TAB' ) ( 'ZTDP_FLD' ) ( 'ZTDP_GRP' ) ( 'ZTDP_STAT' ) ( 'ZTDP_GLOBAL' ) ( 'ZTDP_PFX' ) ) ).
  ENDMETHOD.


  METHOD class_teardown.
    go_environment->destroy( ).
  ENDMETHOD.


  METHOD setup.
    DATA lt_groups TYPE STANDARD TABLE OF ztdp_grp WITH EMPTY KEY.
    DATA lt_prefixes TYPE STANDARD TABLE OF ztdp_pfx WITH EMPTY KEY.
    DATA lt_saved TYPE STANDARD TABLE OF zr_tdp_table WITH EMPTY KEY.
    DATA lt_saved_rows TYPE STANDARD TABLE OF ztdp_tab WITH EMPTY KEY.
    DATA lt_fields TYPE STANDARD TABLE OF zr_tdp_field WITH EMPTY KEY.
    DATA lt_field_rows TYPE STANDARD TABLE OF ztdp_fld WITH EMPTY KEY.

    go_environment->clear_doubles( ).

    lt_groups = VALUE #( ( group_id = c_group active = abap_true ) ).
    go_environment->insert_test_data( lt_groups ).
    lt_prefixes = VALUE #( ( prefix = 'ZTDP_' ) ).
    go_environment->insert_test_data( lt_prefixes ).

    " Eine gespeicherte Tabelle mit gültigen Einstellungen: einmal so, wie das RAP-Objekt sie liest,
    " einmal so, wie die Implementierung den bisherigen Stand aus der Datenbank liest
    lt_saved = VALUE #( ( TableName        = c_saved_table
                          GroupId          = c_group
                          NameStem         = 'DEMO_HDR'
                          TdpLevel         = zif_tdp_constants=>tdp_level-state
                          KeepDpt          = abap_true
                          RetentionHistory = 14
                          RetentionDeleted = 90
                          TriggerType      = zif_tdp_constants=>trigger_type-row
                          ErrorMode        = zif_tdp_constants=>error_mode-abort ) ).
    go_environment->insert_test_data( lt_saved ).
    lt_saved_rows = VALUE #( ( tabname   = c_saved_table
                               group_id  = c_group
                               name_stem = 'DEMO_HDR'
                               tdp_level = zif_tdp_constants=>tdp_level-state
                               keep_dpt  = abap_true ) ).
    go_environment->insert_test_data( lt_saved_rows ).

    lt_fields = VALUE #( TableName = c_saved_table IsTransferred = abap_true IsRelevant = abap_true
                         ( FieldName = 'CLIENT'   FieldPosition = 1 IsKey = abap_true )
                         ( FieldName = 'ORDER_ID' FieldPosition = 2 IsKey = abap_true )
                         ( FieldName = 'CUSTOMER' FieldPosition = 3 )
                         ( FieldName = 'NOTE'     FieldPosition = 8 ) ).
    go_environment->insert_test_data( lt_fields ).
    lt_field_rows = VALUE #( tabname = c_saved_table transfer = abap_true relevant = abap_true
                             ( fieldname = 'CLIENT'   field_pos = 1 is_key = abap_true )
                             ( fieldname = 'ORDER_ID' field_pos = 2 is_key = abap_true )
                             ( fieldname = 'CUSTOMER' field_pos = 3 )
                             ( fieldname = 'NOTE'     field_pos = 8 ) ).
    go_environment->insert_test_data( lt_field_rows ).

    set_status( zif_tdp_constants=>status-generated ).

    CLEAR lcl_requests=>gt_requests.
    CLEAR lcl_requests=>gt_outdated.
  ENDMETHOD.


  METHOD teardown.
    ROLLBACK ENTITIES.
    CLEAR lcl_requests=>gt_requests.
    CLEAR lcl_requests=>gt_outdated.
  ENDMETHOD.


  METHOD set_status.
    DATA lt_stat TYPE STANDARD TABLE OF ztdp_stat WITH EMPTY KEY.

    go_environment->get_double( 'ZTDP_STAT' )->clear( ).
    lt_stat = VALUE #( ( tabname = c_saved_table status = iv_status ) ).
    go_environment->insert_test_data( lt_stat ).
  ENDMETHOD.


  METHOD create_draft.
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        CREATE FIELDS ( TableName GroupId )
        WITH VALUE #( ( %cid      = 'NEW'
                        %is_draft = if_abap_behv=>mk-on
                        TableName = iv_tabname
                        GroupId   = iv_group_id ) )
      FAILED DATA(ls_failed)
      REPORTED DATA(ls_reported) ##NEEDED
      MAPPED DATA(ls_mapped) ##NEEDED.
    rv_created = xsdbool( ls_failed-table IS INITIAL ).
  ENDMETHOD.


  METHOD set_draft_level.
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        UPDATE FIELDS ( TdpLevel )
        WITH VALUE #( ( %is_draft = if_abap_behv=>mk-on TableName = c_new_table TdpLevel = iv_level ) )
      FAILED DATA(ls_failed).
    cl_abap_unit_assert=>assert_initial( ls_failed-table ).
  ENDMETHOD.


  METHOD can_be_activated.
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        EXECUTE Activate
        FROM VALUE #( ( %cid = 'ACTIVATE' TableName = iv_tabname ) )
      FAILED DATA(ls_failed)
      REPORTED DATA(ls_reported) ##NEEDED.
    rv_result = xsdbool( ls_failed-table IS INITIAL AND ls_failed-field IS INITIAL ).
  ENDMETHOD.


  METHOD simulate_save.
    COMMIT ENTITIES IN SIMULATION MODE
      RESPONSE OF zr_tdp_table
        FAILED DATA(ls_failed)
        REPORTED DATA(ls_reported).

    ev_failed = xsdbool( ls_failed-table IS NOT INITIAL OR ls_failed-field IS NOT INITIAL ).
    et_numbers = VALUE #(
      ( LINES OF VALUE ty_numbers( FOR ls_table IN ls_reported-table WHERE ( %msg IS BOUND )
                                   ( ls_table-%msg->if_t100_message~t100key-msgno ) ) )
      ( LINES OF VALUE ty_numbers( FOR ls_field IN ls_reported-field WHERE ( %msg IS BOUND )
                                   ( ls_field-%msg->if_t100_message~t100key-msgno ) ) ) ).
  ENDMETHOD.


  METHOD change_saved_field.
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Field
        UPDATE FIELDS ( IsTransferred IsRelevant )
        WITH VALUE #( ( TableName     = c_saved_table
                        FieldName     = 'NOTE'
                        IsTransferred = iv_transferred
                        IsRelevant    = iv_relevant ) )
      FAILED DATA(ls_failed).
    cl_abap_unit_assert=>assert_initial( ls_failed-field ).
  ENDMETHOD.


  METHOD draft_gets_defaults.
    cl_abap_unit_assert=>assert_true( create_draft( c_new_table ) ).

    READ ENTITIES OF zr_tdp_table
      ENTITY Table
        ALL FIELDS
        WITH VALUE #( ( %is_draft = if_abap_behv=>mk-on TableName = c_new_table ) )
      RESULT DATA(lt_tables).

    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lt_tables ) ).
    DATA(ls_table) = lt_tables[ 1 ].
    " Das Präfix ZTDP_ wird für den Namensstamm entfernt
    cl_abap_unit_assert=>assert_equals( exp = 'DEMO_ITM' act = ls_table-NameStem ).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>tdp_level-state act = ls_table-TdpLevel ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = ls_table-KeepDpt ).
    cl_abap_unit_assert=>assert_equals( exp = 14 act = ls_table-RetentionHistory ).
    cl_abap_unit_assert=>assert_equals( exp = 90 act = ls_table-RetentionDeleted ).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>trigger_type-row act = ls_table-TriggerType ).
    cl_abap_unit_assert=>assert_equals( exp = zif_tdp_constants=>error_mode-abort act = ls_table-ErrorMode ).
    cl_abap_unit_assert=>assert_equals( exp = 1000000 act = ls_table-ThresholdBacklog ).
    cl_abap_unit_assert=>assert_equals( exp = 30 act = ls_table-ThresholdLogAge ).
  ENDMETHOD.


  METHOD draft_gets_field_list.
    create_draft( c_new_table ).

    READ ENTITIES OF zr_tdp_table
      ENTITY Table BY \_Field
        ALL FIELDS
        WITH VALUE #( ( %is_draft = if_abap_behv=>mk-on TableName = c_new_table ) )
      RESULT DATA(lt_fields).
    SORT lt_fields BY FieldPosition.

    cl_abap_unit_assert=>assert_equals( exp = 7 act = lines( lt_fields ) ).
    cl_abap_unit_assert=>assert_equals( exp = 'CLIENT' act = lt_fields[ 1 ]-FieldName ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lt_fields[ 1 ]-IsKey ).
    cl_abap_unit_assert=>assert_equals( exp = 'ITEM_TEXT' act = lt_fields[ 7 ]-FieldName ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lt_fields[ 7 ]-IsKey ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lt_fields[ 7 ]-IsTransferred ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lt_fields[ 7 ]-IsRelevant ).
  ENDMETHOD.


  METHOD valid_draft_can_be_activated.
    create_draft( c_new_table ).

    cl_abap_unit_assert=>assert_true( can_be_activated( c_new_table ) ).
  ENDMETHOD.


  METHOD unknown_table_is_rejected.
    create_draft( 'ZTDP_NO_SUCH_TAB' ).

    cl_abap_unit_assert=>assert_false( can_be_activated( 'ZTDP_NO_SUCH_TAB' ) ).
  ENDMETHOD.


  METHOD unknown_group_is_rejected.
    create_draft( iv_tabname = c_new_table iv_group_id = 'UT_NOGROUP' ).

    cl_abap_unit_assert=>assert_false( can_be_activated( c_new_table ) ).
  ENDMETHOD.


  METHOD used_name_stem_is_rejected.
    create_draft( c_new_table ).
    " Der Namensstamm der gespeicherten Tabelle
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        UPDATE FIELDS ( NameStem )
        WITH VALUE #( ( %is_draft = if_abap_behv=>mk-on TableName = c_new_table NameStem = 'DEMO_HDR' ) )
      FAILED DATA(ls_failed) ##NEEDED.

    cl_abap_unit_assert=>assert_false( can_be_activated( c_new_table ) ).
  ENDMETHOD.


  METHOD level_3_can_be_activated.
    " Das Abbild ist zulässig; die Haltefrist der Historie ist mit 14 Tagen vorbelegt
    create_draft( c_new_table ).
    set_draft_level( zif_tdp_constants=>tdp_level-image ).

    cl_abap_unit_assert=>assert_true( can_be_activated( c_new_table ) ).
  ENDMETHOD.


  METHOD unknown_level_is_rejected.
    create_draft( c_new_table ).
    set_draft_level( '4' ).

    cl_abap_unit_assert=>assert_false( can_be_activated( c_new_table ) ).
  ENDMETHOD.


  METHOD history_needs_retention.
    " Gilt ab Stufe 2, also auch für das Abbild
    create_draft( c_new_table ).
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        UPDATE FIELDS ( TdpLevel RetentionHistory )
        WITH VALUE #( ( %is_draft        = if_abap_behv=>mk-on
                        TableName        = c_new_table
                        TdpLevel         = zif_tdp_constants=>tdp_level-history
                        RetentionHistory = 0 ) )
      FAILED DATA(ls_failed) ##NEEDED.

    cl_abap_unit_assert=>assert_false( can_be_activated( c_new_table ) ).

    set_draft_level( zif_tdp_constants=>tdp_level-image ).
    cl_abap_unit_assert=>assert_false( can_be_activated( c_new_table ) ).

    " Mit Haltefrist ist die Stufe zulässig
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        UPDATE FIELDS ( TdpLevel RetentionHistory )
        WITH VALUE #( ( %is_draft        = if_abap_behv=>mk-on
                        TableName        = c_new_table
                        TdpLevel         = zif_tdp_constants=>tdp_level-history
                        RetentionHistory = 14 ) )
      FAILED ls_failed.
    cl_abap_unit_assert=>assert_true( can_be_activated( c_new_table ) ).
  ENDMETHOD.


  METHOD one_field_must_be_relevant.
    create_draft( c_new_table ).
    READ ENTITIES OF zr_tdp_table
      ENTITY Table BY \_Field
        FIELDS ( FieldName )
        WITH VALUE #( ( %is_draft = if_abap_behv=>mk-on TableName = c_new_table ) )
      RESULT DATA(lt_fields).
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Field
        UPDATE FIELDS ( IsRelevant )
        WITH VALUE #( FOR ls_field IN lt_fields ( %tky = ls_field-%tky IsRelevant = abap_false ) )
      FAILED DATA(ls_failed) ##NEEDED.

    cl_abap_unit_assert=>assert_false( can_be_activated( c_new_table ) ).
  ENDMETHOD.


  METHOD action_is_queued_for_saving.
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        EXECUTE generateObjects
        FROM VALUE #( ( TableName = c_saved_table ) )
      RESULT DATA(lt_result)
      FAILED DATA(ls_failed)
      REPORTED DATA(ls_reported).

    cl_abap_unit_assert=>assert_initial( ls_failed-table ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lt_result ) ).
    " Die Aktion selbst generiert nichts; sie trägt nur die Anforderung ein
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE lcl_requests=>ty_requests( ( action = zcl_tdp_action=>c_action-generate tabname = c_saved_table ) )
      act = lcl_requests=>gt_requests ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( ls_reported-table ) ).
    cl_abap_unit_assert=>assert_equals( exp = '050'
                                        act = ls_reported-table[ 1 ]-%msg->if_t100_message~t100key-msgno ).
  ENDMETHOD.


  METHOD active_table_blocks_generate.
    set_status( zif_tdp_constants=>status-active ).

    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        EXECUTE generateObjects
        FROM VALUE #( ( TableName = c_saved_table ) )
      FAILED DATA(ls_failed).

    cl_abap_unit_assert=>assert_not_initial( ls_failed-table ).
    cl_abap_unit_assert=>assert_initial( lcl_requests=>gt_requests ).

    " Deaktivieren ist dagegen möglich
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        EXECUTE deactivateCapture
        FROM VALUE #( ( TableName = c_saved_table ) )
      FAILED ls_failed.
    cl_abap_unit_assert=>assert_initial( ls_failed-table ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lcl_requests=>gt_requests ) ).
  ENDMETHOD.


  METHOD draft_has_no_actions.
    create_draft( c_new_table ).

    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        EXECUTE generateObjects
        FROM VALUE #( ( %is_draft = if_abap_behv=>mk-on TableName = c_new_table ) )
      FAILED DATA(ls_failed).

    cl_abap_unit_assert=>assert_not_initial( ls_failed-table ).
    cl_abap_unit_assert=>assert_initial( lcl_requests=>gt_requests ).
  ENDMETHOD.


  METHOD level_change_outdates_objects.
    " Stufe 3 verlangt die Historie mit Feldwerten; die generierten Objekte passen nicht mehr.
    " Die Vormerkung selbst räumt das Framework nach der Simulation ab; sichtbar bleibt die Meldung.
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        UPDATE FIELDS ( TdpLevel )
        WITH VALUE #( ( TableName = c_saved_table TdpLevel = zif_tdp_constants=>tdp_level-image ) )
      FAILED DATA(ls_failed).
    cl_abap_unit_assert=>assert_initial( ls_failed-table ).

    simulate_save( IMPORTING ev_failed  = DATA(lv_failed)
                             et_numbers = DATA(lt_numbers) ).

    cl_abap_unit_assert=>assert_false( lv_failed ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE ty_numbers( ( CONV #( '055' ) ) ) act = lt_numbers ).
  ENDMETHOD.


  METHOD transfer_change_outdates.
    " Ein Feld weniger in der Delta-View und im Abbild
    change_saved_field( iv_transferred = abap_false ).

    simulate_save( IMPORTING ev_failed  = DATA(lv_failed)
                             et_numbers = DATA(lt_numbers) ).

    cl_abap_unit_assert=>assert_false( lv_failed ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE ty_numbers( ( CONV #( '055' ) ) ) act = lt_numbers ).
  ENDMETHOD.


  METHOD other_changes_keep_objects.
    " Haltefrist und Änderungsrelevanz stehen nicht in den generierten Objekten
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        UPDATE FIELDS ( RetentionHistory )
        WITH VALUE #( ( TableName = c_saved_table RetentionHistory = 30 ) )
      FAILED DATA(ls_failed).
    cl_abap_unit_assert=>assert_initial( ls_failed-table ).
    change_saved_field( iv_relevant = abap_false ).

    simulate_save( IMPORTING ev_failed  = DATA(lv_failed)
                             et_numbers = DATA(lt_numbers) ).

    cl_abap_unit_assert=>assert_false( lv_failed ).
    cl_abap_unit_assert=>assert_initial( lt_numbers ).
  ENDMETHOD.


  METHOD action_keeps_objects.
    " Die Aktion berührt den Satz, damit die Sicherungsphase läuft; das ist keine Änderung der Einstellungen
    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        EXECUTE activateCapture
        FROM VALUE #( ( TableName = c_saved_table ) )
      FAILED DATA(ls_failed).
    cl_abap_unit_assert=>assert_initial( ls_failed-table ).

    simulate_save( IMPORTING ev_failed  = DATA(lv_failed)
                             et_numbers = DATA(lt_numbers) ).

    cl_abap_unit_assert=>assert_false( lv_failed ).
    cl_abap_unit_assert=>assert_initial( lt_numbers ).
  ENDMETHOD.


  METHOD triggers_lock_level.
    " Aus dem Status Lücke heraus darf nicht mit geänderter Stufe aktiviert werden
    set_status( zif_tdp_constants=>status-gap ).

    MODIFY ENTITIES OF zr_tdp_table
      ENTITY Table
        UPDATE FIELDS ( TdpLevel )
        WITH VALUE #( ( TableName = c_saved_table TdpLevel = zif_tdp_constants=>tdp_level-history ) )
      FAILED DATA(ls_failed).
    simulate_save( IMPORTING ev_failed  = DATA(lv_failed)
                             et_numbers = DATA(lt_numbers) ).

    " Entweder weist schon die Feldsteuerung die Änderung ab oder die Prüfung beim Sichern
    IF ls_failed-table IS INITIAL.
      cl_abap_unit_assert=>assert_true( lv_failed ).
      cl_abap_unit_assert=>assert_table_contains( line = CONV symsgno( '056' ) table = lt_numbers ).
    ENDIF.
  ENDMETHOD.


  METHOD triggers_lock_fields.
    set_status( zif_tdp_constants=>status-active ).

    " Die Änderungsrelevanz steht im Trigger
    change_saved_field( iv_relevant = abap_false ).
    simulate_save( IMPORTING ev_failed  = DATA(lv_failed)
                             et_numbers = DATA(lt_numbers) ).

    cl_abap_unit_assert=>assert_true( lv_failed ).
    cl_abap_unit_assert=>assert_table_contains( line = CONV symsgno( '056' ) table = lt_numbers ).
  ENDMETHOD.

ENDCLASS.

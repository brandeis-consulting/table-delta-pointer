"! Tier 2: Datenbankobjekte außerhalb des Dictionary (Sequenz, Trigger) per ADBC.
"! Einzige Stelle des Table Delta Pointer mit nativem SQL für DDL und Katalogzugriff.
"! Die Klasse baut das SQL selbst aus beschreibenden Angaben; sie führt kein von außen
"! übergebenes SQL aus. Jeder Name wird geprüft (SAFE_NAME, über CL_ABAP_DYN_PRG), die Werte
"! der Katalogabfragen werden gebunden. Der Recordmode steht als festes Literal aus den
"! Konstanten im Triggertext.
"! Bezug über ZCL_TDP_DB_FACTORY=>GET_DB.
CLASS zcl_tdp_db DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_tdp_db.

  PRIVATE SECTION.
    TYPES:
      "! Geprüfte Namen einer Triggerbeschreibung
      BEGIN OF ty_safe_spec,
        "! Quelltabelle
        tabname         TYPE string,
        "! Logtabelle, in die die Trigger schreiben
        log_table       TYPE string,
        trigger_insert  TYPE string,
        trigger_update  TYPE string,
        trigger_delete  TYPE string,
        "! Schlüsselfelder der Quelltabelle in Schlüsselreihenfolge
        key_fields      TYPE string_table,
        "! Felder, deren Änderung erfasst wird; leer bedeutet alle Felder
        relevant_fields TYPE string_table,
        "! Felder des Abbilds; leer außerhalb von Stufe 3
        image_fields    TYPE string_table,
        "! Stufe 3: Die Trigger schreiben die Felder des Abbilds mit
        with_image      TYPE abap_bool,
      END OF ty_safe_spec.

    "! Eigene Datenbankverbindung für DDL, damit die Transaktion des Aufrufers unberührt bleibt
    CONSTANTS c_ddl_connection TYPE dbcon-con_name VALUE 'R/3*ZTDP'.

    "! Prüft einen Namen und liefert ihn für die Verwendung in SQL zurück
    "! @parameter iv_name | Name einer Tabelle, eines Felds, eines Triggers oder der Sequenz
    "! @parameter rv_name | Der geprüfte Name
    "! @raising zcx_tdp | Der Name ist leer oder enthält unzulässige Zeichen
    METHODS safe_name
      IMPORTING
        iv_name        TYPE clike
      RETURNING
        VALUE(rv_name) TYPE string
      RAISING
        zcx_tdp.

    "! Prüft jeden Namen einer Liste wie SAFE_NAME
    "! @parameter it_names | Feldnamen
    "! @parameter rt_names | Die geprüften Namen in derselben Reihenfolge
    "! @raising zcx_tdp | Ein Name ist leer oder enthält unzulässige Zeichen
    METHODS safe_names
      IMPORTING
        it_names        TYPE zif_tdp_db=>ty_fieldnames
      RETURNING
        VALUE(rt_names) TYPE string_table
      RAISING
        zcx_tdp.

    "! Prüft alle Namen einer Triggerbeschreibung und lehnt nicht unterstützte Einstellungen ab.
    "! Die Felder des Abbilds bleiben nur in Stufe 3, ohne Schlüsselfelder und ohne Doppelte.
    "! @parameter is_spec | Beschreibung der Trigger, wie der Aufrufer sie übergibt
    "! @parameter rs_safe | Dieselben Angaben mit geprüften Namen
    "! @raising zcx_tdp | Unzulässiger Name, keine Schlüsselfelder, Statement-Trigger
    "!                    oder Schlucken von Fehlern verlangt
    METHODS safe_spec
      IMPORTING
        is_spec        TYPE zif_tdp_db=>ty_trigger_spec
      RETURNING
        VALUE(rs_safe) TYPE ty_safe_spec
      RAISING
        zcx_tdp.

    "! INSERT in die Logtabelle aus einer Übergangsvariablen des Triggers.
    "! In Stufe 3 gehören die Felder des Abbilds dazu, mit den Werten derselben Variablen.
    "! @parameter is_safe       | Geprüfte Triggerbeschreibung
    "! @parameter iv_row        | Übergangsvariable: n für die neue, o für die alte Zeile
    "! @parameter iv_recordmode | Recordmode, den der Logsatz erhält
    "! @parameter rv_sql        | INSERT-Anweisung mit abschließendem Semikolon
    "! @raising zcx_tdp | Der Name der Sequenz ist unzulässig
    METHODS log_insert
      IMPORTING
        is_safe       TYPE ty_safe_spec
        iv_row        TYPE string
        iv_recordmode TYPE ztdp_recordmode
      RETURNING
        VALUE(rv_sql) TYPE string
      RAISING
        zcx_tdp.

    "! Führt DDL-Anweisungen nacheinander über die eigene Datenbankverbindung aus
    "! und schließt mit einem Commit auf dieser Verbindung ab
    "! @parameter it_statements | Anweisungen in der Reihenfolge der Ausführung
    "! @raising zcx_tdp | SQL-Fehler; die Verbindung wird vorher geschlossen
    METHODS execute_ddl
      IMPORTING
        it_statements TYPE string_table
      RAISING
        zcx_tdp.

    "! Prüft im Datenbankkatalog, ob es im Schema des Systems einen Trigger dieses Namens gibt
    "! @parameter iv_name   | Bereits geprüfter Name des Triggers
    "! @parameter rv_exists | Der Trigger ist vorhanden
    "! @raising zcx_tdp | SQL-Fehler beim Lesen des Katalogs
    METHODS trigger_exists
      IMPORTING
        iv_name          TYPE string
      RETURNING
        VALUE(rv_exists) TYPE abap_bool
      RAISING
        zcx_tdp.

    "! Rollt eine Verbindung nach einem Fehler zurück und schließt sie.
    "! Ein Folgefehler dabei wird nicht gemeldet.
    "! @parameter io_connection | Verbindung; darf ungebunden sein
    METHODS close_quietly
      IMPORTING
        io_connection TYPE REF TO cl_sql_connection.

    "! Schließt die Ergebnismenge einer Katalogabfrage nach einem Fehler.
    "! Ein Folgefehler dabei wird nicht gemeldet.
    "! @parameter io_result | Ergebnismenge; darf ungebunden sein
    METHODS close_result_quietly
      IMPORTING
        io_result TYPE REF TO cl_sql_result_set.

    "! Setzt einen SQL-Fehler in die Ausnahme des Table Delta Pointer um (Nachricht 003)
    "! @parameter ix_sql       | Ausnahme aus ADBC mit SQL-Code und Meldung der Datenbank
    "! @parameter ro_exception | Ausnahme zum Auslösen; die ursprüngliche hängt als Vorgänger an
    METHODS sql_error
      IMPORTING
        ix_sql              TYPE REF TO cx_sql_exception
      RETURNING
        VALUE(ro_exception) TYPE REF TO zcx_tdp.

    "! Setzt einen Fehler bei der Parameterübergabe an ADBC in die Ausnahme
    "! des Table Delta Pointer um (Nachricht 003)
    "! @parameter ix_parameter | Ausnahme aus ADBC
    "! @parameter ro_exception | Ausnahme zum Auslösen; die ursprüngliche hängt als Vorgänger an
    METHODS adbc_error
      IMPORTING
        ix_parameter        TYPE REF TO cx_parameter_invalid
      RETURNING
        VALUE(ro_exception) TYPE REF TO zcx_tdp.

ENDCLASS.


CLASS zcl_tdp_db IMPLEMENTATION.

  METHOD zif_tdp_db~sequence_exists.
    DATA lv_count TYPE i.
    DATA lo_result TYPE REF TO cl_sql_result_set.

    DATA(lv_name) = CONV string( zcl_tdp_naming=>c_sequence ).
    TRY.
        DATA(lo_statement) = NEW cl_sql_statement( ).
        lo_statement->set_param( REF #( lv_name ) ).
        lo_result = lo_statement->execute_query(
          `SELECT COUNT(*) FROM SEQUENCES WHERE SCHEMA_NAME = CURRENT_SCHEMA AND SEQUENCE_NAME = ?` ) ##NO_TEXT.
        lo_result->set_param( REF #( lv_count ) ).
        lo_result->next( ).
        lo_result->close( ).
      CATCH cx_sql_exception INTO DATA(lx_sql).
        close_result_quietly( lo_result ).
        RAISE EXCEPTION sql_error( lx_sql ).
      CATCH cx_parameter_invalid INTO DATA(lx_parameter).
        close_result_quietly( lo_result ).
        RAISE EXCEPTION adbc_error( lx_parameter ).
    ENDTRY.
    rv_exists = xsdbool( lv_count > 0 ).
  ENDMETHOD.


  METHOD zif_tdp_db~ensure_sequence.
    IF zif_tdp_db~sequence_exists( ) = abap_true.
      RETURN.
    ENDIF.
    execute_ddl( VALUE #(
      ( |CREATE SEQUENCE "{ safe_name( zcl_tdp_naming=>c_sequence ) }" START WITH 1 INCREMENT BY 1 NO CYCLE| ) ) ) ##NO_TEXT.
  ENDMETHOD.


  METHOD zif_tdp_db~build_trigger_statements.
    DATA(ls_safe) = safe_spec( is_spec ).

    " INSERT: neuer Schlüssel, in Stufe 3 mit den neuen Werten
    APPEND |CREATE TRIGGER "{ ls_safe-trigger_insert }" AFTER INSERT ON "{ ls_safe-tabname }"\n| &&
           |REFERENCING NEW ROW AS n FOR EACH ROW\n| &&
           |BEGIN\n| &&
           |  { log_insert( is_safe = ls_safe iv_row = `n` iv_recordmode = zif_tdp_constants=>recordmode-created ) }\n| &&
           |END;| TO rt_statements ##NO_TEXT.

    " UPDATE: ändert sich der Schlüssel, zählt das als Löschen des alten und Anlegen des neuen
    DATA(lv_key_changed) = concat_lines_of(
                             table = VALUE string_table( FOR lv_key IN ls_safe-key_fields
                                                         ( |:o."{ lv_key }" <> :n."{ lv_key }"| ) )
                             sep   = ` OR ` ) ##NO_TEXT.
    DATA(lv_update_of) = ``.
    IF ls_safe-relevant_fields IS NOT INITIAL.
      " Schlüsselfelder gehören immer dazu, sonst bliebe eine Schlüsseländerung unbemerkt
      DATA(lt_of) = VALUE string_table( FOR lv_key IN ls_safe-key_fields ( |"{ lv_key }"| ) ).
      LOOP AT ls_safe-relevant_fields INTO DATA(lv_field).
        IF NOT line_exists( ls_safe-key_fields[ table_line = lv_field ] ).
          APPEND |"{ lv_field }"| TO lt_of.
        ENDIF.
      ENDLOOP.
      lv_update_of = | OF { concat_lines_of( table = lt_of sep = `, ` ) }| ##NO_TEXT.
    ENDIF.

    " Ohne Schlüsseländerung: in Stufe 1 und 2 ein Satz C, in Stufe 3 erst das Before-Image
    " mit den alten, dann das After-Image mit den neuen Werten. Die Sequenz hält die Reihenfolge.
    DATA(lv_changed) = COND string(
      WHEN ls_safe-with_image = abap_true
      THEN |    { log_insert( is_safe = ls_safe iv_row = `o` iv_recordmode = zif_tdp_constants=>recordmode-before_image ) }\n| &&
           |    { log_insert( is_safe = ls_safe iv_row = `n` iv_recordmode = zif_tdp_constants=>recordmode-after_image ) }\n|
      ELSE |    { log_insert( is_safe = ls_safe iv_row = `n` iv_recordmode = zif_tdp_constants=>recordmode-changed ) }\n| ).

    APPEND |CREATE TRIGGER "{ ls_safe-trigger_update }" AFTER UPDATE{ lv_update_of } ON "{ ls_safe-tabname }"\n| &&
           |REFERENCING OLD ROW AS o, NEW ROW AS n FOR EACH ROW\n| &&
           |BEGIN\n| &&
           |  IF { lv_key_changed } THEN\n| &&
           |    { log_insert( is_safe = ls_safe iv_row = `o` iv_recordmode = zif_tdp_constants=>recordmode-deleted ) }\n| &&
           |    { log_insert( is_safe = ls_safe iv_row = `n` iv_recordmode = zif_tdp_constants=>recordmode-created ) }\n| &&
           |  ELSE\n| &&
           lv_changed &&
           |  END IF;\n| &&
           |END;| TO rt_statements ##NO_TEXT.

    " DELETE: alter Schlüssel, in Stufe 3 mit den letzten Werten
    APPEND |CREATE TRIGGER "{ ls_safe-trigger_delete }" AFTER DELETE ON "{ ls_safe-tabname }"\n| &&
           |REFERENCING OLD ROW AS o FOR EACH ROW\n| &&
           |BEGIN\n| &&
           |  { log_insert( is_safe = ls_safe iv_row = `o` iv_recordmode = zif_tdp_constants=>recordmode-deleted ) }\n| &&
           |END;| TO rt_statements ##NO_TEXT.
  ENDMETHOD.


  METHOD zif_tdp_db~create_triggers.
    DATA(lt_statements) = zif_tdp_db~build_trigger_statements( is_spec ).
    zif_tdp_db~drop_triggers( is_spec ).
    execute_ddl( lt_statements ).
  ENDMETHOD.


  METHOD zif_tdp_db~drop_triggers.
    DATA lt_statements TYPE string_table.

    DATA(lt_names) = VALUE string_table( ( safe_name( is_spec-trigger_insert ) )
                                         ( safe_name( is_spec-trigger_update ) )
                                         ( safe_name( is_spec-trigger_delete ) ) ).
    LOOP AT lt_names INTO DATA(lv_name).
      IF trigger_exists( lv_name ) = abap_true.
        APPEND |DROP TRIGGER "{ lv_name }"| TO lt_statements ##NO_TEXT.
      ENDIF.
    ENDLOOP.
    IF lt_statements IS NOT INITIAL.
      execute_ddl( lt_statements ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_tdp_db~get_triggers.
    TYPES:
      BEGIN OF ty_row,
        trigger_name  TYPE string,
        trigger_event TYPE string,
        is_valid      TYPE string,
        definition    TYPE string,
      END OF ty_row.
    DATA lt_rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.
    DATA lo_result TYPE REF TO cl_sql_result_set.

    DATA(lv_tabname) = safe_name( iv_tabname ).
    TRY.
        DATA(lo_statement) = NEW cl_sql_statement( ).
        lo_statement->set_param( REF #( lv_tabname ) ).
        lo_result = lo_statement->execute_query(
          `SELECT TRIGGER_NAME, TRIGGER_EVENT, IS_VALID, DEFINITION FROM TRIGGERS ` &&
          `WHERE SUBJECT_TABLE_SCHEMA = CURRENT_SCHEMA AND SUBJECT_TABLE_NAME = ? ` &&
          `ORDER BY TRIGGER_NAME` ) ##NO_TEXT.
        lo_result->set_param_table( REF #( lt_rows ) ).
        lo_result->next_package( ).
        lo_result->close( ).
      CATCH cx_sql_exception INTO DATA(lx_sql).
        close_result_quietly( lo_result ).
        RAISE EXCEPTION sql_error( lx_sql ).
      CATCH cx_parameter_invalid INTO DATA(lx_parameter).
        close_result_quietly( lo_result ).
        RAISE EXCEPTION adbc_error( lx_parameter ).
    ENDTRY.

    " Der Katalog liefert TRUE oder FALSE als Text
    rt_triggers = VALUE #( FOR ls_row IN lt_rows
                           ( name       = condense( ls_row-trigger_name )
                             event      = ls_row-trigger_event
                             is_valid   = xsdbool( to_upper( condense( ls_row-is_valid ) ) = `TRUE` )
                             definition = ls_row-definition ) ).
  ENDMETHOD.


  METHOD safe_name.
    DATA(lv_name) = condense( CONV string( iv_name ) ).
    IF lv_name IS INITIAL.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e013(ztdp) WITH lv_name.
    ENDIF.
    TRY.
        rv_name = cl_abap_dyn_prg=>check_column_name( val    = lv_name
                                                      strict = abap_true ).
      CATCH cx_abap_invalid_name INTO DATA(lx_name).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e013(ztdp) WITH lv_name EXPORTING previous = lx_name.
    ENDTRY.
  ENDMETHOD.


  METHOD safe_names.
    LOOP AT it_names INTO DATA(lv_name).
      APPEND safe_name( lv_name ) TO rt_names.
    ENDLOOP.
  ENDMETHOD.


  METHOD safe_spec.
    rs_safe = VALUE #( tabname         = safe_name( is_spec-tabname )
                       log_table       = safe_name( is_spec-log_table )
                       trigger_insert  = safe_name( is_spec-trigger_insert )
                       trigger_update  = safe_name( is_spec-trigger_update )
                       trigger_delete  = safe_name( is_spec-trigger_delete )
                       key_fields      = safe_names( is_spec-key_fields )
                       relevant_fields = safe_names( is_spec-relevant_fields )
                       with_image      = xsdbool( is_spec-tdp_level = zif_tdp_constants=>tdp_level-image ) ).

    IF rs_safe-key_fields IS INITIAL.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e014(ztdp) WITH is_spec-tabname.
    ENDIF.

    " Abbild: nur in Stufe 3. Schlüsselfelder stehen ohnehin in jedem Logsatz.
    IF rs_safe-with_image = abap_true.
      LOOP AT safe_names( is_spec-image_fields ) INTO DATA(lv_field).
        IF NOT line_exists( rs_safe-key_fields[ table_line = lv_field ] )
           AND NOT line_exists( rs_safe-image_fields[ table_line = lv_field ] ).
          APPEND lv_field TO rs_safe-image_fields.
        ENDIF.
      ENDLOOP.
    ENDIF.

    " Noch nicht umgesetzt: Statement-Trigger, Schlucken von Fehlern
    IF is_spec-trigger_type = zif_tdp_constants=>trigger_type-statement.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e017(ztdp) WITH 'TRIGGER_TYPE' is_spec-trigger_type ##NO_TEXT.
    ENDIF.
    IF is_spec-error_mode = zif_tdp_constants=>error_mode-swallow.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e017(ztdp) WITH 'ERROR_MODE' is_spec-error_mode ##NO_TEXT.
    ENDIF.
  ENDMETHOD.


  METHOD log_insert.
    DATA(lt_columns) = VALUE string_table( ( `"TDP_SEQ"` ) ) ##NO_TEXT.
    DATA(lt_values)  = VALUE string_table( ( |"{ safe_name( zcl_tdp_naming=>c_sequence ) }".NEXTVAL| ) ) ##NO_TEXT.

    LOOP AT is_safe-key_fields INTO DATA(lv_key).
      APPEND |"{ lv_key }"| TO lt_columns.
      APPEND |:{ iv_row }."{ lv_key }"| TO lt_values.
    ENDLOOP.
    APPEND `"TDP_RECORDMODE"` TO lt_columns ##NO_TEXT.
    APPEND |'{ iv_recordmode }'| TO lt_values.
    APPEND `"TDP_CHANGED_AT"` TO lt_columns ##NO_TEXT.
    APPEND `CURRENT_UTCTIMESTAMP` TO lt_values ##NO_TEXT.
    LOOP AT is_safe-image_fields INTO DATA(lv_field).
      APPEND |"{ lv_field }"| TO lt_columns.
      APPEND |:{ iv_row }."{ lv_field }"| TO lt_values.
    ENDLOOP.

    rv_sql = |INSERT INTO "{ is_safe-log_table }" ( { concat_lines_of( table = lt_columns sep = `, ` ) } ) | &&
             |VALUES ( { concat_lines_of( table = lt_values sep = `, ` ) } );| ##NO_TEXT.
  ENDMETHOD.


  METHOD execute_ddl.
    DATA lo_connection TYPE REF TO cl_sql_connection.

    TRY.
        lo_connection = cl_sql_connection=>get_connection( con_name = c_ddl_connection ).
        DATA(lo_statement) = lo_connection->create_statement( ).
        LOOP AT it_statements INTO DATA(lv_statement).
          " Die Anweisungen sind sicher: Alle Namen darin sind vorher durch SAFE_NAME gelaufen
          " (CL_ABAP_DYN_PRG=>CHECK_COLUMN_NAME, streng), Werte kommen nur aus Konstanten.
          " Die statische Sicherheitsprüfung kann das über die Anweisungsliste nicht nachvollziehen.
          lo_statement->execute_ddl( lv_statement ).
        ENDLOOP.
        lo_connection->commit( ).
        lo_connection->close( ).
      CATCH cx_sql_exception INTO DATA(lx_sql).
        close_quietly( lo_connection ).
        RAISE EXCEPTION sql_error( lx_sql ).
    ENDTRY.
  ENDMETHOD.


  METHOD trigger_exists.
    DATA lv_count TYPE i.
    DATA lo_result TYPE REF TO cl_sql_result_set.

    DATA(lv_name) = iv_name.
    TRY.
        DATA(lo_statement) = NEW cl_sql_statement( ).
        lo_statement->set_param( REF #( lv_name ) ).
        lo_result = lo_statement->execute_query(
          `SELECT COUNT(*) FROM TRIGGERS WHERE SCHEMA_NAME = CURRENT_SCHEMA AND TRIGGER_NAME = ?` ) ##NO_TEXT.
        lo_result->set_param( REF #( lv_count ) ).
        lo_result->next( ).
        lo_result->close( ).
      CATCH cx_sql_exception INTO DATA(lx_sql).
        close_result_quietly( lo_result ).
        RAISE EXCEPTION sql_error( lx_sql ).
      CATCH cx_parameter_invalid INTO DATA(lx_parameter).
        close_result_quietly( lo_result ).
        RAISE EXCEPTION adbc_error( lx_parameter ).
    ENDTRY.
    rv_exists = xsdbool( lv_count > 0 ).
  ENDMETHOD.


  METHOD close_quietly.
    IF io_connection IS NOT BOUND.
      RETURN.
    ENDIF.
    TRY.
        io_connection->rollback( ).
        io_connection->close( ).
      CATCH cx_sql_exception ##NO_HANDLER.
        " Der ursprüngliche Fehler wird gemeldet, nicht der Folgefehler beim Schließen
    ENDTRY.
  ENDMETHOD.


  METHOD close_result_quietly.
    IF io_result IS NOT BOUND.
      RETURN.
    ENDIF.
    TRY.
        io_result->close( ).
      CATCH cx_sql_exception ##NO_HANDLER.
        " Der ursprüngliche Fehler wird gemeldet, nicht der Folgefehler beim Schließen
    ENDTRY.
  ENDMETHOD.


  METHOD sql_error.
    ro_exception = zcx_tdp=>new_with_text( iv_msgno = '003'
                                           iv_v1    = |{ ix_sql->sql_code }|
                                           iv_text  = ix_sql->sql_message
                                           previous = ix_sql ).
  ENDMETHOD.


  METHOD adbc_error.
    ro_exception = zcx_tdp=>new_with_text( iv_msgno = '003'
                                           iv_v1    = 'ADBC'
                                           iv_text  = ix_parameter->get_text( )
                                           previous = ix_parameter ) ##NO_TEXT.
  ENDMETHOD.

ENDCLASS.

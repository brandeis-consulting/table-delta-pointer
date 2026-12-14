"! Führt eine Aktion für eine überwachte Tabelle aus: Generieren, Aktivieren, Deaktivieren, Prüfen.
"! Gedacht für den Hintergrundprozess, den die Pflege der Einstellungen anstößt.
"! Die Methode schließt die Transaktion selbst ab. Ein Fehler der Aktion wird nicht weitergereicht,
"! sondern steht danach im Laufprotokoll. Ohne Protokollsatz bleiben zwei Fälle: Es lässt sich keine
"! Laufkennung erzeugen (cx_uuid_error), oder das Generieren wird abgelehnt, bevor es beginnt
"! (Tabelle nicht eingestellt oder aktiv).
CLASS zcl_tdp_action DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Kennung einer Aktion; zugleich Laufart im Laufprotokoll
    TYPES ty_action TYPE ztdp_run_type.

    CONSTANTS:
      "! Die Kennungen sind die Laufarten des Laufprotokolls
      BEGIN OF c_action,
        "! Generierte Objekte der Quelltabelle anlegen (Logtabelle, Delta-Pointer-Tabelle usw.)
        generate   TYPE ty_action VALUE zif_tdp_constants=>run_type-generate,
        "! Sequenz und Trigger anlegen, Startstand setzen
        activate   TYPE ty_action VALUE zif_tdp_constants=>run_type-activate,
        "! Trigger entfernen
        deactivate TYPE ty_action VALUE zif_tdp_constants=>run_type-deactivate,
        "! Prüfungen für die Gruppe der Tabelle sofort ausführen
        check      TYPE ty_action VALUE zif_tdp_constants=>run_type-check,
      END OF c_action.

    "! Führt die Aktion aus und schreibt die Transaktion fest; bei einem Fehler wird zurückgerollt
    "! und nur das Laufprotokoll festgeschrieben. Eine unbekannte Aktion endet als Fehler.
    "! @parameter iv_action  | Aktion, siehe c_action
    "! @parameter iv_tabname | Quelltabelle; beim Prüfen wird ihre ganze Gruppe geprüft
    "! @parameter rv_result | Erfolg, Warnung oder Fehler; Einzelheiten im Laufprotokoll
    METHODS execute
      IMPORTING
        iv_action        TYPE ty_action
        iv_tabname       TYPE ztdp_tabname
      RETURNING
        VALUE(rv_result) TYPE ztdp_result.

  PRIVATE SECTION.
    "! Protokolliert Aktivieren und Deaktivieren; Generieren und Prüfen protokollieren sich selbst
    "! @parameter iv_action     | Aktion, wird als Laufart eingetragen
    "! @parameter iv_tabname    | Quelltabelle; ihre Gruppe wird in den Protokollkopf übernommen
    "! @parameter iv_started_at | Beginn der Aktion; daraus ergibt sich die Dauer
    "! @parameter iv_result     | Ergebnis der Aktion
    "! @parameter iv_text       | Fehlertext, falls die Aktion gescheitert ist
    METHODS write_run_log
      IMPORTING
        iv_action     TYPE ty_action
        iv_tabname    TYPE ztdp_tabname
        iv_started_at TYPE utclong
        iv_result     TYPE ztdp_result
        iv_text       TYPE csequence OPTIONAL.

ENDCLASS.


CLASS zcl_tdp_action IMPLEMENTATION.

  METHOD execute.
    DATA(lv_started_at) = utclong_current( ).

    TRY.
        CASE iv_action.
          WHEN c_action-generate.
            DATA(ls_generated) = NEW zcl_tdp_generation( )->generate( iv_tabname ).
            rv_result = COND #( WHEN ls_generated-messages IS INITIAL
                                THEN zif_tdp_constants=>run_result-success
                                ELSE zif_tdp_constants=>run_result-warning ).
            RETURN.

          WHEN c_action-check.
            DATA(ls_table) = NEW zcl_tdp_config( )->get_table( iv_tabname ).
            rv_result = NEW zcl_tdp_check( )->run( ls_table-group_id )-run_result.
            RETURN.

          WHEN c_action-activate.
            NEW zcl_tdp_activator( )->activate( iv_tabname ).

          WHEN c_action-deactivate.
            NEW zcl_tdp_activator( )->deactivate( iv_tabname ).

          WHEN OTHERS.
            RAISE EXCEPTION TYPE zcx_tdp MESSAGE e017(ztdp) WITH 'ACTION' iv_action.
        ENDCASE.

        rv_result = zif_tdp_constants=>run_result-success.
        write_run_log( iv_action     = iv_action
                       iv_tabname    = iv_tabname
                       iv_started_at = lv_started_at
                       iv_result     = rv_result ).
        COMMIT WORK.

      CATCH zcx_tdp INTO DATA(lx_tdp).
        rv_result = zif_tdp_constants=>run_result-error.
        " Ein Fehler beim Generieren ist dort schon protokolliert und festgeschrieben
        IF iv_action = c_action-generate.
          RETURN.
        ENDIF.
        ROLLBACK WORK.
        write_run_log( iv_action     = iv_action
                       iv_tabname    = iv_tabname
                       iv_started_at = lv_started_at
                       iv_result     = rv_result
                       iv_text       = lx_tdp->get_text( ) ).
        COMMIT WORK.
    ENDTRY.
  ENDMETHOD.


  METHOD write_run_log.
    TRY.
        DATA(lv_run_id) = cl_system_uuid=>create_uuid_x16_static( ).
      CATCH cx_uuid_error.
        RETURN.
    ENDTRY.

    SELECT SINGLE group_id FROM ztdp_tab
      WHERE tabname = @iv_tabname
      INTO @DATA(lv_group_id).

    DATA(lv_ended_at) = utclong_current( ).
    DATA(ls_run) = VALUE ztdp_run( run_id       = lv_run_id
                                   run_type     = iv_action
                                   group_id     = lv_group_id
                                   started_at   = iv_started_at
                                   ended_at     = lv_ended_at
                                   duration_ms  = utclong_diff( high = lv_ended_at
                                                                low  = iv_started_at ) * 1000
                                   run_result   = iv_result
                                   message_text = iv_text
                                   started_by   = cl_abap_context_info=>get_user_technical_name( ) ).
    INSERT ztdp_run FROM @ls_run.
    DATA(ls_run_table) = VALUE ztdp_run_t( run_id  = lv_run_id
                                           tabname = iv_tabname ).
    INSERT ztdp_run_t FROM @ls_run_table.
  ENDMETHOD.

ENDCLASS.

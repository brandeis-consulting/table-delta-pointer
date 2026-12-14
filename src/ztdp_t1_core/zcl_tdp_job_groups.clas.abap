"! Gemeinsames der Anwendungsjobs des Table Delta Pointer: der Parameter für die
"! Konsistenzgruppen, die Auswahl der Gruppen und die Fehlermeldung an den Job.
"! Ohne Angabe laufen alle aktiven Gruppen.
CLASS zcl_tdp_job_groups DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Gruppen, die ein Joblauf bearbeitet
    TYPES ty_groups TYPE STANDARD TABLE OF ztdp_group WITH EMPTY KEY.
    TYPES:
      "! Gruppe, deren Lauf mit Fehler geendet hat
      BEGIN OF ty_failure,
        "! Gruppe
        group_id     TYPE ztdp_group,
        "! Meldungstext des fehlgeschlagenen Laufs, wie er im Laufprotokoll steht
        message_text TYPE ztdp_message_text,
      END OF ty_failure,
      "! Fehlgeschlagene Gruppen eines Joblaufs in der Reihenfolge der Bearbeitung
      ty_failures TYPE STANDARD TABLE OF ty_failure WITH EMPTY KEY.

    "! Name des Jobparameters, über den die Gruppen ausgewählt werden
    CONSTANTS c_parameter_group TYPE c LENGTH 8 VALUE 'S_GROUP'.

    "! Parameter des Jobs: Konsistenzgruppen als Auswahl, ohne Vorschlagswert
    "! @parameter et_parameter_def | Beschreibung des Parameters für die Jobvorlage
    "! @parameter et_parameter_val | Vorschlagswerte; bleibt leer
    CLASS-METHODS get_parameters
      EXPORTING
        et_parameter_def TYPE if_apj_dt_exec_object=>tt_templ_def
        et_parameter_val TYPE if_apj_dt_exec_object=>tt_templ_val.

    "! Aktive Gruppen, die zur Auswahl des Jobs passen
    "! @parameter it_parameters | Parameterwerte des Joblaufs; Zeilen ohne Wert schränken nicht ein
    "! @parameter rt_groups     | Gruppen, aufsteigend sortiert; ohne Auswahl alle aktiven
    CLASS-METHODS selected_groups
      IMPORTING
        it_parameters    TYPE if_apj_rt_exec_object=>tt_templ_val
      RETURNING
        VALUE(rt_groups) TYPE ty_groups.

    "! Lässt den Job scheitern, wenn mindestens eine Gruppe fehlgeschlagen ist.
    "! Gemeldet wird der erste Fehler; alle stehen im Laufprotokoll.
    "! @parameter it_failures | Fehlgeschlagene Gruppen; leer heißt, der Job endet ohne Fehler
    "! @raising cx_apj_rt_content | Mindestens eine Gruppe ist fehlgeschlagen
    CLASS-METHODS raise_if_failed
      IMPORTING
        it_failures TYPE ty_failures
      RAISING
        cx_apj_rt_content.

ENDCLASS.


CLASS zcl_tdp_job_groups IMPLEMENTATION.

  METHOD get_parameters.
    et_parameter_def = VALUE #( ( selname        = c_parameter_group
                                  kind           = if_apj_dt_exec_object=>select_option
                                  datatype       = 'C'
                                  length         = 10
                                  param_text     = 'Konsistenzgruppe'
                                  changeable_ind = abap_true ) ).
    et_parameter_val = VALUE #( ).
  ENDMETHOD.


  METHOD selected_groups.
    DATA lt_range TYPE RANGE OF ztdp_group.

    LOOP AT it_parameters INTO DATA(ls_parameter)
         WHERE selname = c_parameter_group
           AND ( low IS NOT INITIAL OR high IS NOT INITIAL ).
      APPEND VALUE #( sign   = COND #( WHEN ls_parameter-sign IS INITIAL THEN 'I' ELSE ls_parameter-sign )
                      option = COND #( WHEN ls_parameter-option IS INITIAL THEN 'EQ' ELSE ls_parameter-option )
                      low    = ls_parameter-low
                      high   = ls_parameter-high ) TO lt_range.
    ENDLOOP.

    SELECT group_id FROM ztdp_grp
      WHERE active   = @abap_true
        AND group_id IN @lt_range
      ORDER BY group_id
      INTO TABLE @rt_groups.
  ENDMETHOD.


  METHOD raise_if_failed.
    IF it_failures IS INITIAL.
      RETURN.
    ENDIF.

    DATA(ls_first) = it_failures[ 1 ].
    zcx_tdp=>split_text( EXPORTING iv_text  = ls_first-message_text
                         IMPORTING ev_part1 = DATA(lv_part1)
                                   ev_part2 = DATA(lv_part2)
                                   ev_part3 = DATA(lv_part3) ).
    RAISE EXCEPTION TYPE cx_apj_rt_content
      MESSAGE e045(ztdp) WITH ls_first-group_id lv_part1 lv_part2 lv_part3.
  ENDMETHOD.

ENDCLASS.

"! Handler der Gruppe: Berechtigung, Löschsperre für verwendete Gruppen und Vorschlagswerte
CLASS lhc_group DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    "! Globale Berechtigung: derzeit ohne eigenes Berechtigungsobjekt, alle Operationen sind erlaubt
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Group RESULT result.

    "! Sperrt das Löschen einer Gruppe, solange ihr noch Quelltabellen zugeordnet sind
    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR Group RESULT result.

    "! Setzt beim Anlegen die Vorschlagswerte: Takt 5 Minuten, höchstens eine Million Logsätze je Lauf,
    "! Gruppe aktiv; bereits gefüllte Werte für Takt und Obergrenze bleiben erhalten
    METHODS setdefaults FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Group~setDefaults.

ENDCLASS.


CLASS lhc_group IMPLEMENTATION.

  METHOD get_global_authorizations.
    " Noch kein eigenes Berechtigungsobjekt: Alle Operationen sind erlaubt.
    " Der leere Rückgabewert bedeutet erlaubt.
    RETURN.
  ENDMETHOD.


  METHOD get_instance_features.
    READ ENTITIES OF zr_tdp_group IN LOCAL MODE
      ENTITY Group
        FIELDS ( GroupId )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_groups).
    IF lt_groups IS INITIAL.
      RETURN.
    ENDIF.

    " Gruppen, denen Tabellen zugeordnet sind
    SELECT DISTINCT group_id FROM ztdp_tab
      FOR ALL ENTRIES IN @lt_groups
      WHERE group_id = @lt_groups-GroupId
      INTO TABLE @DATA(lt_used).

    result = VALUE #( FOR ls_group IN lt_groups
                      ( %tky    = ls_group-%tky
                        %delete = COND #( WHEN line_exists( lt_used[ group_id = ls_group-GroupId ] )
                                          THEN if_abap_behv=>fc-o-disabled
                                          ELSE if_abap_behv=>fc-o-enabled ) ) ).
  ENDMETHOD.


  METHOD setdefaults.
    READ ENTITIES OF zr_tdp_group IN LOCAL MODE
      ENTITY Group
        FIELDS ( IntervalMin MaxLogRows )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_groups).

    " Vorschlagswerte laut Konzept: Takt 5 Minuten, höchstens eine Million Logsätze je Lauf
    MODIFY ENTITIES OF zr_tdp_group IN LOCAL MODE
      ENTITY Group
        UPDATE FIELDS ( IntervalMin MaxLogRows IsActive )
        WITH VALUE #( FOR ls_group IN lt_groups
                      ( %tky        = ls_group-%tky
                        IntervalMin = COND #( WHEN ls_group-IntervalMin IS INITIAL THEN 5 ELSE ls_group-IntervalMin )
                        MaxLogRows  = COND #( WHEN ls_group-MaxLogRows IS INITIAL THEN 1000000 ELSE ls_group-MaxLogRows )
                        IsActive    = abap_true ) )
      REPORTED DATA(lt_reported) ##NEEDED.
  ENDMETHOD.

ENDCLASS.

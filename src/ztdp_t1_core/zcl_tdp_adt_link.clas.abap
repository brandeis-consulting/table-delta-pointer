"! Berechnet für die Liste der generierten Objekte (ZC_TDP_ARTIFACT), was CDS nicht liefern kann:
"! den Link, der das Objekt in den ABAP Development Tools öffnet, und ob es das Objekt gibt.
"! Der Link hat die Form adt://SID/Pfad; die Kennung des Systems und der Blick in den
"! Objektkatalog kommen aus Tier 2 (ZCL_TDP_DB_FACTORY).
CLASS zcl_tdp_adt_link DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_sadl_exit_calc_element_read.

    CONSTANTS:
      "! Namen der Elemente in der View, in Großschreibung
      BEGIN OF c_element,
        "! Gelesen: Pfad des Objekts in den ABAP Development Tools
        adt_path    TYPE string VALUE `ADTPATH`,
        "! Gelesen: Art des Objekts im Objektkatalog
        object_type TYPE string VALUE `OBJECTTYPE`,
        "! Gelesen: Name des Objekts
        object_name TYPE string VALUE `OBJECTNAME`,
        "! Berechnet: Link, der das Objekt in den ABAP Development Tools öffnet
        adt_url     TYPE string VALUE `ADTURL`,
        "! Berechnet: Kennzeichen, ob das Objekt im Objektkatalog steht
        exists      TYPE string VALUE `OBJECTEXISTS`,
        "! Berechnet: Ampel zum Vorhandensein, grün für vorhanden, rot für fehlend
        criticality TYPE string VALUE `EXISTSCRITICALITY`,
      END OF c_element.

    "! Setzt den Link aus Systemkennung und Pfad zusammen
    "! @parameter iv_system_id | Kennung des Systems; so heißt das Projekt in den ADT üblicherweise
    "! @parameter iv_path      | Pfad des Objekts, beginnt mit /sap/bc/adt/
    "! @parameter rv_url       | Link der Form adt://SID/Pfad; leer, wenn eine der beiden Angaben fehlt
    CLASS-METHODS build_url
      IMPORTING
        iv_system_id  TYPE csequence
        iv_path       TYPE csequence
      RETURNING
        VALUE(rv_url) TYPE string.

ENDCLASS.


CLASS zcl_tdp_adt_link IMPLEMENTATION.

  METHOD build_url.
    IF iv_system_id IS INITIAL OR iv_path IS INITIAL.
      RETURN.
    ENDIF.
    rv_url = |adt://{ condense( iv_system_id ) }{ condense( iv_path ) }|.
  ENDMETHOD.


  METHOD if_sadl_exit_calc_element_read~get_calculation_info.
    " Der Link braucht den Pfad, die Angabe zum Vorhandensein Art und Name des Objekts
    LOOP AT it_requested_calc_elements INTO DATA(lv_element).
      CASE lv_element.
        WHEN c_element-adt_url.
          COLLECT c_element-adt_path INTO et_requested_orig_elements.
        WHEN c_element-exists OR c_element-criticality.
          COLLECT c_element-object_type INTO et_requested_orig_elements.
          COLLECT c_element-object_name INTO et_requested_orig_elements.
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.


  METHOD if_sadl_exit_calc_element_read~calculate.
    DATA(lv_with_url) = xsdbool( line_exists( it_requested_calc_elements[ table_line = c_element-adt_url ] ) ).
    DATA(lv_with_exists) = xsdbool( line_exists( it_requested_calc_elements[ table_line = c_element-exists ] )
                                    OR line_exists( it_requested_calc_elements[ table_line = c_element-criticality ] ) ).
    DATA(lv_system_id) = COND string( WHEN lv_with_url = abap_true THEN zcl_tdp_db_factory=>get_system_id( ) ).

    LOOP AT it_original_data ASSIGNING FIELD-SYMBOL(<ls_original>).
      ASSIGN ct_calculated_data[ sy-tabix ] TO FIELD-SYMBOL(<ls_calculated>).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      IF lv_with_url = abap_true.
        ASSIGN COMPONENT c_element-adt_path OF STRUCTURE <ls_original> TO FIELD-SYMBOL(<lv_path>).
        ASSIGN COMPONENT c_element-adt_url OF STRUCTURE <ls_calculated> TO FIELD-SYMBOL(<lv_url>).
        IF <lv_path> IS ASSIGNED AND <lv_url> IS ASSIGNED.
          <lv_url> = build_url( iv_system_id = lv_system_id
                                iv_path      = <lv_path> ).
        ENDIF.
      ENDIF.

      IF lv_with_exists = abap_true.
        ASSIGN COMPONENT c_element-object_type OF STRUCTURE <ls_original> TO FIELD-SYMBOL(<lv_type>).
        ASSIGN COMPONENT c_element-object_name OF STRUCTURE <ls_original> TO FIELD-SYMBOL(<lv_name>).
        IF <lv_type> IS ASSIGNED AND <lv_name> IS ASSIGNED.
          DATA(lv_exists) = zcl_tdp_db_factory=>object_exists( iv_object_type = <lv_type>
                                                               iv_object_name = <lv_name> ).
          ASSIGN COMPONENT c_element-exists OF STRUCTURE <ls_calculated> TO FIELD-SYMBOL(<lv_exists>).
          IF <lv_exists> IS ASSIGNED.
            <lv_exists> = lv_exists.
          ENDIF.
          " Ampel: grün für vorhanden, rot für fehlend
          ASSIGN COMPONENT c_element-criticality OF STRUCTURE <ls_calculated> TO FIELD-SYMBOL(<lv_criticality>).
          IF <lv_criticality> IS ASSIGNED.
            <lv_criticality> = COND #( WHEN lv_exists = abap_true THEN zif_tdp_constants=>criticality-green
                                       ELSE zif_tdp_constants=>criticality-red ).
          ENDIF.
        ENDIF.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.

"! Tier 2: liest die Feldliste einer Quelltabelle aus dem ABAP Dictionary.
"! Verwendet die klassische Ausgabe der XCO-Bibliothek, weil die Ausgabe für ABAP Cloud
"! Tabellen von SAP nicht sieht, die selbst nicht freigegeben sind.
CLASS zcl_tdp_dictionary DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_tdp_dictionary.

  PRIVATE SECTION.
    CONSTANTS:
      "! Eingebaute Dictionary-Typen, nach denen die Felder eingeordnet werden
      BEGIN OF c_datatype,
        "! Mandant; als Schlüsselfeld das Mandantenfeld der Tabelle
        client    TYPE c LENGTH 4 VALUE 'CLNT',
        "! Betrag mit Bezug auf einen Währungsschlüssel
        amount    TYPE c LENGTH 4 VALUE 'CURR',
        "! Menge mit Bezug auf eine Mengeneinheit
        quantity  TYPE c LENGTH 4 VALUE 'QUAN',
        "! Zeichenfolge beliebiger Länge; gilt als großer Inhalt
        string    TYPE c LENGTH 4 VALUE 'STRG',
        "! Bytefolge beliebiger Länge; gilt als großer Inhalt
        rawstring TYPE c LENGTH 4 VALUE 'RSTR',
        "! Lange Zeichenfolge; gilt als großer Inhalt
        long_char TYPE c LENGTH 4 VALUE 'LCHR',
        "! Lange Bytefolge; gilt als großer Inhalt
        long_raw  TYPE c LENGTH 4 VALUE 'LRAW',
        "! Geodaten; gelten als großer Inhalt
        geometry  TYPE c LENGTH 4 VALUE 'GEOM',
      END OF c_datatype.

ENDCLASS.


CLASS zcl_tdp_dictionary IMPLEMENTATION.

  METHOD zif_tdp_dictionary~get_fields.
    TRY.
        DATA(lo_table) = xco_abap_dictionary=>database_table( iv_tabname ).
        IF lo_table->exists( ) = abap_false.
          RAISE EXCEPTION TYPE zcx_tdp MESSAGE e020(ztdp) WITH iv_tabname.
        ENDIF.

        LOOP AT lo_table->fields->all->get( ) INTO DATA(lo_field).
          DATA(lv_position) = sy-tabix.
          DATA(lo_content) = lo_field->content( ).
          DATA(ls_content) = lo_content->get( ).
          DATA(lv_datatype) = lo_content->get_underlying_built_in_type( )->type.

          APPEND VALUE #( fieldname   = lo_field->name
                          field_pos   = lv_position
                          is_key      = ls_content-key_indicator
                          is_client   = xsdbool( ls_content-key_indicator = abap_true
                                                 AND lv_datatype = c_datatype-client )
                          is_lob      = xsdbool( lv_datatype = c_datatype-string
                                                 OR lv_datatype = c_datatype-rawstring
                                                 OR lv_datatype = c_datatype-long_char
                                                 OR lv_datatype = c_datatype-long_raw
                                                 OR lv_datatype = c_datatype-geometry )
                          is_amount   = xsdbool( lv_datatype = c_datatype-amount )
                          is_quantity = xsdbool( lv_datatype = c_datatype-quantity )
                          ref_field   = COND #( WHEN ls_content-currency_quantity-reference_table = iv_tabname
                                                THEN ls_content-currency_quantity-reference_field )
                          datatype    = lv_datatype ) TO rt_fields.
        ENDLOOP.

      CATCH cx_xco_runtime_exception INTO DATA(lx_xco).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e020(ztdp) WITH iv_tabname EXPORTING previous = lx_xco.
    ENDTRY.
  ENDMETHOD.


  METHOD zif_tdp_dictionary~propose_field_settings.
    rt_settings = VALUE #( FOR ls_field IN zif_tdp_dictionary~get_fields( iv_tabname )
                           ( tabname   = iv_tabname
                             fieldname = ls_field-fieldname
                             field_pos = ls_field-field_pos
                             is_key    = ls_field-is_key
                             transfer  = xsdbool( ls_field-is_lob = abap_false )
                             relevant  = abap_true ) ).
  ENDMETHOD.

ENDCLASS.

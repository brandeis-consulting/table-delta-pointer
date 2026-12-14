"! Die Tests lesen nur das Dictionary: die Demo-Tabellen des Table Delta Pointer und die Tabelle T000
CLASS ltc_dictionary DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    DATA mo_cut TYPE REF TO zif_tdp_dictionary.

    "! Legt vor jedem Test eine neue Instanz der geprüften Klasse an
    METHODS setup.

    METHODS reads_fields_in_table_order FOR TESTING RAISING zcx_tdp.
    METHODS marks_client_and_keys FOR TESTING RAISING zcx_tdp.
    METHODS finds_quantity_reference FOR TESTING RAISING zcx_tdp.
    METHODS finds_amount_reference FOR TESTING RAISING zcx_tdp.
    METHODS reads_sap_table FOR TESTING RAISING zcx_tdp.
    METHODS proposes_field_settings FOR TESTING RAISING zcx_tdp.
    METHODS rejects_unknown_table FOR TESTING.

ENDCLASS.


CLASS ltc_dictionary IMPLEMENTATION.

  METHOD setup.
    mo_cut = NEW zcl_tdp_dictionary( ).
  ENDMETHOD.


  METHOD reads_fields_in_table_order.
    DATA(lt_fields) = mo_cut->get_fields( 'ZTDP_DEMO_ITM' ).

    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table( ( `CLIENT` ) ( `ORDER_ID` ) ( `ITEM_NO` ) ( `MATERIAL` )
                                ( `QUANTITY` ) ( `UNIT` ) ( `ITEM_TEXT` ) )
      act = VALUE string_table( FOR ls_field IN lt_fields ( CONV string( ls_field-fieldname ) ) ) ).
  ENDMETHOD.


  METHOD marks_client_and_keys.
    DATA(lt_fields) = mo_cut->get_fields( 'ZTDP_DEMO_ITM' ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true  act = lt_fields[ fieldname = 'CLIENT' ]-is_client ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true  act = lt_fields[ fieldname = 'ITEM_NO' ]-is_key ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lt_fields[ fieldname = 'ITEM_NO' ]-is_client ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lt_fields[ fieldname = 'MATERIAL' ]-is_key ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lt_fields[ fieldname = 'ITEM_TEXT' ]-is_lob ).
  ENDMETHOD.


  METHOD finds_quantity_reference.
    DATA(lt_fields) = mo_cut->get_fields( 'ZTDP_DEMO_ITM' ).
    DATA(ls_field) = lt_fields[ fieldname = 'QUANTITY' ].

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = ls_field-is_quantity ).
    cl_abap_unit_assert=>assert_equals( exp = 'UNIT' act = ls_field-ref_field ).
  ENDMETHOD.


  METHOD finds_amount_reference.
    DATA(lt_fields) = mo_cut->get_fields( 'ZTDP_DEMO_HDR' ).
    DATA(ls_field) = lt_fields[ fieldname = 'AMOUNT' ].

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = ls_field-is_amount ).
    cl_abap_unit_assert=>assert_equals( exp = 'CURRENCY' act = ls_field-ref_field ).
  ENDMETHOD.


  METHOD reads_sap_table.
    " Eine Tabelle von SAP, die für ABAP Cloud nicht freigegeben ist
    DATA(lt_fields) = mo_cut->get_fields( 'T000' ).

    cl_abap_unit_assert=>assert_equals( exp = 'MANDT' act = lt_fields[ 1 ]-fieldname ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lt_fields[ 1 ]-is_client ).
    cl_abap_unit_assert=>assert_true( xsdbool( lines( lt_fields ) > 5 ) ).
  ENDMETHOD.


  METHOD proposes_field_settings.
    DATA(lt_settings) = mo_cut->propose_field_settings( 'ZTDP_DEMO_SCH' ).

    cl_abap_unit_assert=>assert_equals( exp = 8 act = lines( lt_settings ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE zif_tdp_dictionary=>ty_field_setting( tabname = 'ZTDP_DEMO_SCH' fieldname = 'SCHED_NO' field_pos = 4
                                                        is_key = abap_true transfer = abap_true relevant = abap_true )
      act = lt_settings[ 4 ] ).
  ENDMETHOD.


  METHOD rejects_unknown_table.
    TRY.
        mo_cut->get_fields( 'ZTDP_NO_SUCH_TAB' ).
        cl_abap_unit_assert=>fail( 'Unbekannte Tabelle wurde angenommen' ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = '020' act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

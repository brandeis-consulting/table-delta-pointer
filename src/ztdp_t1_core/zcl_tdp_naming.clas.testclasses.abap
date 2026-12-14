"! Prüft den Vorschlag des Namensstamms, die abgeleiteten Objektnamen und die Regeln für den Stamm
CLASS ltc_naming DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS stem_is_table_name FOR TESTING.
    METHODS customer_prefix_replaced FOR TESTING.
    METHODS longest_prefix_wins FOR TESTING.
    METHODS namespace_replaced FOR TESTING.
    METHODS no_proposal_without_rule FOR TESTING.
    METHODS names_from_stem FOR TESTING RAISING zcx_tdp.
    METHODS longer_prefix_shortens_stem FOR TESTING.
    METHODS short_prefix_allows_14 FOR TESTING.
    METHODS underscore_at_2_or_3_rejected FOR TESTING.
    METHODS invalid_stem_rejected FOR TESTING.

    "! Erwartet, dass get_names den Stamm mit der Meldungsnummer ablehnt; ohne io_cut mit Standardpräfixen
    METHODS assert_stem_rejected
      IMPORTING
        io_cut   TYPE REF TO zcl_tdp_naming OPTIONAL
        iv_stem  TYPE ztdp_namestem
        iv_msgno TYPE symsgno.
ENDCLASS.


CLASS ltc_naming IMPLEMENTATION.

  METHOD stem_is_table_name.
    DATA(lo_cut) = NEW zcl_tdp_naming( ).

    cl_abap_unit_assert=>assert_equals( exp = 12 act = lo_cut->max_stem_length( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 'VBAK' act = lo_cut->propose_stem( 'VBAK' ) ).
    " 12 Zeichen passen gerade noch, 13 nicht mehr
    cl_abap_unit_assert=>assert_equals( exp = 'ABCDEFGHIJKL' act = lo_cut->propose_stem( 'ABCDEFGHIJKL' ) ).
    cl_abap_unit_assert=>assert_initial( lo_cut->propose_stem( 'PRCD_ELEMENTS' ) ).
  ENDMETHOD.


  METHOD customer_prefix_replaced.
    DATA(lo_cut) = NEW zcl_tdp_naming( it_strip_prefixes = VALUE #( ( 'ZSD_' ) ) ).

    cl_abap_unit_assert=>assert_equals( exp = 'ORDER_HEADER' act = lo_cut->propose_stem( 'ZSD_ORDER_HEADER' ) ).
    " Passt der Tabellenname selbst, bleibt er erhalten
    cl_abap_unit_assert=>assert_equals( exp = 'ZSD_ORDER' act = lo_cut->propose_stem( 'ZSD_ORDER' ) ).
  ENDMETHOD.


  METHOD longest_prefix_wins.
    DATA(lo_cut) = NEW zcl_tdp_naming( it_strip_prefixes = VALUE #( ( 'Z' ) ( 'ZMM_' ) ) ).

    " Ohne ZMM_ wäre MM_ABCDEFGHI (12 Zeichen) der Vorschlag
    cl_abap_unit_assert=>assert_equals( exp = 'ABCDEFGHI' act = lo_cut->propose_stem( 'ZMM_ABCDEFGHI' ) ).
  ENDMETHOD.


  METHOD namespace_replaced.
    DATA(lo_cut) = NEW zcl_tdp_naming( it_strip_prefixes = VALUE #( ( '/SCWM/' ) ) ).

    cl_abap_unit_assert=>assert_equals( exp = 'ORDIM_C' act = lo_cut->propose_stem( '/SCWM/ORDIM_C' ) ).
  ENDMETHOD.


  METHOD no_proposal_without_rule.
    DATA(lo_cut) = NEW zcl_tdp_naming( ).

    " Namensraum ohne Regel: Schrägstriche sind im Stamm nicht erlaubt
    cl_abap_unit_assert=>assert_initial( lo_cut->propose_stem( '/SCWM/ORDIM_C' ) ).
    " 16 Zeichen ohne ersetzbares Präfix
    cl_abap_unit_assert=>assert_initial( lo_cut->propose_stem( 'ACDOCA_M_EXTRACT' ) ).
  ENDMETHOD.


  METHOD names_from_stem.
    DATA(ls_names) = NEW zcl_tdp_naming( )->get_names( 'VBAK' ).

    cl_abap_unit_assert=>assert_equals( exp = 'ZDL_VBAK' act = ls_names-log_table ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZDP_VBAK' act = ls_names-dpt_table ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZDH_VBAK' act = ls_names-his_table ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_D1_VBAK' act = ls_names-view_state ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_D2_VBAK' act = ls_names-view_history ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZCL_TDP_A_VBAK' act = ls_names-amdp_class ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_T_VBAK_I' act = ls_names-trigger_insert ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_T_VBAK_U' act = ls_names-trigger_update ).
    cl_abap_unit_assert=>assert_equals( exp = 'ZTDP_T_VBAK_D' act = ls_names-trigger_delete ).
  ENDMETHOD.


  METHOD longer_prefix_shortens_stem.
    DATA(lo_cut) = NEW zcl_tdp_naming( is_prefixes = VALUE #( log = 'ZTDPL_' dpt = 'ZTDPP_' his = 'ZTDPH_' ) ).

    cl_abap_unit_assert=>assert_equals( exp = 10 act = lo_cut->max_stem_length( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 'VBAK' act = lo_cut->propose_stem( 'VBAK' ) ).
    cl_abap_unit_assert=>assert_initial( lo_cut->propose_stem( 'ABCDEFGHIJK' ) ).
  ENDMETHOD.


  METHOD short_prefix_allows_14.
    " Kürzeste zulässige Präfixe: zwei Zeichen ohne Unterstrich
    DATA(lo_cut) = NEW zcl_tdp_naming( is_prefixes = VALUE #( log = 'ZL' dpt = 'ZP' his = 'ZH' ) ).

    cl_abap_unit_assert=>assert_equals( exp = 14 act = lo_cut->max_stem_length( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 'MATDOC_EXTRACT' act = lo_cut->propose_stem( 'MATDOC_EXTRACT' ) ).
  ENDMETHOD.


  METHOD underscore_at_2_or_3_rejected.
    " ZL_VBAK lehnt das Dictionary ab: Unterstrich an 3. Stelle
    DATA(lo_cut) = NEW zcl_tdp_naming( is_prefixes = VALUE #( log = 'ZL_' dpt = 'ZP_' his = 'ZH_' ) ).

    cl_abap_unit_assert=>assert_initial( lo_cut->propose_stem( 'VBAK' ) ).
    assert_stem_rejected( io_cut = lo_cut iv_stem = 'VBAK' iv_msgno = '016' ).

    " Mit zweistelligem Präfix darf der Stamm nicht mit Unterstrich beginnen
    lo_cut = NEW zcl_tdp_naming( is_prefixes = VALUE #( log = 'ZL' dpt = 'ZP' his = 'ZH' ) ).
    assert_stem_rejected( io_cut = lo_cut iv_stem = '_VBAK' iv_msgno = '016' ).
  ENDMETHOD.


  METHOD invalid_stem_rejected.
    assert_stem_rejected( iv_stem = '' iv_msgno = '004' ).
    assert_stem_rejected( iv_stem = 'AB-C' iv_msgno = '005' ).
    assert_stem_rejected( iv_stem = 'ab' iv_msgno = '005' ).
    assert_stem_rejected( iv_stem = 'ABCDEFGHIJKLM' iv_msgno = '006' ).
  ENDMETHOD.


  METHOD assert_stem_rejected.
    DATA(lo_cut) = COND #( WHEN io_cut IS BOUND THEN io_cut ELSE NEW zcl_tdp_naming( ) ).
    TRY.
        lo_cut->get_names( iv_stem ).
        cl_abap_unit_assert=>fail( |Namensstamm '{ iv_stem }' wurde nicht abgelehnt| ).
      CATCH zcx_tdp INTO DATA(lx_tdp).
        cl_abap_unit_assert=>assert_equals( exp = iv_msgno act = lx_tdp->if_t100_message~t100key-msgno ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

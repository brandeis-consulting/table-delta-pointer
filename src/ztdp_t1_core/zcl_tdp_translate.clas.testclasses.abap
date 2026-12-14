"! Gleicht die Liste der englischen Texte mit den Festwerten im Dictionary ab (nur lesend).
"! Eingetragen wird im Test nichts.
CLASS ltc_texts DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    TYPES ty_domains TYPE STANDARD TABLE OF sxco_ad_object_name WITH EMPTY KEY.

    "! Domänen des Table Delta Pointer mit Festwerten, zu denen es englische Texte geben muss
    METHODS domains
      RETURNING
        VALUE(rt_domains) TYPE ty_domains.

    METHODS every_fixed_value_has_a_text FOR TESTING.
    METHODS no_text_without_fixed_value FOR TESTING.
    METHODS no_value_twice FOR TESTING.

ENDCLASS.


CLASS ltc_texts IMPLEMENTATION.

  METHOD domains.
    rt_domains = VALUE #( ( 'ZTDP_LEVEL' ) ( 'ZTDP_STATUS' ) ( 'ZTDP_TRIGGER_TYPE' ) ( 'ZTDP_ERROR_MODE' )
                          ( 'ZTDP_RUN_TYPE' ) ( 'ZTDP_RESULT' ) ( 'ZTDP_RECORDMODE' ) ( 'ZTDP_ARTIFACT' ) ).
  ENDMETHOD.


  METHOD every_fixed_value_has_a_text.
    DATA(lt_texts) = zcl_tdp_translate=>english_texts( ).

    LOOP AT domains( ) INTO DATA(lv_domain).
      SELECT value_low FROM zi_tdp_domainvalue( p_domain_name = @lv_domain )
        INTO TABLE @DATA(lt_values).
      cl_abap_unit_assert=>assert_not_initial( act = lt_values
                                               msg = |Domäne { lv_domain } hat keine Festwerte| ).
      LOOP AT lt_values INTO DATA(ls_value).
        cl_abap_unit_assert=>assert_true(
          act = xsdbool( line_exists( lt_texts[ domain_name = lv_domain value = ls_value-value_low ] ) )
          msg = |Englischer Text fehlt: { lv_domain } { ls_value-value_low }| ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD no_text_without_fixed_value.
    DATA(lt_domains) = domains( ).

    LOOP AT zcl_tdp_translate=>english_texts( ) INTO DATA(ls_text).
      cl_abap_unit_assert=>assert_not_initial( act = ls_text-text
                                               msg = |Leerer Text: { ls_text-domain_name } { ls_text-value }| ).
      cl_abap_unit_assert=>assert_true(
        act = xsdbool( line_exists( lt_domains[ table_line = ls_text-domain_name ] ) )
        msg = |Text zu einer unbekannten Domäne: { ls_text-domain_name }| ).

      SELECT SINGLE @abap_true FROM zi_tdp_domainvalue( p_domain_name = @ls_text-domain_name )
        WHERE value_low = @ls_text-value
        INTO @DATA(lv_exists) ##NEEDED.
      cl_abap_unit_assert=>assert_subrc( exp = 0
                                         msg = |Kein Festwert: { ls_text-domain_name } { ls_text-value }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD no_value_twice.
    DATA(lt_texts) = zcl_tdp_translate=>english_texts( ).
    DATA(lv_count) = lines( lt_texts ).

    SORT lt_texts BY domain_name value.
    DELETE ADJACENT DUPLICATES FROM lt_texts COMPARING domain_name value.

    cl_abap_unit_assert=>assert_equals( exp = lv_count act = lines( lt_texts ) ).
  ENDMETHOD.

ENDCLASS.

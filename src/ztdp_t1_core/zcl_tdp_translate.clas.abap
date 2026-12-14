"! Trägt die englischen Texte zu den Festwerten der Domänen des Table Delta Pointer ein.
"! Die Wertehilfen und die Texte zu Status, Stufe, Laufart und Ergebnis zeigen sie dann
"! bei englischer Anmeldung; ohne Übersetzung erscheint dort der deutsche Text.
"! In ADT mit F9 ausführen. Der Lauf ist wiederholbar und überschreibt nur die englischen Texte.
"! Die Übersetzungen kommen in den Transportauftrag, in dem die Domänen gesperrt sind.
CLASS zcl_tdp_translate DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    TYPES:
      "! Englischer Text zu einem Festwert einer Domäne
      BEGIN OF ty_text,
        "! Domäne
        domain_name TYPE sxco_ad_object_name,
        "! Festwert, wie er in der Domäne steht
        value       TYPE c LENGTH 10,
        "! Englischer Kurztext des Festwerts
        text        TYPE string,
      END OF ty_text,
      "! Englische Texte aller Festwerte
      ty_texts TYPE STANDARD TABLE OF ty_text WITH EMPTY KEY.

    "! Englische Texte je Domäne und Festwert
    "! @parameter rt_texts | Ein Eintrag je Festwert der Domänen des Table Delta Pointer
    CLASS-METHODS english_texts
      RETURNING
        VALUE(rt_texts) TYPE ty_texts.

  PRIVATE SECTION.
    "! Transportauftrag, in dem die Domäne gesperrt ist
    "! @parameter iv_domain_name | Domäne
    "! @parameter rv_transport   | Transportauftrag; leer, wenn die Domäne in keinem Auftrag gesperrt ist
    METHODS transport_of
      IMPORTING
        iv_domain_name      TYPE sxco_ad_object_name
      RETURNING
        VALUE(rv_transport) TYPE sxco_transport.

ENDCLASS.


CLASS zcl_tdp_translate IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA(lo_language) = xco_cp=>language( 'E' ).
    DATA(lo_attribute) = xco_cp_domain=>text_attribute->fixed_value_description.
    DATA(lv_done) = 0.

    LOOP AT english_texts( ) INTO DATA(ls_text).
      TRY.
          DATA(lv_transport) = transport_of( ls_text-domain_name ).
          IF lv_transport IS INITIAL.
            out->write( |{ ls_text-domain_name } { ls_text-value }: kein Transportauftrag, nichts eingetragen.| ) ##NO_TEXT.
            CONTINUE.
          ENDIF.

          xco_cp_i18n=>target->domain->fixed_value( iv_domain_name = ls_text-domain_name
                                                    iv_lower_limit = ls_text-value
            )->set_translation( it_texts           = VALUE #( ( lo_attribute->create_text( xco_cp=>string( ls_text-text ) ) ) )
                                io_language        = lo_language
                                io_change_scenario = xco_cp_cts=>change_scenario->transported( lv_transport ) ).
          lv_done += 1.

        CATCH cx_xco_runtime_exception INTO DATA(lx_xco).
          out->write( |{ ls_text-domain_name } { ls_text-value }: { lx_xco->get_text( ) }| ) ##NO_TEXT.
      ENDTRY.
    ENDLOOP.

    out->write( |{ lv_done } von { lines( english_texts( ) ) } englischen Texten eingetragen.| ) ##NO_TEXT.
  ENDMETHOD.


  METHOD english_texts.
    " Die Texte sind selbst die Übersetzung; ein Textelement wäre hier ein Umweg
    rt_texts = VALUE #(
      ( domain_name = 'ZTDP_LEVEL'        value = '1' text = `State` )
      ( domain_name = 'ZTDP_LEVEL'        value = '2' text = `History` )
      ( domain_name = 'ZTDP_LEVEL'        value = '3' text = `Image` )
      ( domain_name = 'ZTDP_STATUS'       value = 'N' text = `New` )
      ( domain_name = 'ZTDP_STATUS'       value = 'G' text = `Generated` )
      ( domain_name = 'ZTDP_STATUS'       value = 'A' text = `Active` )
      ( domain_name = 'ZTDP_STATUS'       value = 'L' text = `Gap` )
      ( domain_name = 'ZTDP_STATUS'       value = 'E' text = `Error` )
      ( domain_name = 'ZTDP_TRIGGER_TYPE' value = 'R' text = `Row trigger` )
      ( domain_name = 'ZTDP_TRIGGER_TYPE' value = 'S' text = `Statement trigger` )
      ( domain_name = 'ZTDP_ERROR_MODE'   value = 'A' text = `Abort` )
      ( domain_name = 'ZTDP_ERROR_MODE'   value = 'S' text = `Swallow` )
      ( domain_name = 'ZTDP_RUN_TYPE'     value = 'T' text = `Transfer` )
      ( domain_name = 'ZTDP_RUN_TYPE'     value = 'C' text = `Cleanup` )
      ( domain_name = 'ZTDP_RUN_TYPE'     value = 'P' text = `Check` )
      ( domain_name = 'ZTDP_RUN_TYPE'     value = 'G' text = `Generation` )
      ( domain_name = 'ZTDP_RUN_TYPE'     value = 'A' text = `Activation` )
      ( domain_name = 'ZTDP_RUN_TYPE'     value = 'D' text = `Deactivation` )
      ( domain_name = 'ZTDP_RUN_TYPE'     value = 'R' text = `Reinitialization` )
      ( domain_name = 'ZTDP_RESULT'       value = 'S' text = `Successful` )
      ( domain_name = 'ZTDP_RESULT'       value = 'W' text = `Warning` )
      ( domain_name = 'ZTDP_RESULT'       value = 'E' text = `Error` )
      ( domain_name = 'ZTDP_RECORDMODE'   value = 'N' text = `New` )
      ( domain_name = 'ZTDP_RECORDMODE'   value = 'C' text = `Changed` )
      ( domain_name = 'ZTDP_RECORDMODE'   value = 'B' text = `Before image` )
      ( domain_name = 'ZTDP_RECORDMODE'   value = 'A' text = `After image` )
      ( domain_name = 'ZTDP_RECORDMODE'   value = 'D' text = `Deleted` )
      ( domain_name = 'ZTDP_ARTIFACT'     value = 'L' text = `Log table` )
      ( domain_name = 'ZTDP_ARTIFACT'     value = 'P' text = `Delta pointer table` )
      ( domain_name = 'ZTDP_ARTIFACT'     value = 'H' text = `History` )
      ( domain_name = 'ZTDP_ARTIFACT'     value = 'C' text = `Transfer class` )
      ( domain_name = 'ZTDP_ARTIFACT'     value = 'V' text = `Delta view state` )
      ( domain_name = 'ZTDP_ARTIFACT'     value = 'W' text = `Delta view history and image` ) ) ##NO_TEXT.
  ENDMETHOD.


  METHOD transport_of.
    DATA(lo_lock) = xco_cp_abap_repository=>object->doma->for( iv_domain_name
                      )->if_xco_cts_changeable~get_object( )->get_lock( ).
    IF lo_lock->exists( ) = abap_true.
      rv_transport = xco_cp_cts=>transport->for( lo_lock->get_transport( ) )->get_request( )->value.
    ENDIF.
  ENDMETHOD.

ENDCLASS.

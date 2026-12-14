"! Tier 2: legt die Entwicklungsobjekte einer überwachten Tabelle mit der XCO-Generierung an:
"! Logtabelle, Delta-Pointer-Tabelle, Übertragungsklasse mit AMDP und Delta-View, ab Stufe 2
"! zusätzlich Historie und die View darauf. Jede Delta-View bekommt eine Zugriffskontrolle
"! gleichen Namens. In Stufe 1 sind das fünf Objekte, ab Stufe 2 acht.
"! Die Objekte sind klassisches ABAP, deshalb die klassische Ausgabe der XCO-Bibliothek.
"! Alle Objekte entstehen in einer Operation und werden gemeinsam aktiviert.
"! Die Typen der Schlüsselfelder werden unverändert aus der Quelltabelle übernommen.
CLASS zcl_tdp_generator DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_tdp_generator.

  PRIVATE SECTION.
    CONSTANTS:
      "! Datenelemente, mit denen die generierte Klasse typisiert wird
      BEGIN OF c_type,
        "! Typ der Konstanten C_TABNAME der generierten Klasse
        tabname   TYPE string VALUE `ZTDP_TABNAME`,
        "! Typ der Batch-Parameter der AMDP-Methoden
        batch_no  TYPE string VALUE `ZTDP_BATCHNO`,
        "! Typ der Zähler-Parameter der AMDP-Methoden
        row_count TYPE string VALUE `ZTDP_ROW_COUNT`,
      END OF c_type.

    "! Ermittelt den Transportauftrag: den angegebenen, sonst den, in dem das Paket gesperrt ist
    "! @parameter is_spec      | Beschreibung der Tabelle mit Paket und Transportauftrag
    "! @parameter rv_transport | Transportauftrag für die generierten Objekte
    "! @raising zcx_tdp | Kein Auftrag angegeben und das Paket ist in keinem Auftrag gesperrt
    METHODS resolve_transport
      IMPORTING
        is_spec             TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rv_transport) TYPE sxco_transport
      RAISING
        zcx_tdp.

    "! Eigenschaften, die für Logtabelle, Delta-Pointer-Tabelle und Historie gleich sind
    "! @parameter io_put         | Sammeloperation, in die die Tabelle aufgenommen wird
    "! @parameter is_spec        | Beschreibung der Tabelle; gebraucht wird das Paket
    "! @parameter iv_name        | Name der neuen Tabelle
    "! @parameter iv_description | Kurztext der neuen Tabelle
    "! @parameter ro_form        | Formular der Tabelle, an das die Felder angefügt werden
    METHODS add_table
      IMPORTING
        io_put         TYPE REF TO if_xco_gen_o_mass_put
        is_spec        TYPE zif_tdp_generator=>ty_spec
        iv_name        TYPE ztdp_tabname
        iv_description TYPE string
      RETURNING
        VALUE(ro_form) TYPE REF TO if_xco_gen_tabl_dbt_s_form.

    "! Übernimmt Schlüsselfelder der Quelltabelle mit ihrem Typ
    "! @parameter io_form   | Formular der neuen Tabelle
    "! @parameter io_source | Quelltabelle im Dictionary
    "! @parameter is_spec   | Beschreibung der Tabelle mit der Feldliste
    "! @parameter iv_client | Das Mandantenfeld übernehmen
    "! @parameter iv_others | Die übrigen Schlüsselfelder übernehmen
    "! @parameter iv_as_key | Die Felder sind auch in der neuen Tabelle Schlüssel
    "! @raising zcx_tdp | Ein Schlüsselfeld der Feldliste fehlt in der Quelltabelle
    METHODS add_source_key_fields
      IMPORTING
        io_form   TYPE REF TO if_xco_gen_tabl_dbt_s_form
        io_source TYPE REF TO if_xco_database_table
        is_spec   TYPE zif_tdp_generator=>ty_spec
        iv_client TYPE abap_bool
        iv_others TYPE abap_bool
        iv_as_key TYPE abap_bool
      RAISING
        zcx_tdp.

    "! Logtabelle: Schlüssel aus Mandant und laufender Nummer, dazu die Schlüsselfelder der
    "! Quelltabelle, Recordmode und Zeitstempel, in Stufe 3 die Felder des Abbilds
    "! @parameter io_put    | Sammeloperation, in die die Tabelle aufgenommen wird
    "! @parameter io_source | Quelltabelle im Dictionary
    "! @parameter is_spec   | Beschreibung der Tabelle
    "! @raising zcx_tdp | Ein Feld der Feldliste fehlt in der Quelltabelle
    METHODS add_log_table
      IMPORTING
        io_put    TYPE REF TO if_xco_gen_o_mass_put
        io_source TYPE REF TO if_xco_database_table
        is_spec   TYPE zif_tdp_generator=>ty_spec
      RAISING
        zcx_tdp.

    "! Delta-Pointer-Tabelle: Schlüssel der Quelltabelle, dazu letzter Batch, Batch der Anlage,
    "! Löschkennzeichen und Zeitstempel
    "! @parameter io_put    | Sammeloperation, in die die Tabelle aufgenommen wird
    "! @parameter io_source | Quelltabelle im Dictionary
    "! @parameter is_spec   | Beschreibung der Tabelle
    "! @raising zcx_tdp | Ein Schlüsselfeld der Feldliste fehlt in der Quelltabelle
    METHODS add_dpt_table
      IMPORTING
        io_put    TYPE REF TO if_xco_gen_o_mass_put
        io_source TYPE REF TO if_xco_database_table
        is_spec   TYPE zif_tdp_generator=>ty_spec
      RAISING
        zcx_tdp.

    "! Generierte Klasse der Tabelle: implementiert Übertragung, Cleanup und Zähler;
    "! jede Schnittstellenmethode ruft eine private AMDP-Methode
    "! @parameter io_put     | Sammeloperation, in die die Klasse aufgenommen wird
    "! @parameter is_spec    | Beschreibung der Tabelle
    "! @parameter is_sources | SQLScript der AMDP-Methoden
    METHODS add_class
      IMPORTING
        io_put     TYPE REF TO if_xco_gen_o_mass_put
        is_spec    TYPE zif_tdp_generator=>ty_spec
        is_sources TYPE zif_tdp_generator=>ty_sources.

    "! Ergänzt die generierte Klasse um eine private AMDP-Prozedur in SQLScript
    "! @parameter io_form      | Formular der generierten Klasse
    "! @parameter iv_name      | Name der Methode
    "! @parameter it_importing | Importparameter, jeder als NAME:TYP
    "! @parameter it_exporting | Exportparameter, jeder als NAME:TYP
    "! @parameter it_using     | Tabellen, die die Prozedur verwendet
    "! @parameter it_source    | SQLScript des Methodenrumpfs
    METHODS add_amdp_method
      IMPORTING
        io_form      TYPE REF TO if_xco_gen_clas_s_form
        iv_name      TYPE string
        it_importing TYPE string_table
        it_exporting TYPE string_table
        it_using     TYPE string_table
        it_source    TYPE string_table.

    "! Nimmt eine Delta-View mit fertigem Quelltext in die Sammeloperation auf
    "! @parameter io_put         | Sammeloperation, in die die View aufgenommen wird
    "! @parameter is_spec        | Beschreibung der Tabelle; gebraucht wird das Paket
    "! @parameter iv_name        | Name der View
    "! @parameter iv_description | Kurztext der View
    "! @parameter it_source      | Quelltext der View
    METHODS add_view
      IMPORTING
        io_put         TYPE REF TO if_xco_gen_o_mass_put
        is_spec        TYPE zif_tdp_generator=>ty_spec
        iv_name        TYPE ztdp_object_name
        iv_description TYPE string
        it_source      TYPE string_table.

    "! ABAP-Quelltext der Schnittstellenmethode, die die AMDP-Methode ruft
    "! @parameter it_call  | Zeilen mit dem Aufruf der AMDP-Methode
    "! @parameter rt_lines | Methodenrumpf: der Aufruf in einem TRY-Block, der einen Fehler
    "!                       der Datenbankprozedur in ZCX_TDP umsetzt
    METHODS wrapper_source
      IMPORTING
        it_call         TYPE string_table
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! Setzt die Befunde der Generierung in Textzeilen um
    "! @parameter io_findings | Befunde der Sammeloperation
    "! @parameter rt_texts    | Je Befund eine Zeile: Meldungstyp, Objektart, Objektname und Text
    METHODS finding_texts
      IMPORTING
        io_findings     TYPE REF TO if_xco_gen_o_findings
      RETURNING
        VALUE(rt_texts) TYPE string_table.
    "! Gibt eine View mit dem Vertrag C1 für ABAP Cloud frei, damit Abnehmer in Tier 1 sie lesen können.
    "! @parameter iv_view      | Name der View
    "! @parameter iv_transport | Transportauftrag, in dem die Freigabe aufgezeichnet wird
    "! @parameter rv_message | Leer bei Erfolg, sonst der Grund, warum die Freigabe fehlt
    METHODS release_view
      IMPORTING
        iv_view           TYPE ztdp_object_name
        iv_transport      TYPE sxco_transport
      RETURNING
        VALUE(rv_message) TYPE string.
    "! Historie (ab Stufe 2): ein Satz je Änderung, Schlüssel Mandant, Batch und laufende Nummer
    "! @parameter io_put    | Sammeloperation, in die die Tabelle aufgenommen wird
    "! @parameter io_source | Quelltabelle im Dictionary
    "! @parameter is_spec   | Beschreibung der Tabelle
    "! @raising zcx_tdp | Ein Feld der Feldliste fehlt in der Quelltabelle
    METHODS add_his_table
      IMPORTING
        io_put    TYPE REF TO if_xco_gen_o_mass_put
        io_source TYPE REF TO if_xco_database_table
        is_spec   TYPE zif_tdp_generator=>ty_spec
      RAISING
        zcx_tdp.
    "! Stufe 3: übernimmt die Felder des Abbilds (übertragene Nichtschlüsselfelder) mit ihrem Typ.
    "! Betrags- und Mengenfelder behalten das Referenzfeld der Quelltabelle.
    "! In Stufe 1 und 2 kommt nichts hinzu.
    "! @parameter io_form   | Formular der Logtabelle oder der Historie
    "! @parameter io_source | Quelltabelle im Dictionary
    "! @parameter is_spec   | Beschreibung der Tabelle mit der Feldliste
    "! @raising zcx_tdp | Ein Feld des Abbilds fehlt in der Quelltabelle
    METHODS add_image_fields
      IMPORTING
        io_form   TYPE REF TO if_xco_gen_tabl_dbt_s_form
        io_source TYPE REF TO if_xco_database_table
        is_spec   TYPE zif_tdp_generator=>ty_spec
      RAISING
        zcx_tdp.
    "! Nimmt die Zugriffskontrolle einer Delta-View in die Sammeloperation auf. Sie trägt den Namen
    "! der View und lässt nur Benutzer mit der Berechtigung ZTDP_DLT für die Quelltabelle lesen.
    "! @parameter io_put  | Sammeloperation, in die die Zugriffskontrolle aufgenommen wird
    "! @parameter is_spec | Beschreibung der Tabelle; gebraucht werden Paket und Quelltabelle
    "! @parameter iv_view | Name der geschützten View
    "! @raising zcx_tdp | Der Tabellenname enthält unzulässige Zeichen
    METHODS add_access_control
      IMPORTING
        io_put  TYPE REF TO if_xco_gen_o_mass_put
        is_spec TYPE zif_tdp_generator=>ty_spec
        iv_view TYPE ztdp_object_name
      RAISING
        zcx_tdp.

ENDCLASS.


CLASS zcl_tdp_generator IMPLEMENTATION.

  METHOD zif_tdp_generator~build_sources.
    rs_sources = NEW zcl_tdp_gen_source( )->build( is_spec ).
  ENDMETHOD.


  METHOD zif_tdp_generator~generate.
    DATA lo_findings TYPE REF TO if_xco_gen_o_findings.
    DATA lv_failed TYPE abap_bool.

    " Prüft alle Namen, bevor irgendetwas angelegt wird
    DATA(ls_sources) = zif_tdp_generator~build_sources( is_spec ).
    " Ab Stufe 2 gibt es Historie und die View darauf; in Stufe 3 tragen beide die Feldwerte
    DATA(lv_with_history) = xsdbool( is_spec-tdp_level >= zif_tdp_constants=>tdp_level-history ).
    DATA(lv_history_title) = COND string( WHEN is_spec-tdp_level = zif_tdp_constants=>tdp_level-image
                                          THEN `Abbild` ELSE `Verlauf` ) ##NO_TEXT.

    IF is_spec-package IS INITIAL.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e023(ztdp).
    ENDIF.
    DATA(lo_source) = xco_abap_dictionary=>database_table( is_spec-tabname ).
    IF lo_source->exists( ) = abap_false.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e020(ztdp) WITH is_spec-tabname.
    ENDIF.
    rs_result-transport = resolve_transport( is_spec ).

    TRY.
        DATA(lo_put) = xco_generation=>environment->transported( rs_result-transport )->create_mass_put_operation( ).

        add_log_table( io_put    = lo_put
                       io_source = lo_source
                       is_spec   = is_spec ).
        add_dpt_table( io_put    = lo_put
                       io_source = lo_source
                       is_spec   = is_spec ).
        IF lv_with_history = abap_true.
          add_his_table( io_put    = lo_put
                         io_source = lo_source
                         is_spec   = is_spec ).
        ENDIF.
        add_class( io_put     = lo_put
                   is_spec    = is_spec
                   is_sources = ls_sources ).
        " Jede Delta-View bekommt ihre Zugriffskontrolle in derselben Operation
        add_view( io_put         = lo_put
                  is_spec        = is_spec
                  iv_name        = is_spec-view_state
                  iv_description = |TDP Delta Stand: { is_spec-tabname }|
                  it_source      = ls_sources-view ) ##NO_TEXT.
        add_access_control( io_put  = lo_put
                            is_spec = is_spec
                            iv_view = is_spec-view_state ).
        IF lv_with_history = abap_true.
          add_view( io_put         = lo_put
                    is_spec        = is_spec
                    iv_name        = is_spec-view_history
                    iv_description = |TDP Delta { lv_history_title }: { is_spec-tabname }|
                    it_source      = ls_sources-view_history ) ##NO_TEXT.
          add_access_control( io_put  = lo_put
                              is_spec = is_spec
                              iv_view = is_spec-view_history ).
        ENDIF.

        TRY.
            lo_findings = lo_put->execute( )->findings.
          CATCH cx_xco_gen_put_exception INTO DATA(lx_put).
            lo_findings = lx_put->findings.
            lv_failed = abap_true.
        ENDTRY.

      CATCH cx_xco_runtime_exception INTO DATA(lx_xco).
        RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno = '021'
                                                iv_v1    = is_spec-tabname
                                                iv_text  = lx_xco->get_text( )
                                                previous = lx_xco ).
    ENDTRY.

    rs_result-messages = ls_sources-messages.
    IF lo_findings IS BOUND.
      APPEND LINES OF finding_texts( lo_findings ) TO rs_result-messages.
      IF lo_findings->contain_errors( ) = abap_true.
        lv_failed = abap_true.
      ENDIF.
    ENDIF.

    IF lv_failed = abap_true.
      " Kurztext ist der erste Fehler; alle Befunde stehen in den Details
      DATA(lv_first_error) = VALUE string( ).
      LOOP AT rs_result-messages INTO DATA(lv_message) WHERE table_line CP 'E *' OR table_line CP 'A *'.
        lv_first_error = lv_message.
        EXIT.
      ENDLOOP.
      IF lv_first_error IS INITIAL AND rs_result-messages IS NOT INITIAL.
        lv_first_error = rs_result-messages[ 1 ].
      ENDIF.
      RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno   = '021'
                                              iv_v1      = is_spec-tabname
                                              iv_text    = lv_first_error
                                              it_details = rs_result-messages ).
    ENDIF.

    " Abnehmer in Tier 1 lesen nur freigegebene Views
    DATA(lt_views) = VALUE string_table( ( CONV string( is_spec-view_state ) ) ).
    IF lv_with_history = abap_true.
      APPEND CONV string( is_spec-view_history ) TO lt_views.
    ENDIF.
    LOOP AT lt_views INTO DATA(lv_view).
      DATA(lv_release_message) = release_view( iv_view      = CONV #( lv_view )
                                               iv_transport = rs_result-transport ).
      IF lv_release_message IS NOT INITIAL.
        APPEND lv_release_message TO rs_result-messages.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD resolve_transport.
    rv_transport = is_spec-transport.
    IF rv_transport IS NOT INITIAL.
      RETURN.
    ENDIF.

    " Ohne Angabe gilt der Auftrag, in dem das Paket der generierten Objekte gesperrt ist
    TRY.
        DATA(lo_lock) = xco_abap_repository=>object->devc->for( is_spec-package
                          )->if_xco_cts_changeable~get_object( )->get_lock( ).
        IF lo_lock->exists( ) = abap_true.
          rv_transport = xco_cts=>transport->for( lo_lock->get_transport( ) )->get_request( )->value.
        ENDIF.
      CATCH cx_xco_runtime_exception ##NO_HANDLER.
        " Kein Auftrag ermittelbar, siehe unten
    ENDTRY.

    IF rv_transport IS INITIAL.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e022(ztdp) WITH is_spec-package.
    ENDIF.
  ENDMETHOD.


  METHOD add_table.
    ro_form = io_put->for-tabl-for-database_table->add_object( iv_name
                )->set_package( is_spec-package
                )->create_form_specification( ).

    ro_form->set_short_description( CONV #( iv_description ) ).
    ro_form->set_delivery_class( xco_database_table=>delivery_class->l ).
    " Nur Anzeige: Die Tabellen lassen sich in der Datenvorschau ansehen, aber nicht von Hand pflegen
    ro_form->set_data_maintenance( xco_database_table=>data_maintenance->display ).
    ro_form->set_enhancement_category( xco_table=>enhancement_category->not_extensible ).
    ro_form->technical_settings-general_properties->set_data_class( xco_database_table=>data_class->appl1
      )->set_size_category( xco_database_table=>size_category->zero ).
  ENDMETHOD.


  METHOD add_source_key_fields.
    LOOP AT is_spec-fields INTO DATA(ls_field) WHERE is_key = abap_true.
      IF ( ls_field-is_client = abap_true AND iv_client = abap_false )
         OR ( ls_field-is_client = abap_false AND iv_others = abap_false ).
        CONTINUE.
      ENDIF.

      DATA(lo_source_field) = io_source->field( ls_field-fieldname ).
      IF lo_source_field->exists( ) = abap_false.
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e024(ztdp) WITH ls_field-fieldname is_spec-tabname.
      ENDIF.

      DATA(lo_field) = io_form->add_field( ls_field-fieldname ).
      lo_field->set_type( lo_source_field->content( )->get_type( ) ).
      lo_field->set_not_null( ).
      IF iv_as_key = abap_true.
        lo_field->set_key_indicator( ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD add_log_table.
    DATA(lo_form) = add_table( io_put         = io_put
                               is_spec        = is_spec
                               iv_name        = is_spec-log_table
                               iv_description = |TDP Log: { is_spec-tabname }| ) ##NO_TEXT.

    " Der Mandant der Quelltabelle steht vorn im Schlüssel. Damit ist die Logtabelle
    " mandantenabhängig, und ABAP SQL zeigt nur die Sätze des eigenen Mandanten.
    add_source_key_fields( io_form   = lo_form
                           io_source = io_source
                           is_spec   = is_spec
                           iv_client = abap_true
                           iv_others = abap_false
                           iv_as_key = abap_true ).
    " Die laufende Nummer aus der Datenbanksequenz ist über alle Mandanten eindeutig
    lo_form->add_field( 'TDP_SEQ' )->set_key_indicator( )->set_not_null(
      )->set_type( xco_abap_dictionary=>data_element( 'ZTDP_SEQNO' ) ).
    add_source_key_fields( io_form   = lo_form
                           io_source = io_source
                           is_spec   = is_spec
                           iv_client = abap_false
                           iv_others = abap_true
                           iv_as_key = abap_false ).
    lo_form->add_field( 'TDP_RECORDMODE' )->set_not_null(
      )->set_type( xco_abap_dictionary=>data_element( 'ZTDP_RECORDMODE' ) ).
    lo_form->add_field( 'TDP_CHANGED_AT' )->set_type( xco_abap_dictionary=>built_in_type->utclong ).
    " Stufe 3: die Feldwerte, die der Trigger mitschreibt
    add_image_fields( io_form   = lo_form
                      io_source = io_source
                      is_spec   = is_spec ).
  ENDMETHOD.


  METHOD add_dpt_table.
    DATA(lo_form) = add_table( io_put         = io_put
                               is_spec        = is_spec
                               iv_name        = is_spec-dpt_table
                               iv_description = |TDP Delta Pointer: { is_spec-tabname }| ) ##NO_TEXT.

    add_source_key_fields( io_form   = lo_form
                           io_source = io_source
                           is_spec   = is_spec
                           iv_client = abap_true
                           iv_others = abap_true
                           iv_as_key = abap_true ).
    lo_form->add_field( 'TDP_BATCH' )->set_not_null(
      )->set_type( xco_abap_dictionary=>data_element( 'ZTDP_BATCHNO' ) ).
    lo_form->add_field( 'TDP_CREATED_BATCH' )->set_not_null(
      )->set_type( xco_abap_dictionary=>data_element( 'ZTDP_BATCHNO' ) ).
    lo_form->add_field( 'TDP_DELETED' )->set_not_null(
      )->set_type( xco_abap_dictionary=>data_element( 'ABAP_BOOLEAN' ) ).
    lo_form->add_field( 'TDP_CHANGED_AT' )->set_type( xco_abap_dictionary=>built_in_type->utclong ).
  ENDMETHOD.


  METHOD add_class.
    DATA(lo_form) = io_put->for-clas->add_object( is_spec-amdp_class
                      )->set_package( is_spec-package
                      )->create_form_specification( ).

    lo_form->set_short_description( CONV #( |TDP Übertragung: { is_spec-tabname }| ) ) ##NO_TEXT.
    lo_form->definition->set_final( )->set_create_visibility( xco_abap_objects=>visibility->public ).
    lo_form->definition->add_interface( 'IF_AMDP_MARKER_HDB' ).
    lo_form->definition->add_interface( 'ZIF_TDP_TRANSFER' ).
    lo_form->definition->add_interface( 'ZIF_TDP_CLEANUP' ).
    lo_form->definition->add_interface( 'ZIF_TDP_STATISTICS' ).
    lo_form->definition->section-private->add_constant( 'C_TABNAME'
      )->set_type( xco_abap=>type-source->for( c_type-tabname )
      )->set_text_field_value( is_spec-tabname ).

    " Nach außen stehen normale Methoden, die Datenbankfehler in ZCX_TDP umsetzen
    lo_form->implementation->add_method( 'ZIF_TDP_TRANSFER~TRANSFER' )->set_source( wrapper_source( VALUE #(
      ( `        transfer_db( EXPORTING iv_batch    = iv_batch` )
      ( `                               iv_max_rows = iv_max_rows` )
      ( `                     IMPORTING ev_log_rows = rs_result-log_rows` )
      ( `                               ev_dpt_rows = rs_result-dpt_rows` )
      ( `                               ev_his_rows = rs_result-his_rows` )
      ( `                               ev_cnt_n    = rs_result-cnt_n` )
      ( `                               ev_cnt_c    = rs_result-cnt_c` )
      ( `                               ev_cnt_d    = rs_result-cnt_d ).` ) ) ) ) ##NO_TEXT.
    lo_form->implementation->add_method( 'ZIF_TDP_CLEANUP~CLEANUP' )->set_source( wrapper_source( VALUE #(
      ( `        cleanup_db( EXPORTING iv_min_batch   = iv_min_batch` )
      ( `                              iv_del_batch   = iv_del_batch` )
      ( `                    IMPORTING ev_his_deleted = rs_result-his_deleted` )
      ( `                              ev_dpt_deleted = rs_result-dpt_deleted ).` ) ) ) ) ##NO_TEXT.
    lo_form->implementation->add_method( 'ZIF_TDP_CLEANUP~RESET' )->set_source( wrapper_source( VALUE #(
      ( `        reset_db( ).` ) ) ) ).
    lo_form->implementation->add_method( 'ZIF_TDP_STATISTICS~GET_COUNTERS' )->set_source( wrapper_source( VALUE #(
      ( `        count_db( IMPORTING ev_log_rows      = rs_counters-log_rows` )
      ( `                            ev_log_oldest_at = rs_counters-log_oldest_at` )
      ( `                            ev_dpt_rows      = rs_counters-dpt_rows` )
      ( `                            ev_dpt_deleted   = rs_counters-dpt_deleted` )
      ( `                            ev_dpt_max_batch = rs_counters-dpt_max_batch` )
      ( `                            ev_his_rows      = rs_counters-his_rows` )
      ( `                            ev_his_min_batch = rs_counters-his_min_batch` )
      ( `                            ev_his_max_batch = rs_counters-his_max_batch ).` ) ) ) ) ##NO_TEXT.

    " Die Signaturen sind in allen Stufen gleich; ohne Historie bleiben deren Zähler null
    DATA(lt_tables) = VALUE string_table( ( CONV string( is_spec-log_table ) )
                                          ( CONV string( is_spec-dpt_table ) ) ).
    DATA(lt_cleanup_tables) = VALUE string_table( ( CONV string( is_spec-dpt_table ) ) ).
    IF is_spec-tdp_level >= zif_tdp_constants=>tdp_level-history.
      APPEND CONV string( is_spec-his_table ) TO lt_tables.
      APPEND CONV string( is_spec-his_table ) TO lt_cleanup_tables.
    ENDIF.

    add_amdp_method( io_form      = lo_form
                     iv_name      = `TRANSFER_DB`
                     it_importing = VALUE #( ( `IV_BATCH:` && c_type-batch_no )
                                             ( `IV_MAX_ROWS:` && c_type-row_count ) )
                     it_exporting = VALUE #( ( `EV_LOG_ROWS:` && c_type-row_count )
                                             ( `EV_DPT_ROWS:` && c_type-row_count )
                                             ( `EV_HIS_ROWS:` && c_type-row_count )
                                             ( `EV_CNT_N:` && c_type-row_count )
                                             ( `EV_CNT_C:` && c_type-row_count )
                                             ( `EV_CNT_D:` && c_type-row_count ) )
                     it_using     = lt_tables
                     it_source    = is_sources-transfer ).
    add_amdp_method( io_form      = lo_form
                     iv_name      = `CLEANUP_DB`
                     it_importing = VALUE #( ( `IV_MIN_BATCH:` && c_type-batch_no )
                                             ( `IV_DEL_BATCH:` && c_type-batch_no ) )
                     it_exporting = VALUE #( ( `EV_HIS_DELETED:` && c_type-row_count )
                                             ( `EV_DPT_DELETED:` && c_type-row_count ) )
                     it_using     = lt_cleanup_tables
                     it_source    = is_sources-cleanup ).
    " Leert dieselben Tabellen, in die die Übertragung schreibt
    add_amdp_method( io_form      = lo_form
                     iv_name      = `RESET_DB`
                     it_importing = VALUE #( )
                     it_exporting = VALUE #( ( `EV_DELETED:` && c_type-row_count ) )
                     it_using     = lt_tables
                     it_source    = is_sources-reset ).
    add_amdp_method( io_form      = lo_form
                     iv_name      = `COUNT_DB`
                     it_importing = VALUE #( )
                     it_exporting = VALUE #( ( `EV_LOG_ROWS:` && c_type-row_count )
                                             ( `EV_LOG_OLDEST_AT:UTCLONG` )
                                             ( `EV_DPT_ROWS:` && c_type-row_count )
                                             ( `EV_DPT_MAX_BATCH:` && c_type-batch_no )
                                             ( `EV_DPT_DELETED:` && c_type-row_count )
                                             ( `EV_HIS_ROWS:` && c_type-row_count )
                                             ( `EV_HIS_MIN_BATCH:` && c_type-batch_no )
                                             ( `EV_HIS_MAX_BATCH:` && c_type-batch_no ) )
                     it_using     = lt_tables
                     it_source    = is_sources-counters ).
  ENDMETHOD.


  METHOD add_amdp_method.
    " Parameter kommen als NAME:TYP; AMDP verlangt Wertübergabe
    DATA(lo_definition) = io_form->definition->section-private->add_method( CONV #( iv_name ) ).
    LOOP AT it_importing INTO DATA(lv_parameter).
      SPLIT lv_parameter AT `:` INTO DATA(lv_name) DATA(lv_type).
      lo_definition->add_importing_parameter( CONV #( lv_name ) )->set_pass_by_value(
        )->set_type( xco_abap=>type-source->for( lv_type ) ).
    ENDLOOP.
    LOOP AT it_exporting INTO lv_parameter.
      SPLIT lv_parameter AT `:` INTO lv_name lv_type.
      lo_definition->add_exporting_parameter( CONV #( lv_name ) )->set_pass_by_value(
        )->set_type( xco_abap=>type-source->for( lv_type ) ).
    ENDLOOP.
    lo_definition->add_exception( 'CX_AMDP_ERROR' ).

    DATA(lo_implementation) = io_form->implementation->add_method( CONV #( iv_name ) ).
    lo_implementation->amdp->mark_as_procedure(
      )->set_database_type( xco_amdp=>database_type->hdb
      )->set_database_language( xco_amdp=>database_language->sqlscript ).
    LOOP AT it_using INTO DATA(lv_table).
      lo_implementation->amdp->add_database_entity( xco_abap_dictionary=>database_table( CONV #( lv_table ) ) ).
    ENDLOOP.
    lo_implementation->set_source( it_source ).
  ENDMETHOD.


  METHOD add_view.
    DATA(lo_template) = xco_generation_ddls=>template->source( ).
    lo_template->set_short_description( CONV #( iv_description )
      )->set_abap_language_version( xco_abap=>language_version->standard
      )->set_source_origin( xco_data_definition=>source_origin->abap_development_tools
      )->set_source( concat_lines_of( table = it_source
                                      sep   = cl_abap_char_utilities=>newline ) ).

    io_put->for-ddls->add_object( iv_name
      )->set_package( is_spec-package
      )->set_template( lo_template ).
  ENDMETHOD.


  METHOD wrapper_source.
    rt_lines = VALUE #( ( `    TRY.` ) ).
    APPEND LINES OF it_call TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `      CATCH cx_amdp_error INTO DATA(lx_amdp).` )
      ( `        RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno = '011'` )
      ( `                                                iv_v1    = c_tabname` )
      ( `                                                iv_text  = lx_amdp->get_text( )` )
      ( `                                                previous = lx_amdp ).` )
      ( `    ENDTRY.` ) ) TO rt_lines ##NO_TEXT.
  ENDMETHOD.


  METHOD finding_texts.
    LOOP AT io_findings->get( ) INTO DATA(lo_finding).
      APPEND |{ lo_finding->message->value-msgty } { lo_finding->object_type } { lo_finding->object_name }: | &&
             |{ lo_finding->message->get_text( ) }| TO rt_texts.
    ENDLOOP.
  ENDMETHOD.

  METHOD release_view.
    TRY.
        DATA(lo_view) = xco_cds=>view_entity( iv_view ).

        " Eine schon freigegebene View bleibt unverändert
        TRY.
            IF lo_view->get_api_state( xco_ars=>release_contract->c1 )->get_release_state( )
               = xco_ars=>release_state->released.
              RETURN.
            ENDIF.
          CATCH cx_xco_runtime_exception ##NO_HANDLER.
            " Kein Freigabestand lesbar: dann wird er unten gesetzt
        ENDTRY.

        lo_view->set_api_state(
          io_release_contract = xco_ars=>release_contract->c1
          io_change_scenario  = xco_cts=>change_scenario->transported( iv_transport )
          io_api_state        = xco_ars=>api_state->released( VALUE #( ( xco_ars=>visibility->sap_cloud_platform ) ) ) ).

      CATCH cx_xco_runtime_exception INTO DATA(lx_xco).
        DATA lv_text TYPE c LENGTH 150.
        lv_text = lx_xco->get_text( ).
        MESSAGE w027(ztdp) WITH iv_view lv_text(50) lv_text+50(50) lv_text+100(50) INTO rv_message.
    ENDTRY.
  ENDMETHOD.

  METHOD add_his_table.
    DATA(lo_form) = add_table( io_put         = io_put
                               is_spec        = is_spec
                               iv_name        = is_spec-his_table
                               iv_description = |TDP Historie: { is_spec-tabname }| ) ##NO_TEXT.

    " Wie die Logtabelle mandantenabhängig. Batch und laufende Nummer geben die Lesereihenfolge vor.
    add_source_key_fields( io_form   = lo_form
                           io_source = io_source
                           is_spec   = is_spec
                           iv_client = abap_true
                           iv_others = abap_false
                           iv_as_key = abap_true ).
    lo_form->add_field( 'TDP_BATCH' )->set_key_indicator( )->set_not_null(
      )->set_type( xco_abap_dictionary=>data_element( 'ZTDP_BATCHNO' ) ).
    lo_form->add_field( 'TDP_SEQ' )->set_key_indicator( )->set_not_null(
      )->set_type( xco_abap_dictionary=>data_element( 'ZTDP_SEQNO' ) ).
    add_source_key_fields( io_form   = lo_form
                           io_source = io_source
                           is_spec   = is_spec
                           iv_client = abap_false
                           iv_others = abap_true
                           iv_as_key = abap_false ).
    lo_form->add_field( 'TDP_RECORDMODE' )->set_not_null(
      )->set_type( xco_abap_dictionary=>data_element( 'ZTDP_RECORDMODE' ) ).
    lo_form->add_field( 'TDP_CHANGED_AT' )->set_type( xco_abap_dictionary=>built_in_type->utclong ).
    " Stufe 3: die Feldwerte zum Änderungszeitpunkt, in derselben Reihenfolge wie in der Logtabelle
    add_image_fields( io_form   = lo_form
                      io_source = io_source
                      is_spec   = is_spec ).
  ENDMETHOD.

  METHOD add_image_fields.
    IF is_spec-tdp_level <> zif_tdp_constants=>tdp_level-image.
      RETURN.
    ENDIF.

    " Dieselbe Auswahl wie im SQLScript der Übertragung und im Trigger
    LOOP AT is_spec-fields INTO DATA(ls_field) WHERE is_key = abap_false AND in_view = abap_true.
      DATA(lo_source_field) = io_source->field( ls_field-fieldname ).
      IF lo_source_field->exists( ) = abap_false.
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e024(ztdp) WITH ls_field-fieldname is_spec-tabname.
      ENDIF.

      DATA(lo_content) = lo_source_field->content( ).
      DATA(lo_field) = io_form->add_field( ls_field-fieldname ).
      lo_field->set_type( lo_content->get_type( ) ).

      " Ohne Referenzfeld lässt das Dictionary kein Betrags- oder Mengenfeld zu.
      " Der Bezug zeigt wie in der Quelltabelle auf deren Währungs- oder Einheitenfeld.
      DATA(ls_reference) = lo_content->get( )-currency_quantity.
      IF ls_reference-reference_table IS NOT INITIAL AND ls_reference-reference_field IS NOT INITIAL.
        lo_field->currency_quantity->set_reference_table( ls_reference-reference_table
          )->set_reference_field( ls_reference-reference_field ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD add_access_control.
    DATA(lv_condition) = NEW zcl_tdp_gen_source( )->access_condition( is_spec-tabname ).

    DATA(lo_form) = io_put->for-dcls->add_object( iv_view
                      )->set_package( is_spec-package
                      )->create_form_specification( ).
    lo_form->set_short_description( CONV #( |TDP Delta lesen: { is_spec-tabname }| )
      )->set_abap_language_version( xco_abap=>language_version->standard ) ##NO_TEXT.

    DATA(lo_role) = lo_form->add_role( ).
    lo_role->add_annotation( 'MappingRole' )->value->build( )->add_boolean( abap_true ) ##NO_TEXT.
    lo_role->add_access_rule( iv_view )->set_where( xco_dcl=>condition->for( lv_condition ) ).
  ENDMETHOD.
ENDCLASS.

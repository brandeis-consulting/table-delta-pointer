"! Generiert die Entwicklungsobjekte einer überwachten Tabelle aus den Einstellungen:
"! stellt die Beschreibung für den Generator (Tier 2) zusammen, setzt den Status der Tabelle
"! und schreibt das Laufprotokoll.
CLASS zcl_tdp_generation DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Legt fest, womit die Klasse arbeitet; Tests übergeben hier ihre Doubles
    "! @parameter io_config     | Einstellungen; ohne Angabe die gespeicherten
    "! @parameter io_dictionary | Feldlisten; ohne Angabe die echten aus Tier 2
    "! @parameter io_generator  | Generator; ohne Angabe der echte aus Tier 2
    METHODS constructor
      IMPORTING
        io_config     TYPE REF TO zcl_tdp_config OPTIONAL
        io_dictionary TYPE REF TO zif_tdp_dictionary OPTIONAL
        io_generator  TYPE REF TO zif_tdp_generator OPTIONAL.

    "! Beschreibung für den Generator aus Einstellungen und Dictionary.
    "! Schlüssel, Mandantenfeld und Referenzfelder kommen aus dem Dictionary;
    "! die Feldeinstellungen bestimmen, welche Felder in der Delta-View stehen.
    "! @parameter iv_tabname   | Quelltabelle
    "! @parameter iv_transport | Transportauftrag für die generierten Objekte; wird unverändert übernommen
    "! @parameter rs_spec      | Namen der zu generierenden Objekte, Stufe, Paket und Feldliste
    "! @raising zcx_tdp        | Tabelle nicht eingerichtet, Feldeinstellungen fehlen oder nennen ein Feld,
    "!                           das die Tabelle nicht hat
    METHODS build_spec
      IMPORTING
        iv_tabname     TYPE ztdp_tabname
        iv_transport   TYPE sxco_transport OPTIONAL
      RETURNING
        VALUE(rs_spec) TYPE zif_tdp_generator=>ty_spec
      RAISING
        zcx_tdp.

    "! Legt die Objekte an oder ersetzt sie. Danach hat die Tabelle den Status Generiert.
    "! Die Methode schließt die Transaktion selbst ab und protokolliert den Lauf.
    "! @parameter iv_tabname   | Quelltabelle
    "! @parameter iv_transport | Leer: der Auftrag, in dem das Paket der generierten Objekte gesperrt ist
    "! @parameter rs_result    | Verwendeter Transportauftrag und Hinweise des Generators
    "! @raising zcx_tdp        | Tabelle hat Trigger (Status Aktiv oder Lücke), Einstellungen unvollständig
    "!                           oder Generierung fehlgeschlagen
    METHODS generate
      IMPORTING
        iv_tabname       TYPE ztdp_tabname
        iv_transport     TYPE sxco_transport OPTIONAL
      RETURNING
        VALUE(rs_result) TYPE zif_tdp_generator=>ty_result
      RAISING
        zcx_tdp.
    "! Einstellungen wurden geändert, die Namen oder Aufbau der generierten Objekte bestimmen
    "! (Stufe, Namensstamm, Delta-Pointer-Tabelle, übertragene Felder): Eine generierte Tabelle
    "! fällt auf den Status Neu zurück und lässt sich erst nach dem Generieren wieder aktivieren.
    "! Eine Tabelle mit Triggern (Aktiv, Lücke) bleibt unberührt. Die Methode schreibt nicht fest.
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter rv_marked | Der Status wurde zurückgesetzt
    CLASS-METHODS mark_outdated
      IMPORTING
        iv_tabname       TYPE ztdp_tabname
      RETURNING
        VALUE(rv_marked) TYPE abap_bool.

  PRIVATE SECTION.
    "! Einstellungen der überwachten Tabellen und des Verfahrens
    DATA mo_config TYPE REF TO zcl_tdp_config.
    "! Feldlisten der Quelltabellen aus dem Dictionary
    DATA mo_dictionary TYPE REF TO zif_tdp_dictionary.
    "! Generator, der die Objekte anlegt und aktiviert
    DATA mo_generator TYPE REF TO zif_tdp_generator.

    "! Schreibt Status, Ampel und Statustext der Tabelle; legt den Statussatz an, wenn er fehlt.
    "! Die übrigen Angaben eines vorhandenen Statussatzes bleiben stehen.
    "! @parameter iv_tabname     | Quelltabelle
    "! @parameter iv_status      | Neuer Status
    "! @parameter iv_criticality | Ampelfarbe zum Status
    "! @parameter iv_text        | Statustext, etwa die Fehlermeldung; leer löscht den bisherigen Text
    METHODS set_status
      IMPORTING
        iv_tabname     TYPE ztdp_tabname
        iv_status      TYPE ztdp_status
        iv_criticality TYPE ztdp_criticality
        iv_text        TYPE csequence OPTIONAL.

    "! Schreibt einen Satz der Laufart Generieren mit der Tabelle ins Laufprotokoll
    "! @parameter is_table      | Einstellungen der Tabelle; liefert Gruppe und Tabellenname
    "! @parameter iv_started_at | Beginn des Laufs; das Ende ist der Zeitpunkt des Aufrufs
    "! @parameter iv_result     | Ergebnis des Laufs: Erfolg, Warnung oder Fehler
    "! @parameter iv_text       | Meldungstext zum Lauf
    METHODS write_run_log
      IMPORTING
        is_table      TYPE ztdp_tab
        iv_started_at TYPE utclong
        iv_result     TYPE ztdp_result
        iv_text       TYPE csequence OPTIONAL.

ENDCLASS.


CLASS zcl_tdp_generation IMPLEMENTATION.

  METHOD constructor.
    mo_config = COND #( WHEN io_config IS BOUND THEN io_config ELSE NEW zcl_tdp_config( ) ).
    mo_dictionary = COND #( WHEN io_dictionary IS BOUND THEN io_dictionary ELSE zcl_tdp_db_factory=>get_dictionary( ) ).
    mo_generator = COND #( WHEN io_generator IS BOUND THEN io_generator ELSE zcl_tdp_db_factory=>get_generator( ) ).
  ENDMETHOD.


  METHOD build_spec.
    DATA(ls_table) = mo_config->get_table( iv_tabname ).
    DATA(ls_names) = mo_config->get_naming( )->get_names( ls_table-name_stem ).

    DATA(lt_settings) = mo_config->get_field_settings( iv_tabname ).
    IF lt_settings IS INITIAL.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e014(ztdp) WITH iv_tabname.
    ENDIF.
    DATA(lt_dictionary) = mo_dictionary->get_fields( iv_tabname ).

    " Jede Feldeinstellung muss zu einem Feld der Tabelle gehören
    LOOP AT lt_settings INTO DATA(ls_setting).
      IF NOT line_exists( lt_dictionary[ fieldname = ls_setting-fieldname ] ).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e024(ztdp) WITH ls_setting-fieldname iv_tabname.
      ENDIF.
    ENDLOOP.

    rs_spec = VALUE #( tabname      = iv_tabname
                       tdp_level    = ls_table-tdp_level
                       keep_dpt     = ls_table-keep_dpt
                       log_table    = ls_names-log_table
                       dpt_table    = ls_names-dpt_table
                       his_table    = ls_names-his_table
                       view_state   = ls_names-view_state
                       view_history = ls_names-view_history
                       amdp_class   = ls_names-amdp_class
                       package      = mo_config->get_global( )-gen_package
                       transport    = iv_transport ).

    LOOP AT lt_dictionary INTO DATA(ls_field).
      " Ein Feld ohne Einstellung, etwa nach einer Erweiterung der Tabelle, wird nicht übertragen
      ls_setting = VALUE #( lt_settings[ fieldname = ls_field-fieldname ] OPTIONAL ).
      APPEND VALUE #( fieldname   = ls_field-fieldname
                      is_key      = ls_field-is_key
                      is_client   = ls_field-is_client
                      in_view     = xsdbool( ls_field-is_key = abap_false
                                             AND ls_field-is_lob = abap_false
                                             AND ls_setting-transfer = abap_true )
                      is_amount   = ls_field-is_amount
                      is_quantity = ls_field-is_quantity
                      ref_field   = ls_field-ref_field ) TO rs_spec-fields.
    ENDLOOP.
  ENDMETHOD.


  METHOD generate.
    DATA(lv_started_at) = utclong_current( ).
    DATA(ls_table) = mo_config->get_table( iv_tabname ).

    " Neu generieren ändert die Logtabelle; solange Trigger hineinschreiben, ist das nicht zulässig
    SELECT SINGLE status FROM ztdp_stat
      WHERE tabname = @iv_tabname
      INTO @DATA(lv_status).
    IF lv_status = zif_tdp_constants=>status-active.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e019(ztdp) WITH iv_tabname.
    ENDIF.
    " Auch im Status Lücke bestehen die Trigger noch
    IF lv_status = zif_tdp_constants=>status-gap.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e008(ztdp) WITH iv_tabname lv_status.
    ENDIF.

    TRY.
        rs_result = mo_generator->generate( build_spec( iv_tabname   = iv_tabname
                                                        iv_transport = iv_transport ) ).

      CATCH zcx_tdp INTO DATA(lx_tdp).
        ROLLBACK WORK.
        DATA(lv_error_text) = lx_tdp->get_text( ).
        set_status( iv_tabname     = iv_tabname
                    iv_status      = zif_tdp_constants=>status-error
                    iv_criticality = zif_tdp_constants=>criticality-red
                    iv_text        = lv_error_text ).
        write_run_log( is_table      = ls_table
                       iv_started_at = lv_started_at
                       iv_result     = zif_tdp_constants=>run_result-error
                       iv_text       = lv_error_text ).
        COMMIT WORK.
        RAISE EXCEPTION lx_tdp.
    ENDTRY.

    set_status( iv_tabname     = iv_tabname
                iv_status      = zif_tdp_constants=>status-generated
                iv_criticality = zif_tdp_constants=>criticality-neutral ).
    write_run_log( is_table      = ls_table
                   iv_started_at = lv_started_at
                   iv_result     = COND #( WHEN rs_result-messages IS INITIAL
                                           THEN zif_tdp_constants=>run_result-success
                                           ELSE zif_tdp_constants=>run_result-warning )
                   iv_text       = COND string( WHEN rs_result-messages IS NOT INITIAL
                                                THEN rs_result-messages[ 1 ] ) ).
    COMMIT WORK.
  ENDMETHOD.


  METHOD set_status.
    DATA(lv_text) = CONV ztdp_stat-status_text( iv_text ).

    UPDATE ztdp_stat SET status      = @iv_status,
                         criticality = @iv_criticality,
                         status_text = @lv_text
      WHERE tabname = @iv_tabname.
    IF sy-subrc <> 0.
      DATA(ls_stat) = VALUE ztdp_stat( tabname     = iv_tabname
                                       status      = iv_status
                                       criticality = iv_criticality
                                       status_text = lv_text ).
      INSERT ztdp_stat FROM @ls_stat.
    ENDIF.
  ENDMETHOD.


  METHOD write_run_log.
    TRY.
        DATA(lv_run_id) = cl_system_uuid=>create_uuid_x16_static( ).
      CATCH cx_uuid_error.
        " Ohne Kennung kein Protokollsatz; der Status der Tabelle ist bereits gesetzt
        RETURN.
    ENDTRY.

    DATA(lv_ended_at) = utclong_current( ).
    DATA(ls_run) = VALUE ztdp_run( run_id       = lv_run_id
                                   run_type     = zif_tdp_constants=>run_type-generate
                                   group_id     = is_table-group_id
                                   started_at   = iv_started_at
                                   ended_at     = lv_ended_at
                                   duration_ms  = utclong_diff( high = lv_ended_at
                                                                low  = iv_started_at ) * 1000
                                   run_result   = iv_result
                                   message_text = iv_text
                                   started_by   = cl_abap_context_info=>get_user_technical_name( ) ).
    INSERT ztdp_run FROM @ls_run.
    DATA(ls_run_table) = VALUE ztdp_run_t( run_id  = lv_run_id
                                           tabname = is_table-tabname ).
    INSERT ztdp_run_t FROM @ls_run_table.
  ENDMETHOD.

  METHOD mark_outdated.
    MESSAGE w055(ztdp) WITH iv_tabname INTO DATA(lv_message).
    DATA(lv_text) = CONV ztdp_stat-status_text( lv_message ).

    " Nur aus dem Status Generiert: Neu und Fehler verlangen das Generieren ohnehin,
    " und solange Trigger bestehen, sind diese Einstellungen gesperrt
    UPDATE ztdp_stat SET status      = @zif_tdp_constants=>status-new_entry,
                         criticality = @zif_tdp_constants=>criticality-neutral,
                         status_text = @lv_text
      WHERE tabname = @iv_tabname
        AND status  = @zif_tdp_constants=>status-generated.
    rv_marked = xsdbool( sy-subrc = 0 ).
  ENDMETHOD.
ENDCLASS.

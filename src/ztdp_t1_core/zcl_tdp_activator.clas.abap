"! Aktiviert und deaktiviert die Änderungserfassung einer Tabelle.
"! Sequenz und Trigger legt die Datenbankschicht (Tier 2) sofort und unabhängig von der
"! Transaktion des Aufrufers an. Den Status in ZTDP_STAT schreibt der Aufrufer mit COMMIT WORK fest.
"! Beim Aktivieren setzt die Klasse nach dem Leeren der generierten Tabellen selbst COMMIT WORK ab.
"! Offene Änderungen des Aufrufers werden dabei mit festgeschrieben und lassen sich danach nicht
"! mehr zurückrollen.
CLASS zcl_tdp_activator DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Übernimmt Einstellungen und Datenbankschicht; beide lassen sich für Tests ersetzen
    "! @parameter io_config | Einstellungen; ohne Angabe die gespeicherten
    "! @parameter io_db     | Datenbankschicht; ohne Angabe die echte aus Tier 2
    METHODS constructor
      IMPORTING
        io_config TYPE REF TO zcl_tdp_config OPTIONAL
        io_db     TYPE REF TO zif_tdp_db OPTIONAL.

    "! Legt Sequenz und Trigger an und setzt den Startstand der Tabelle
    "! Vorher wird geprüft, ob die generierten Tabellen zu den Einstellungen passen; danach werden
    "! Logtabelle, Delta-Pointer-Tabelle und Historie geleert und das Leeren festgeschrieben.
    "! @parameter iv_tabname | Quelltabelle im Status Generiert, Aktiv oder Lücke
    "! @raising zcx_tdp | Tabelle nicht eingestellt, Status lässt die Aktivierung nicht zu, generierte
    "!                    Tabelle fehlt oder passt nicht zu den Einstellungen, Übertragungsklasse
    "!                    veraltet oder Sequenz und Trigger lassen sich nicht anlegen
    METHODS activate
      IMPORTING
        iv_tabname TYPE ztdp_tabname
      RAISING
        zcx_tdp.

    "! Entfernt die Trigger; danach fehlen Änderungen, bis neu initialisiert wird
    "! Der Status der Tabelle fällt auf Generiert zurück.
    "! @parameter iv_tabname | Quelltabelle
    "! @raising zcx_tdp | Tabelle nicht eingestellt, Namensstamm ungültig oder Fehler beim Entfernen
    METHODS deactivate
      IMPORTING
        iv_tabname TYPE ztdp_tabname
      RAISING
        zcx_tdp.

    "! Beschreibung der Trigger laut Einstellungen
    "! @parameter is_table | Einstellungen der Quelltabelle
    "! @parameter rs_spec  | Namen, Schlüsselfelder, änderungsrelevante Felder, Triggerart und
    "!                       Fehlerverhalten; in Stufe 3 zusätzlich die Felder des Abbilds
    "! @raising zcx_tdp | Namensstamm ungültig; in Stufe 3 auch, wenn Feldeinstellungen fehlen
    "!                    oder nicht zu den Feldern der Quelltabelle passen
    METHODS build_trigger_spec
      IMPORTING
        is_table       TYPE ztdp_tab
      RETURNING
        VALUE(rs_spec) TYPE zif_tdp_db=>ty_trigger_spec
      RAISING
        zcx_tdp.

  PRIVATE SECTION.
    "! Lesender Zugriff auf die Einstellungen
    DATA mo_config TYPE REF TO zcl_tdp_config.
    "! Datenbankschicht für Sequenz und Trigger
    DATA mo_db TYPE REF TO zif_tdp_db.

ENDCLASS.


CLASS zcl_tdp_activator IMPLEMENTATION.

  METHOD constructor.
    mo_config = COND #( WHEN io_config IS BOUND THEN io_config ELSE NEW zcl_tdp_config( ) ).
    mo_db = COND #( WHEN io_db IS BOUND THEN io_db ELSE zcl_tdp_db_factory=>get_db( ) ).
  ENDMETHOD.


  METHOD activate.
    DATA(ls_table) = mo_config->get_table( iv_tabname ).

    " Trigger schreiben in die Logtabelle; sie muss generiert sein.
    " Aus dem Status Lücke heraus ist die Aktivierung die Neuinitialisierung.
    SELECT SINGLE status FROM ztdp_stat
      WHERE tabname = @iv_tabname
      INTO @DATA(lv_status).
    IF lv_status <> zif_tdp_constants=>status-generated
       AND lv_status <> zif_tdp_constants=>status-active
       AND lv_status <> zif_tdp_constants=>status-gap.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e026(ztdp) WITH iv_tabname lv_status.
    ENDIF.

    DATA(ls_spec) = build_trigger_spec( ls_table ).
    DATA(ls_names) = mo_config->get_naming( )->get_names( ls_table-name_stem ).

    " Die generierten Tabellen müssen zu den Einstellungen passen, sonst stammen die Objekte aus
    " einem älteren Stand: Es gibt die Tabellen, die die Stufe verlangt, und außer Schlüssel und
    " technischen Spalten führen Logtabelle und Historie genau die Felder des Abbilds
    " (in Stufe 1 und 2 also keine), die Delta-Pointer-Tabelle keine.
    DATA(lt_expected) = VALUE string_table( ( CONV string( ls_names-log_table ) )
                                            ( CONV string( ls_names-dpt_table ) ) ).
    IF ls_table-tdp_level >= zif_tdp_constants=>tdp_level-history.
      APPEND CONV string( ls_names-his_table ) TO lt_expected.
    ENDIF.
    DATA(lt_image) = ls_spec-image_fields.
    SORT lt_image BY table_line.

    DATA(lo_dictionary) = zcl_tdp_db_factory=>get_dictionary( ).
    LOOP AT lt_expected INTO DATA(lv_expected).
      TRY.
          DATA(lt_columns) = lo_dictionary->get_fields( CONV #( lv_expected ) ).
        CATCH zcx_tdp INTO DATA(lx_missing).
          RAISE EXCEPTION TYPE zcx_tdp MESSAGE e034(ztdp) WITH lv_expected EXPORTING previous = lx_missing.
      ENDTRY.

      DATA(lt_values) = VALUE zif_tdp_db=>ty_fieldnames( ).
      LOOP AT lt_columns INTO DATA(ls_column).
        IF ls_column-fieldname NP 'TDP_*'
           AND NOT line_exists( ls_spec-key_fields[ table_line = ls_column-fieldname ] ).
          APPEND ls_column-fieldname TO lt_values.
        ENDIF.
      ENDLOOP.
      SORT lt_values BY table_line.
      IF lt_values <> COND #( WHEN lv_expected = ls_names-dpt_table THEN VALUE zif_tdp_db=>ty_fieldnames( )
                              ELSE lt_image ).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e034(ztdp) WITH lv_expected.
      ENDIF.
    ENDLOOP.

    " Aktivieren ist eine Initialisierung: Log, Delta-Pointer-Tabelle und Historie beginnen leer.
    " Das geschieht vor dem Anlegen der Trigger, damit keine neue Änderung mit verworfen wird.
    TRY.
        zcl_tdp_db_factory=>get_cleanup( ls_names-amdp_class )->reset( ).
      CATCH cx_sy_dyn_call_illegal_method INTO DATA(lx_outdated).
        " Die Klasse stammt aus einem älteren Stand des Generators
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e012(ztdp) WITH ls_names-amdp_class EXPORTING previous = lx_outdated.
    ENDTRY.
    " Die Trigger entstehen über eine eigene Datenbankverbindung. Das Leeren wird vorher
    " festgeschrieben, damit dort keine offene Änderung an der Logtabelle im Weg steht.
    COMMIT WORK.

    mo_db->ensure_sequence( ).
    mo_db->create_triggers( ls_spec ).

    " Startstand: Der Abnehmer liest ab dem nächsten Batch der Gruppe
    SELECT SINGLE last_batch FROM ztdp_ctl
      WHERE group_id = @ls_table-group_id
      INTO @DATA(lv_last_batch).

    DATA(ls_stat) = VALUE ztdp_stat( tabname      = iv_tabname
                                     status       = zif_tdp_constants=>status-active
                                     criticality  = zif_tdp_constants=>criticality-green
                                     init_batch   = lv_last_batch
                                     min_batch    = lv_last_batch + 1
                                     activated_at = utclong_current( )
                                     activated_by = cl_abap_context_info=>get_user_technical_name( ) ).
    " Der Satz wird vollständig ersetzt: Mit der Initialisierung beginnen auch Zähler, Statustext
    " und die Zeitpunkte von Übertragung, Cleanup und Prüfung neu.
    MODIFY ztdp_stat FROM @ls_stat.
  ENDMETHOD.


  METHOD deactivate.
    DATA(ls_table) = mo_config->get_table( iv_tabname ).

    " Zum Entfernen genügen die Namen der Trigger. Deaktivieren muss auch dann gehen,
    " wenn Feldliste oder Dictionary inzwischen nicht mehr zu den Einstellungen passen.
    DATA(ls_names) = mo_config->get_naming( )->get_names( ls_table-name_stem ).
    mo_db->drop_triggers( VALUE #( tabname        = iv_tabname
                                   trigger_insert = ls_names-trigger_insert
                                   trigger_update = ls_names-trigger_update
                                   trigger_delete = ls_names-trigger_delete ) ).

    UPDATE ztdp_stat SET status      = @zif_tdp_constants=>status-generated,
                         criticality = @zif_tdp_constants=>criticality-neutral
      WHERE tabname = @iv_tabname.
  ENDMETHOD.


  METHOD build_trigger_spec.
    DATA(ls_names) = mo_config->get_naming( )->get_names( is_table-name_stem ).

    rs_spec = VALUE #( tabname         = is_table-tabname
                       log_table       = ls_names-log_table
                       trigger_insert  = ls_names-trigger_insert
                       trigger_update  = ls_names-trigger_update
                       trigger_delete  = ls_names-trigger_delete
                       key_fields      = mo_config->get_key_fields( is_table-tabname )
                       relevant_fields = mo_config->get_relevant_fields( is_table-tabname )
                       tdp_level       = is_table-tdp_level
                       trigger_type    = is_table-trigger_type
                       error_mode      = is_table-error_mode ).

    " Stufe 3: Der Trigger schreibt die Felder des Abbilds mit. Die Auswahl ist dieselbe wie beim
    " Generieren von Logtabelle und Historie, deshalb kommt sie aus derselben Beschreibung.
    IF is_table-tdp_level = zif_tdp_constants=>tdp_level-image.
      DATA(ls_generation) = NEW zcl_tdp_generation( io_config = mo_config )->build_spec( is_table-tabname ).
      LOOP AT ls_generation-fields INTO DATA(ls_field) WHERE is_key = abap_false AND in_view = abap_true.
        APPEND ls_field-fieldname TO rs_spec-image_fields.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.

ENDCLASS.

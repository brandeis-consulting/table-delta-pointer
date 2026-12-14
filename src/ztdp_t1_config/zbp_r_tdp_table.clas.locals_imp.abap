"! Was die Sicherungsphase erledigt: Aktionen für den Hintergrundprozess und Tabellen,
"! deren generierte Objekte durch geänderte Einstellungen veraltet sind
CLASS lcl_requests DEFINITION FINAL.
  PUBLIC SECTION.
    TYPES:
      "! Vorgemerkte Aktion zu einer Quelltabelle
      BEGIN OF ty_request,
        action  TYPE zcl_tdp_action=>ty_action,
        tabname TYPE ztdp_tabname,
      END OF ty_request,
      "! Vorgemerkte Aktionen in der Reihenfolge, in der sie ausgelöst wurden
      ty_requests TYPE STANDARD TABLE OF ty_request WITH EMPTY KEY,
      "! Liste von Quelltabellen
      ty_tabnames TYPE STANDARD TABLE OF ztdp_tabname WITH EMPTY KEY.

    "! Aktionen, die die Sicherungsphase an den Hintergrundprozess übergibt
    CLASS-DATA gt_requests TYPE ty_requests.
    "! Quelltabellen, deren Status die Sicherungsphase auf Neu zurücksetzt
    CLASS-DATA gt_outdated TYPE ty_tabnames.

    "! Merkt die Tabelle vor: Ihre generierten Objekte passen nicht mehr zu den Einstellungen
    CLASS-METHODS mark_outdated
      IMPORTING
        iv_tabname TYPE ztdp_tabname.

    "! Solange Trigger bestehen können, sind die Einstellungen gesperrt, die Objekte und Trigger bestimmen
    "! @parameter iv_status | Status der Quelltabelle
    "! @parameter rv_result | abap_true bei Status Aktiv oder Lücke
    CLASS-METHODS has_triggers
      IMPORTING
        iv_status        TYPE ztdp_status
      RETURNING
        VALUE(rv_result) TYPE abap_bool.
ENDCLASS.

CLASS lcl_requests IMPLEMENTATION.

  METHOD mark_outdated.
    IF NOT line_exists( gt_outdated[ table_line = iv_tabname ] ).
      APPEND iv_tabname TO gt_outdated.
    ENDIF.
  ENDMETHOD.


  METHOD has_triggers.
    rv_result = xsdbool( iv_status = zif_tdp_constants=>status-active
                         OR iv_status = zif_tdp_constants=>status-gap ).
  ENDMETHOD.

ENDCLASS.


"! Handler der Tabelleneinstellungen: Vorschlagswerte und Feldliste beim Anlegen, Prüfungen beim
"! Sichern, Sperren je Status und die Aktionen Generieren, Aktivieren, Deaktivieren und Prüfen
CLASS lhc_table DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    "! Schlüssel, mit denen Tabelleneinstellungen gelesen werden
    TYPES ty_read_keys TYPE TABLE FOR READ IMPORT zr_tdp_table\\Table.
    "! Gelesene Tabelleneinstellungen
    TYPES ty_read_result TYPE TABLE FOR READ RESULT zr_tdp_table\\Table.
    "! Meldungen der Handlermethoden an die Oberfläche
    TYPES ty_reported TYPE RESPONSE FOR REPORTED EARLY zr_tdp_table.

    CONSTANTS:
      "! Zustandsbereiche der Meldungen, je Prüfung einer: Ein neuer Prüflauf ersetzt die alten Meldungen
      BEGIN OF c_state_area,
        table    TYPE string VALUE `VALIDATE_TABLE`,
        settings TYPE string VALUE `VALIDATE_SETTINGS`,
      END OF c_state_area.

    "! Globale Berechtigung: derzeit ohne eigenes Berechtigungsobjekt, alle Operationen sind erlaubt
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Table RESULT result.

    "! Steuert je Status, was erlaubt ist: Solange Trigger bestehen können (Aktiv, Lücke), sind Gruppe,
    "! Namensstamm, Stufe und der Schalter für die Delta-Pointer-Tabelle gesperrt und Löschen ist aus.
    "! Die Aktionen gibt es nur auf dem gespeicherten Stand und nur im jeweils passenden Status.
    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR Table RESULT result.

    "! Setzt beim Anlegen die Vorschlagswerte: Namensstamm aus dem Tabellennamen, Stufe 1 Stand,
    "! Zeilentrigger, Fehlerverhalten Abbrechen, Haltefristen 14 und 90 Tage, Schwellwerte für den
    "! Monitor (eine Million Logsätze, 30 Minuten Logalter); bereits gefüllte Werte bleiben erhalten
    METHODS setdefaults FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Table~setDefaults.

    "! Legt beim Anlegen die Feldliste der Quelltabelle aus dem Dictionary an, mit Vorschlag dazu,
    "! welche Felder übertragen werden und welche änderungsrelevant sind
    METHODS proposefields FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Table~proposeFields.

    "! Merkt eine Tabelle im Status Generiert zum Zurücksetzen auf Neu vor, wenn Stufe, Namensstamm oder
    "! der Schalter für die Delta-Pointer-Tabelle vom gespeicherten Stand abweichen (Meldung 055)
    METHODS markoutdated FOR DETERMINE ON SAVE
      IMPORTING keys FOR Table~markOutdated.

    "! Prüft beim Anlegen, dass das Dictionary die Quelltabelle liefert und dass sie außer dem
    "! Mandanten mindestens ein Schlüsselfeld hat
    METHODS validatetable FOR VALIDATE ON SAVE
      IMPORTING keys FOR Table~validateTable.

    "! Prüft die Einstellungen: Gruppe vorhanden, Namensstamm zulässig und von keiner anderen Tabelle
    "! belegt, Stufe gültig, nur unterstützte Werte (mit Delta-Pointer-Tabelle, Zeilentrigger,
    "! Abbrechen), Haltefrist der Historie ab Stufe 2. Solange Trigger bestehen können, gilt für Gruppe,
    "! Namensstamm, Stufe und Delta-Pointer-Tabelle der gespeicherte Stand (Meldung 056).
    METHODS validatesettings FOR VALIDATE ON SAVE
      IMPORTING keys FOR Table~validateSettings.

    "! Aktion Generieren: merkt das Generieren der Objekte zur Quelltabelle für den Hintergrundprozess vor
    METHODS generateobjects FOR MODIFY
      IMPORTING keys FOR ACTION Table~generateObjects RESULT result.

    "! Aktion Aktivieren: merkt das Aktivieren der Erfassung für den Hintergrundprozess vor
    METHODS activatecapture FOR MODIFY
      IMPORTING keys FOR ACTION Table~activateCapture RESULT result.

    "! Aktion Deaktivieren: merkt das Deaktivieren der Erfassung für den Hintergrundprozess vor
    METHODS deactivatecapture FOR MODIFY
      IMPORTING keys FOR ACTION Table~deactivateCapture RESULT result.

    "! Aktion Prüfen: merkt eine sofortige Prüfung der Quelltabelle für den Hintergrundprozess vor
    METHODS checknow FOR MODIFY
      IMPORTING keys FOR ACTION Table~checkNow RESULT result.

    "! Trägt die Aktion für die Sicherungsphase ein und liefert den Stand der Sätze danach
    "! @parameter it_keys     | Tabellen, für die die Aktion ausgelöst wurde
    "! @parameter iv_action   | Aktion für den Hintergrundprozess
    "! @parameter iv_text     | Bezeichnung der Aktion für die Erfolgsmeldung 050
    "! @parameter cs_reported | Erhält je Tabelle die Erfolgsmeldung
    "! @parameter rt_tables   | Tabelleneinstellungen nach dem Eintragen, als Ergebnis der Aktion
    METHODS request
      IMPORTING
        it_keys          TYPE ty_read_keys
        iv_action        TYPE zcl_tdp_action=>ty_action
        iv_text          TYPE csequence
      CHANGING
        cs_reported      TYPE ty_reported
      RETURNING
        VALUE(rt_tables) TYPE ty_read_result.

    "! Nachricht der Klasse ZTDP als RAP-Meldung
    METHODS message
      IMPORTING
        iv_number         TYPE symsgno
        iv_severity       TYPE if_abap_behv_message=>t_severity DEFAULT if_abap_behv_message=>severity-error
        iv_v1             TYPE clike OPTIONAL
        iv_v2             TYPE clike OPTIONAL
      RETURNING
        VALUE(ro_message) TYPE REF TO if_abap_behv_message.

    "! Ausnahme des Table Delta Pointer als RAP-Meldung
    METHODS message_from
      IMPORTING
        ix_tdp            TYPE REF TO zcx_tdp
      RETURNING
        VALUE(ro_message) TYPE REF TO if_abap_behv_message.

ENDCLASS.


CLASS lhc_table IMPLEMENTATION.

  METHOD get_global_authorizations.
    " Noch kein eigenes Berechtigungsobjekt: Alle Operationen sind erlaubt.
    " Der leere Rückgabewert bedeutet erlaubt.
    RETURN.
  ENDMETHOD.


  METHOD get_instance_features.
    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        FIELDS ( TableName )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_tables).
    IF lt_tables IS INITIAL.
      RETURN.
    ENDIF.

    SELECT tabname, status FROM ztdp_stat
      FOR ALL ENTRIES IN @lt_tables
      WHERE tabname = @lt_tables-TableName
      INTO TABLE @DATA(lt_status).

    LOOP AT lt_tables INTO DATA(ls_table).
      DATA(lv_status) = VALUE #( lt_status[ tabname = ls_table-TableName ]-status OPTIONAL ).
      DATA(lv_is_draft) = xsdbool( ls_table-%is_draft = if_abap_behv=>mk-on ).

      " Solange Trigger bestehen können (Aktiv, Lücke), bleiben die Felder gesperrt, die Namen und
      " Aufbau der generierten Objekte bestimmen. Sonst könnte aus der Lücke heraus mit Objekten
      " aktiviert werden, die nicht mehr zu den Einstellungen passen.
      DATA(lv_has_triggers) = lcl_requests=>has_triggers( lv_status ).
      DATA(lv_mandatory_or_locked) = COND #( WHEN lv_has_triggers = abap_true
                                             THEN if_abap_behv=>fc-f-read_only
                                             ELSE if_abap_behv=>fc-f-mandatory ).
      DATA(lv_free_or_locked) = COND #( WHEN lv_has_triggers = abap_true
                                        THEN if_abap_behv=>fc-f-read_only
                                        ELSE if_abap_behv=>fc-f-unrestricted ).

      " Aktionen wirken auf den gespeicherten Stand, nicht auf einen Entwurf. Generieren baut die
      " Logtabelle neu und ist deshalb gesperrt, solange Trigger hineinschreiben können.
      DATA(lv_generate) = xsdbool( lv_is_draft = abap_false AND lv_has_triggers = abap_false ).
      DATA(lv_activate) = xsdbool( lv_is_draft = abap_false
                                   AND ( lv_status = zif_tdp_constants=>status-generated
                                         OR lv_status = zif_tdp_constants=>status-gap
                                         OR lv_status = zif_tdp_constants=>status-active ) ).
      DATA(lv_deactivate) = xsdbool( lv_is_draft = abap_false AND lv_has_triggers = abap_true ).
      DATA(lv_check) = xsdbool( lv_is_draft = abap_false
                                AND ( lv_status = zif_tdp_constants=>status-active
                                      OR lv_status = zif_tdp_constants=>status-gap
                                      OR lv_status = zif_tdp_constants=>status-error ) ).

      APPEND VALUE #(
        %tky                      = ls_table-%tky
        %field-GroupId            = lv_mandatory_or_locked
        %field-NameStem           = lv_mandatory_or_locked
        %field-TdpLevel           = lv_free_or_locked
        %field-KeepDpt            = lv_free_or_locked
        %delete                   = COND #( WHEN lv_has_triggers = abap_true
                                            THEN if_abap_behv=>fc-o-disabled ELSE if_abap_behv=>fc-o-enabled )
        %action-generateObjects   = COND #( WHEN lv_generate = abap_true
                                            THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
        %action-activateCapture   = COND #( WHEN lv_activate = abap_true
                                            THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
        %action-deactivateCapture = COND #( WHEN lv_deactivate = abap_true
                                            THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
        %action-checkNow          = COND #( WHEN lv_check = abap_true
                                            THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
      ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD setdefaults.
    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        ALL FIELDS
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_tables).

    DATA(lo_naming) = NEW zcl_tdp_config( )->get_naming( ).

    " Vorschlagswerte laut Konzept; unterstützt sind bisher Zeilentrigger und Abbrechen.
    " Archivierung ausfiltern und Mandantenfilter sind nicht umgesetzt und bleiben leer.
    MODIFY ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        UPDATE FIELDS ( NameStem TdpLevel KeepDpt RetentionHistory RetentionDeleted TriggerType ErrorMode
                        ThresholdBacklog ThresholdLogAge )
        WITH VALUE #( FOR ls_table IN lt_tables
                      ( %tky             = ls_table-%tky
                        NameStem         = COND #( WHEN ls_table-NameStem IS INITIAL
                                                   THEN lo_naming->propose_stem( ls_table-TableName )
                                                   ELSE ls_table-NameStem )
                        TdpLevel         = COND #( WHEN ls_table-TdpLevel IS INITIAL
                                                   THEN zif_tdp_constants=>tdp_level-state
                                                   ELSE ls_table-TdpLevel )
                        KeepDpt          = abap_true
                        RetentionHistory = COND #( WHEN ls_table-RetentionHistory IS INITIAL
                                                   THEN 14 ELSE ls_table-RetentionHistory )
                        RetentionDeleted = COND #( WHEN ls_table-RetentionDeleted IS INITIAL
                                                   THEN 90 ELSE ls_table-RetentionDeleted )
                        TriggerType      = COND #( WHEN ls_table-TriggerType IS INITIAL
                                                   THEN zif_tdp_constants=>trigger_type-row
                                                   ELSE ls_table-TriggerType )
                        ErrorMode        = COND #( WHEN ls_table-ErrorMode IS INITIAL
                                                   THEN zif_tdp_constants=>error_mode-abort
                                                   ELSE ls_table-ErrorMode )
                        ThresholdBacklog = COND #( WHEN ls_table-ThresholdBacklog IS INITIAL
                                                   THEN 1000000 ELSE ls_table-ThresholdBacklog )
                        ThresholdLogAge  = COND #( WHEN ls_table-ThresholdLogAge IS INITIAL
                                                   THEN 30 ELSE ls_table-ThresholdLogAge ) ) )
      REPORTED DATA(lt_reported) ##NEEDED.
  ENDMETHOD.


  METHOD proposefields.
    DATA lt_create TYPE TABLE FOR CREATE zr_tdp_table\_Field.

    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        FIELDS ( TableName )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_tables).

    DATA(lo_dictionary) = zcl_tdp_db_factory=>get_dictionary( ).
    DATA(lv_counter) = 0.

    LOOP AT lt_tables INTO DATA(ls_table).
      TRY.
          DATA(lt_proposal) = lo_dictionary->propose_field_settings( ls_table-TableName ).
        CATCH zcx_tdp.
          " Die Tabelle gibt es nicht; das meldet die Prüfung beim Sichern
          CONTINUE.
      ENDTRY.

      APPEND VALUE #( %tky = ls_table-%tky ) TO lt_create ASSIGNING FIELD-SYMBOL(<ls_create>).
      LOOP AT lt_proposal INTO DATA(ls_proposal).
        lv_counter += 1.
        APPEND VALUE #( %cid          = |FIELD{ lv_counter }|
                        %is_draft     = ls_table-%is_draft
                        TableName     = ls_proposal-tabname
                        FieldName     = ls_proposal-fieldname
                        FieldPosition = ls_proposal-field_pos
                        IsKey         = ls_proposal-is_key
                        IsTransferred = ls_proposal-transfer
                        IsRelevant    = ls_proposal-relevant ) TO <ls_create>-%target.
      ENDLOOP.
    ENDLOOP.

    IF lt_create IS NOT INITIAL.
      MODIFY ENTITIES OF zr_tdp_table IN LOCAL MODE
        ENTITY Table
          CREATE BY \_Field
          FIELDS ( TableName FieldName FieldPosition IsKey IsTransferred IsRelevant )
          WITH lt_create
        REPORTED DATA(lt_reported) ##NEEDED
        FAILED DATA(lt_failed) ##NEEDED
        MAPPED DATA(lt_mapped) ##NEEDED.
    ENDIF.
  ENDMETHOD.


  METHOD markoutdated.
    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        FIELDS ( TableName TdpLevel NameStem KeepDpt )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_tables).

    " Nur der gespeicherte Stand zählt; ein Entwurf ändert an den generierten Objekten nichts
    LOOP AT lt_tables INTO DATA(ls_table) USING KEY id WHERE %is_draft = if_abap_behv=>mk-off.
      " Betroffen ist nur eine generierte Tabelle: Neu und Fehler verlangen das Generieren ohnehin,
      " und solange Trigger bestehen, sind diese Einstellungen gesperrt
      SELECT SINGLE status FROM ztdp_stat
        WHERE tabname = @ls_table-TableName
        INTO @DATA(lv_status).
      IF sy-subrc <> 0 OR lv_status <> zif_tdp_constants=>status-generated.
        CONTINUE.
      ENDIF.

      " Die Datenbank hat in dieser Phase noch den bisherigen Stand
      SELECT SINGLE tdp_level, name_stem, keep_dpt FROM ztdp_tab
        WHERE tabname = @ls_table-TableName
        INTO @DATA(ls_before).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      " Auch die Aktionen ändern den Satz, aber nicht diese Werte
      IF ( ls_before-tdp_level <> ls_table-TdpLevel
           OR ls_before-name_stem <> ls_table-NameStem
           OR ls_before-keep_dpt <> ls_table-KeepDpt )
         AND NOT line_exists( lcl_requests=>gt_outdated[ table_line = ls_table-TableName ] ).
        lcl_requests=>mark_outdated( ls_table-TableName ).
        APPEND VALUE #( %tky = ls_table-%tky
                        %msg = message( iv_number   = '055'
                                        iv_severity = if_abap_behv_message=>severity-information
                                        iv_v1       = ls_table-TableName ) ) TO reported-table.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD validatetable.
    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        FIELDS ( TableName )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_tables).

    DATA(lo_dictionary) = zcl_tdp_db_factory=>get_dictionary( ).

    LOOP AT lt_tables INTO DATA(ls_table).
      APPEND VALUE #( %tky        = ls_table-%tky
                      %state_area = c_state_area-table ) TO reported-table.

      TRY.
          DATA(lt_fields) = lo_dictionary->get_fields( ls_table-TableName ).
          " Die Delta-Views verknüpfen über die Schlüsselfelder ohne Mandant
          DATA(lv_has_key) = abap_false.
          LOOP AT lt_fields TRANSPORTING NO FIELDS WHERE is_key = abap_true AND is_client = abap_false.
            lv_has_key = abap_true.
            EXIT.
          ENDLOOP.
          IF lv_has_key = abap_false.
            APPEND VALUE #( %tky = ls_table-%tky ) TO failed-table.
            APPEND VALUE #( %tky               = ls_table-%tky
                            %state_area        = c_state_area-table
                            %msg               = message( iv_number = '052' iv_v1 = ls_table-TableName )
                            %element-TableName = if_abap_behv=>mk-on ) TO reported-table.
          ENDIF.

        CATCH zcx_tdp INTO DATA(lx_tdp).
          APPEND VALUE #( %tky = ls_table-%tky ) TO failed-table.
          APPEND VALUE #( %tky               = ls_table-%tky
                          %state_area        = c_state_area-table
                          %msg               = message_from( lx_tdp )
                          %element-TableName = if_abap_behv=>mk-on ) TO reported-table.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.


  METHOD validatesettings.
    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        FIELDS ( TableName GroupId NameStem TdpLevel KeepDpt RetentionHistory TriggerType ErrorMode )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_tables).

    DATA(lo_naming) = NEW zcl_tdp_config( )->get_naming( ).

    LOOP AT lt_tables INTO DATA(ls_table).
      DATA(lv_failed) = abap_false.
      APPEND VALUE #( %tky        = ls_table-%tky
                      %state_area = c_state_area-settings ) TO reported-table.

      " Solange Trigger bestehen können, gilt für diese Einstellungen der gespeicherte Stand.
      " Die Oberfläche sperrt die Felder; die Prüfung fängt einen Entwurf ab, der älter ist als die Aktivierung.
      DATA(lt_locked) = VALUE string_table( ).
      SELECT SINGLE status FROM ztdp_stat
        WHERE tabname = @ls_table-TableName
        INTO @DATA(lv_status).
      IF sy-subrc = 0 AND lcl_requests=>has_triggers( lv_status ) = abap_true.
        SELECT SINGLE group_id, name_stem, tdp_level, keep_dpt FROM ztdp_tab
          WHERE tabname = @ls_table-TableName
          INTO @DATA(ls_saved).
        IF sy-subrc = 0.
          IF ls_saved-group_id <> ls_table-GroupId.
            APPEND `GROUP_ID` TO lt_locked.
          ENDIF.
          IF ls_saved-name_stem <> ls_table-NameStem.
            APPEND `NAME_STEM` TO lt_locked.
          ENDIF.
          IF ls_saved-tdp_level <> ls_table-TdpLevel.
            APPEND `TDP_LEVEL` TO lt_locked.
          ENDIF.
          IF ls_saved-keep_dpt <> ls_table-KeepDpt.
            APPEND `KEEP_DPT` TO lt_locked.
          ENDIF.
        ENDIF.
      ENDIF.
      LOOP AT lt_locked INTO DATA(lv_locked).
        lv_failed = abap_true.
        APPEND VALUE #( %tky        = ls_table-%tky
                        %state_area = c_state_area-settings
                        %msg        = message( iv_number = '056'
                                               iv_v1     = ls_table-TableName
                                               iv_v2     = lv_locked ) ) TO reported-table.
      ENDLOOP.

      " Konsistenzgruppe
      IF ls_table-GroupId IS INITIAL.
        lv_failed = abap_true.
        APPEND VALUE #( %tky             = ls_table-%tky
                        %state_area      = c_state_area-settings
                        %msg             = message( iv_number = '054' )
                        %element-GroupId = if_abap_behv=>mk-on ) TO reported-table.
      ELSE.
        SELECT SINGLE @abap_true FROM ztdp_grp
          WHERE group_id = @ls_table-GroupId
          INTO @DATA(lv_group_exists) ##NEEDED.
        IF sy-subrc <> 0.
          lv_failed = abap_true.
          APPEND VALUE #( %tky             = ls_table-%tky
                          %state_area      = c_state_area-settings
                          %msg             = message( iv_number = '002' iv_v1 = ls_table-GroupId )
                          %element-GroupId = if_abap_behv=>mk-on ) TO reported-table.
        ENDIF.
      ENDIF.

      " Namensstamm: zulässig und von keiner anderen Tabelle belegt
      TRY.
          lo_naming->check_stem( ls_table-NameStem ).
          SELECT SINGLE tabname FROM ztdp_tab
            WHERE name_stem = @ls_table-NameStem
              AND tabname  <> @ls_table-TableName
            INTO @DATA(lv_other_table).
          IF sy-subrc = 0.
            lv_failed = abap_true.
            APPEND VALUE #( %tky              = ls_table-%tky
                            %state_area       = c_state_area-settings
                            %msg              = message( iv_number = '046'
                                                         iv_v1     = ls_table-NameStem
                                                         iv_v2     = lv_other_table )
                            %element-NameStem = if_abap_behv=>mk-on ) TO reported-table.
          ENDIF.
        CATCH zcx_tdp INTO DATA(lx_stem).
          lv_failed = abap_true.
          APPEND VALUE #( %tky              = ls_table-%tky
                          %state_area       = c_state_area-settings
                          %msg              = message_from( lx_stem )
                          %element-NameStem = if_abap_behv=>mk-on ) TO reported-table.
      ENDTRY.

      " Stufe: Stand, Verlauf oder Abbild
      IF ls_table-TdpLevel <> zif_tdp_constants=>tdp_level-state
         AND ls_table-TdpLevel <> zif_tdp_constants=>tdp_level-history
         AND ls_table-TdpLevel <> zif_tdp_constants=>tdp_level-image.
        lv_failed = abap_true.
        APPEND VALUE #( %tky              = ls_table-%tky
                        %state_area       = c_state_area-settings
                        %msg              = message( iv_number = '017' iv_v1 = 'TDP_LEVEL' iv_v2 = ls_table-TdpLevel )
                        %element-TdpLevel = if_abap_behv=>mk-on ) TO reported-table.
      ENDIF.
      " Noch nicht unterstützt: Betrieb ohne Delta-Pointer-Tabelle, Statement-Trigger, Schlucken
      IF ls_table-KeepDpt = abap_false.
        lv_failed = abap_true.
        APPEND VALUE #( %tky             = ls_table-%tky
                        %state_area      = c_state_area-settings
                        %msg             = message( iv_number = '017' iv_v1 = 'KEEP_DPT' iv_v2 = ls_table-KeepDpt )
                        %element-KeepDpt = if_abap_behv=>mk-on ) TO reported-table.
      ENDIF.
      IF ls_table-TriggerType <> zif_tdp_constants=>trigger_type-row.
        lv_failed = abap_true.
        APPEND VALUE #( %tky                 = ls_table-%tky
                        %state_area          = c_state_area-settings
                        %msg                 = message( iv_number = '017' iv_v1 = 'TRIGGER_TYPE' iv_v2 = ls_table-TriggerType )
                        %element-TriggerType = if_abap_behv=>mk-on ) TO reported-table.
      ENDIF.
      IF ls_table-ErrorMode <> zif_tdp_constants=>error_mode-abort.
        lv_failed = abap_true.
        APPEND VALUE #( %tky               = ls_table-%tky
                        %state_area        = c_state_area-settings
                        %msg               = message( iv_number = '017' iv_v1 = 'ERROR_MODE' iv_v2 = ls_table-ErrorMode )
                        %element-ErrorMode = if_abap_behv=>mk-on ) TO reported-table.
      ENDIF.

      " Ab Stufe 2 ist die Haltefrist der Historie Pflicht
      IF ls_table-TdpLevel >= zif_tdp_constants=>tdp_level-history AND ls_table-RetentionHistory <= 0.
        lv_failed = abap_true.
        APPEND VALUE #( %tky                      = ls_table-%tky
                        %state_area               = c_state_area-settings
                        %msg                      = message( iv_number = '047' )
                        %element-RetentionHistory = if_abap_behv=>mk-on ) TO reported-table.
      ENDIF.

      IF lv_failed = abap_true.
        APPEND VALUE #( %tky = ls_table-%tky ) TO failed-table.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD generateobjects.
    result = VALUE #( FOR ls_table IN request( EXPORTING it_keys     = CORRESPONDING #( keys )
                                                         iv_action   = zcl_tdp_action=>c_action-generate
                                                         iv_text     = 'Generieren'
                                               CHANGING  cs_reported = reported )
                      ( %tky = ls_table-%tky %param = ls_table ) ).
  ENDMETHOD.


  METHOD activatecapture.
    result = VALUE #( FOR ls_table IN request( EXPORTING it_keys     = CORRESPONDING #( keys )
                                                         iv_action   = zcl_tdp_action=>c_action-activate
                                                         iv_text     = 'Aktivieren'
                                               CHANGING  cs_reported = reported )
                      ( %tky = ls_table-%tky %param = ls_table ) ).
  ENDMETHOD.


  METHOD deactivatecapture.
    result = VALUE #( FOR ls_table IN request( EXPORTING it_keys     = CORRESPONDING #( keys )
                                                         iv_action   = zcl_tdp_action=>c_action-deactivate
                                                         iv_text     = 'Deaktivieren'
                                               CHANGING  cs_reported = reported )
                      ( %tky = ls_table-%tky %param = ls_table ) ).
  ENDMETHOD.


  METHOD checknow.
    result = VALUE #( FOR ls_table IN request( EXPORTING it_keys     = CORRESPONDING #( keys )
                                                         iv_action   = zcl_tdp_action=>c_action-check
                                                         iv_text     = 'Prüfen'
                                               CHANGING  cs_reported = reported )
                      ( %tky = ls_table-%tky %param = ls_table ) ).
  ENDMETHOD.


  METHOD request.
    " Die Leseanweisung trägt die angeforderten Felder in die Schlüsseltabelle ein
    DATA(lt_keys) = it_keys.

    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        FIELDS ( TableName NameStem )
        WITH lt_keys
      RESULT DATA(lt_tables).

    LOOP AT lt_tables INTO DATA(ls_table).
      APPEND VALUE #( action  = iv_action
                      tabname = ls_table-TableName ) TO lcl_requests=>gt_requests.
      APPEND VALUE #( %tky = ls_table-%tky
                      %msg = message( iv_number   = '050'
                                      iv_severity = if_abap_behv_message=>severity-success
                                      iv_v1       = iv_text
                                      iv_v2       = ls_table-TableName ) ) TO cs_reported-table.
    ENDLOOP.

    " Eine Änderung am Satz, damit die Sicherungsphase läuft und die Anforderung übergibt
    MODIFY ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        UPDATE FIELDS ( NameStem )
        WITH VALUE #( FOR ls_touch IN lt_tables ( %tky = ls_touch-%tky NameStem = ls_touch-NameStem ) )
      REPORTED DATA(lt_reported) ##NEEDED.

    lt_keys = it_keys.
    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Table
        ALL FIELDS
        WITH lt_keys
      RESULT rt_tables.
  ENDMETHOD.


  METHOD message.
    ro_message = new_message( id       = 'ZTDP'
                              number   = iv_number
                              severity = iv_severity
                              v1       = iv_v1
                              v2       = iv_v2 ).
  ENDMETHOD.


  METHOD message_from.
    ro_message = new_message( id       = ix_tdp->if_t100_message~t100key-msgid
                              number   = ix_tdp->if_t100_message~t100key-msgno
                              severity = if_abap_behv_message=>severity-error
                              v1       = ix_tdp->if_t100_dyn_msg~msgv1
                              v2       = ix_tdp->if_t100_dyn_msg~msgv2
                              v3       = ix_tdp->if_t100_dyn_msg~msgv3
                              v4       = ix_tdp->if_t100_dyn_msg~msgv4 ).
  ENDMETHOD.

ENDCLASS.


"! Handler der Feldeinstellungen einer Quelltabelle: Prüfungen beim Sichern und Vormerkung von
"! Tabellen, deren generierte Objekte durch geänderte Feldeinstellungen veraltet sind
CLASS lhc_field DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    "! Zustandsbereich der Meldungen aus der Prüfung der Feldeinstellungen
    CONSTANTS c_state_area TYPE string VALUE `VALIDATE_FIELDS`.

    "! Merkt eine Tabelle im Status Generiert zum Zurücksetzen auf Neu vor, wenn sich bei einem Feld
    "! geändert hat, ob es übertragen wird (Meldung 055)
    METHODS markoutdated FOR DETERMINE ON SAVE
      IMPORTING keys FOR Field~markOutdated.

    "! Prüft die Feldeinstellungen je Tabelle: Solange Trigger bestehen können, gilt für Übertragen und
    "! änderungsrelevant der gespeicherte Stand; Felder mit großem Inhalt werden nicht übertragen;
    "! mindestens ein Nichtschlüsselfeld muss änderungsrelevant sein
    METHODS validatefields FOR VALIDATE ON SAVE
      IMPORTING keys FOR Field~validateFields.

ENDCLASS.


CLASS lhc_field IMPLEMENTATION.

  METHOD markoutdated.
    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Field
        FIELDS ( TableName FieldName IsTransferred )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_fields).

    " Nur der gespeicherte Stand zählt; ein Entwurf ändert an den generierten Objekten nichts
    LOOP AT lt_fields INTO DATA(ls_field) USING KEY id WHERE %is_draft = if_abap_behv=>mk-off.
      IF line_exists( lcl_requests=>gt_outdated[ table_line = ls_field-TableName ] ).
        CONTINUE.
      ENDIF.

      " Betroffen ist nur eine generierte Tabelle
      SELECT SINGLE status FROM ztdp_stat
        WHERE tabname = @ls_field-TableName
        INTO @DATA(lv_status).
      IF sy-subrc <> 0 OR lv_status <> zif_tdp_constants=>status-generated.
        CONTINUE.
      ENDIF.

      " Die Datenbank hat in dieser Phase noch den bisherigen Stand.
      " Ob ein Feld änderungsrelevant ist, steht nur im Trigger, nicht in den generierten Objekten.
      SELECT SINGLE transfer FROM ztdp_fld
        WHERE tabname   = @ls_field-TableName
          AND fieldname = @ls_field-FieldName
        INTO @DATA(lv_before).
      IF sy-subrc = 0 AND lv_before <> ls_field-IsTransferred.
        lcl_requests=>mark_outdated( ls_field-TableName ).
        APPEND VALUE #( TableName = ls_field-TableName
                        %msg      = new_message( id       = 'ZTDP'
                                                 number   = '055'
                                                 severity = if_abap_behv_message=>severity-information
                                                 v1       = ls_field-TableName ) ) TO reported-table.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD validatefields.
    " Die Regeln gelten je Tabelle, also über alle Felder der betroffenen Tabellen
    READ ENTITIES OF zr_tdp_table IN LOCAL MODE
      ENTITY Field BY \_Table
        FIELDS ( TableName )
        WITH CORRESPONDING #( keys )
      RESULT DATA(lt_tables).
    SORT lt_tables BY %is_draft TableName.
    DELETE ADJACENT DUPLICATES FROM lt_tables COMPARING %is_draft TableName.

    DATA(lo_dictionary) = zcl_tdp_db_factory=>get_dictionary( ).

    LOOP AT lt_tables INTO DATA(ls_table).
      READ ENTITIES OF zr_tdp_table IN LOCAL MODE
        ENTITY Table BY \_Field
          FIELDS ( TableName FieldName IsKey IsTransferred IsRelevant )
          WITH VALUE #( ( %tky = ls_table-%tky ) )
        RESULT DATA(lt_fields).

      TRY.
          DATA(lt_dictionary) = lo_dictionary->get_fields( ls_table-TableName ).
        CATCH zcx_tdp.
          " Die Tabelle gibt es nicht; das meldet die Prüfung der Tabelle
          CLEAR lt_dictionary.
      ENDTRY.

      " Solange Trigger bestehen können, gilt der gespeicherte Stand der Feldeinstellungen:
      " Übertragen bestimmt die generierten Objekte, änderungsrelevant den Trigger
      SELECT SINGLE status FROM ztdp_stat
        WHERE tabname = @ls_table-TableName
        INTO @DATA(lv_status).
      IF sy-subrc <> 0.
        CLEAR lv_status.
      ENDIF.
      DATA(lv_locked) = lcl_requests=>has_triggers( lv_status ).
      IF lv_locked = abap_true.
        SELECT fieldname, transfer, relevant FROM ztdp_fld
          WHERE tabname = @ls_table-TableName
          INTO TABLE @DATA(lt_saved).
      ELSE.
        CLEAR lt_saved.
      ENDIF.

      DATA(lv_relevant_exists) = abap_false.
      LOOP AT lt_fields INTO DATA(ls_field).
        APPEND VALUE #( %tky        = ls_field-%tky
                        %state_area = c_state_area ) TO reported-field.

        IF ls_field-IsKey = abap_false AND ls_field-IsRelevant = abap_true.
          lv_relevant_exists = abap_true.
        ENDIF.

        IF lv_locked = abap_true.
          DATA(ls_saved) = VALUE #( lt_saved[ fieldname = ls_field-FieldName ] OPTIONAL ).
          IF ls_saved-fieldname IS NOT INITIAL
             AND ( ls_saved-transfer <> ls_field-IsTransferred OR ls_saved-relevant <> ls_field-IsRelevant ).
            APPEND VALUE #( %tky = ls_field-%tky ) TO failed-field.
            APPEND VALUE #( %tky                   = ls_field-%tky
                            %state_area            = c_state_area
                            %path                  = VALUE #( table-%tky = ls_table-%tky )
                            %msg                   = new_message( id       = 'ZTDP'
                                                                  number   = '056'
                                                                  severity = if_abap_behv_message=>severity-error
                                                                  v1       = ls_field-TableName
                                                                  v2       = ls_field-FieldName )
                            %element-IsTransferred = COND #( WHEN ls_saved-transfer <> ls_field-IsTransferred
                                                             THEN if_abap_behv=>mk-on )
                            %element-IsRelevant    = COND #( WHEN ls_saved-relevant <> ls_field-IsRelevant
                                                             THEN if_abap_behv=>mk-on ) ) TO reported-field.
          ENDIF.
        ENDIF.

        " Felder mit großem Inhalt werden nie übertragen
        IF ls_field-IsTransferred = abap_true
           AND VALUE #( lt_dictionary[ fieldname = ls_field-FieldName ]-is_lob OPTIONAL ) = abap_true.
          APPEND VALUE #( %tky = ls_field-%tky ) TO failed-field.
          APPEND VALUE #( %tky                   = ls_field-%tky
                          %state_area            = c_state_area
                          %path                  = VALUE #( table-%tky = ls_table-%tky )
                          %msg                   = new_message( id       = 'ZTDP'
                                                                number   = '049'
                                                                severity = if_abap_behv_message=>severity-error
                                                                v1       = ls_field-FieldName )
                          %element-IsTransferred = if_abap_behv=>mk-on ) TO reported-field.
        ENDIF.
      ENDLOOP.

      " Ohne ein änderungsrelevantes Nichtschlüsselfeld würde nie eine Änderung erfasst
      IF lv_relevant_exists = abap_false AND lt_fields IS NOT INITIAL.
        LOOP AT lt_fields INTO ls_field WHERE IsKey = abap_false.
          APPEND VALUE #( %tky = ls_field-%tky ) TO failed-field.
          APPEND VALUE #( %tky                = ls_field-%tky
                          %state_area         = c_state_area
                          %path               = VALUE #( table-%tky = ls_table-%tky )
                          %msg                = new_message( id       = 'ZTDP'
                                                             number   = '048'
                                                             severity = if_abap_behv_message=>severity-error )
                          %element-IsRelevant = if_abap_behv=>mk-on ) TO reported-field.
          EXIT.
        ENDLOOP.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


"! Sicherungsphase: setzt den Status von Tabellen mit veralteten Objekten zurück und
"! übergibt die eingetragenen Aktionen an den Hintergrundprozess
CLASS lsc_zr_tdp_table DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
    METHODS cleanup_finalize REDEFINITION.
ENDCLASS.


CLASS lsc_zr_tdp_table IMPLEMENTATION.

  METHOD save_modified.
    " Nur Vormerkungen zu Sätzen, die in diesem Sicherungslauf geändert werden; eine Vormerkung
    " aus einem abgebrochenen Vorgang derselben Sitzung bleibt so ohne Wirkung

    " Geänderte Einstellungen, zu denen die generierten Objekte nicht mehr passen: Die Tabelle fällt
    " auf den Status Neu zurück, Aktivieren geht erst wieder nach dem Generieren.
    " Die Meldung dazu hat die Determination schon ausgegeben.
    LOOP AT lcl_requests=>gt_outdated INTO DATA(lv_outdated).
      IF line_exists( update-table[ KEY id TableName = lv_outdated ] )
         OR line_exists( update-field[ KEY id TableName = lv_outdated ] ).
        zcl_tdp_generation=>mark_outdated( lv_outdated ).
      ENDIF.
    ENDLOOP.
    CLEAR lcl_requests=>gt_outdated.

    LOOP AT lcl_requests=>gt_requests INTO DATA(ls_request).
      IF NOT line_exists( update-table[ KEY id TableName = ls_request-tabname ] ).
        CONTINUE.
      ENDIF.
      TRY.
          zcl_tdp_bg_action=>enqueue( iv_action  = ls_request-action
                                      iv_tabname = ls_request-tabname ).
        CATCH zcx_tdp INTO DATA(lx_tdp).
          " In der Sicherungsphase gibt es kein Zurück mehr; der Benutzer erfährt es als Meldung
          APPEND VALUE #( TableName = ls_request-tabname
                          %msg      = new_message( id       = lx_tdp->if_t100_message~t100key-msgid
                                                   number   = lx_tdp->if_t100_message~t100key-msgno
                                                   severity = if_abap_behv_message=>severity-error
                                                   v1       = lx_tdp->if_t100_dyn_msg~msgv1
                                                   v2       = lx_tdp->if_t100_dyn_msg~msgv2
                                                   v3       = lx_tdp->if_t100_dyn_msg~msgv3
                                                   v4       = lx_tdp->if_t100_dyn_msg~msgv4 ) ) TO reported-table.
      ENDTRY.
    ENDLOOP.
    CLEAR lcl_requests=>gt_requests.
  ENDMETHOD.


  METHOD cleanup_finalize.
    CLEAR lcl_requests=>gt_requests.
    CLEAR lcl_requests=>gt_outdated.
  ENDMETHOD.

ENDCLASS.

"! Tier 2: baut die Quelltexte der generierten Objekte einer überwachten Tabelle
"! (Stufe 1 bis 3): das SQLScript der Übertragung und des Cleanups sowie die Views.
"! Reine Textaufbereitung ohne Datenbank- oder Repository-Zugriff.
"! Alle Namen werden geprüft, weil sie unverändert in Quelltext eingehen.
CLASS zcl_tdp_gen_source DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Prüft die Beschreibung und baut alle Quelltexte: SQLScript für Übertragung, Cleanup,
    "! Initialisierung und Zähler, die Delta-View und ab Stufe 2 die View auf die Historie
    "! @parameter is_spec    | Beschreibung der Tabelle
    "! @parameter rs_sources | Quelltexte und Hinweise; ein ausgelassenes Feld wird einmal gemeldet
    "! @raising zcx_tdp | Unzulässiger Name, fehlender Schlüssel oder nicht unterstützte Einstellung
    METHODS build
      IMPORTING
        is_spec           TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rs_sources) TYPE zif_tdp_generator=>ty_sources
      RAISING
        zcx_tdp.
    "! Bedingung der Zugriffskontrolle einer Delta-View: Gelesen werden darf nur mit der Berechtigung
    "! ZTDP_DLT für die Quelltabelle und Aktivität 03 (Anzeigen). Die Prüfung hängt nicht an einer
    "! Spalte der View, sondern gilt für die ganze View.
    "! @parameter iv_tabname   | Quelltabelle
    "! @parameter rv_condition | Bedingung für die WHERE-Klausel der Zugriffsregel
    "! @raising zcx_tdp | Der Tabellenname enthält unzulässige Zeichen
    METHODS access_condition
      IMPORTING
        iv_tabname          TYPE ztdp_tabname
      RETURNING
        VALUE(rv_condition) TYPE string
      RAISING
        zcx_tdp.

  PRIVATE SECTION.
    "! Liste von Feldnamen
    TYPES ty_names TYPE STANDARD TABLE OF string WITH EMPTY KEY.

    "! Zeichen, aus denen ein Name bestehen darf
    CONSTANTS c_allowed_chars TYPE string VALUE `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_`.
    "! Platzhalter für den Namen in den Zeilenvorlagen von LINES_FOR
    CONSTANTS c_placeholder TYPE string VALUE `&1`.

    "! Prüft die Beschreibung, bevor Quelltext entsteht: Stufe, Delta-Pointer-Tabelle,
    "! alle Namen und mindestens ein Schlüsselfeld außer dem Mandanten
    "! @parameter is_spec | Beschreibung der Tabelle
    "! @raising zcx_tdp | Unbekannte Stufe, Betrieb ohne Delta-Pointer-Tabelle, unzulässiger Name
    "!                    oder kein Schlüsselfeld außer dem Mandanten
    METHODS check_spec
      IMPORTING
        is_spec TYPE zif_tdp_generator=>ty_spec
      RAISING
        zcx_tdp.

    "! Lässt nur Namen aus Großbuchstaben, Ziffern und Unterstrich zu
    "! @parameter iv_name | Name einer Tabelle, eines Felds, einer View oder einer Klasse
    "! @raising zcx_tdp | Der Name ist leer oder enthält andere Zeichen
    METHODS check_name
      IMPORTING
        iv_name TYPE clike
      RAISING
        zcx_tdp.

    "! Ab Stufe 2 gibt es die Historie
    "! @parameter is_spec   | Beschreibung der Tabelle
    "! @parameter rv_result | Die Tabelle hat Stufe 2 oder 3
    METHODS has_history
      IMPORTING
        is_spec          TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rv_result) TYPE abap_bool.

    "! Alle Schlüsselfelder in Großschreibung, einschließlich Mandant
    "! @parameter is_spec  | Beschreibung der Tabelle
    "! @parameter rt_names | Namen in der Reihenfolge der Feldliste
    METHODS key_names
      IMPORTING
        is_spec         TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rt_names) TYPE ty_names.

    "! Schlüsselfelder ohne Mandant in Kleinschreibung, für die Views
    "! @parameter is_spec  | Beschreibung der Tabelle
    "! @parameter rt_names | Namen in der Reihenfolge der Feldliste
    METHODS view_key_names
      IMPORTING
        is_spec         TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rt_names) TYPE ty_names.

    "! Felder des Abbilds in Großschreibung: die übertragenen Nichtschlüsselfelder.
    "! Leer außerhalb von Stufe 3. Logtabelle, Historie und Trigger führen genau diese Felder.
    "! @parameter is_spec  | Beschreibung der Tabelle
    "! @parameter rt_names | Namen in der Reihenfolge der Feldliste
    METHODS image_names
      IMPORTING
        is_spec         TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rt_names) TYPE ty_names.

    "! Eine Zeile je Name. Der Platzhalter &1 in der Vorlage wird durch den Namen ersetzt.
    "! @parameter it_names     | Namen, aus denen je eine Zeile entsteht
    "! @parameter iv_template  | Vorlage der Zeile mit dem Platzhalter &1
    "! @parameter iv_separator | Wird an jede Zeile außer der letzten angehängt
    "! @parameter iv_last      | Wird an die letzte Zeile angehängt
    "! @parameter rt_lines     | Die erzeugten Zeilen; leer, wenn es keine Namen gibt
    METHODS lines_for
      IMPORTING
        it_names        TYPE ty_names
        iv_template     TYPE string
        iv_separator    TYPE string DEFAULT `,`
        iv_last         TYPE string OPTIONAL
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! SQLScript der Übertragung: hält die sichtbaren Logsätze bis zur Höchstzahl fest, zählt sie
    "! je Recordmode, schreibt ab Stufe 2 die Historie, schreibt die Delta-Pointer-Tabelle mit dem
    "! letzten Logsatz je Schlüssel fort und löscht genau die festgehaltenen Logsätze
    "! @parameter is_spec  | Beschreibung der Tabelle
    "! @parameter rt_lines | Rumpf der AMDP-Methode
    METHODS build_transfer
      IMPORTING
        is_spec         TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! Schreibt die festgehaltenen Logsätze mit dem Batch des Laufs in die Historie
    "! @parameter is_spec  | Beschreibung der Tabelle
    "! @parameter rt_lines | Abschnitt für das SQLScript der Übertragung
    METHODS transfer_history_lines
      IMPORTING
        is_spec         TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! SQLScript des Cleanups: löscht die Historie vor dem ältesten noch lesbaren Batch und
    "! gelöschte Schlüssel der Delta-Pointer-Tabelle, deren Haltefrist abgelaufen ist
    "! @parameter is_spec  | Beschreibung der Tabelle
    "! @parameter rt_lines | Rumpf der AMDP-Methode
    METHODS build_cleanup
      IMPORTING
        is_spec         TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! Elemente der übertragenen Nichtschlüsselfelder für eine View, das letzte ohne Komma.
    "! Betrags- und Mengenfelder brauchen ihr Referenzfeld in der View; fehlt es, bleibt das Feld weg.
    "! @parameter is_spec     | Beschreibung der Tabelle
    "! @parameter iv_alias | Alias der Datenquelle, aus der die Felder kommen
    "! @parameter et_lines    | Zeilen der Feldliste, bei Betrag und Menge mit Annotation davor
    "! @parameter et_messages | Hinweise zu ausgelassenen Feldern
    METHODS view_field_lines
      IMPORTING
        is_spec     TYPE zif_tdp_generator=>ty_spec
        iv_alias    TYPE string
      EXPORTING
        et_lines    TYPE string_table
        et_messages TYPE string_table.

    "! Quelltext der Delta-View Stand: Delta-Pointer-Tabelle im Lesefenster, verbunden mit der
    "! Quelltabelle; der Recordmode ergibt sich aus Löschkennzeichen und Batch der Anlage
    "! @parameter is_spec     | Beschreibung der Tabelle
    "! @parameter et_lines    | Quelltext der View
    "! @parameter et_messages | Hinweise zu ausgelassenen Feldern
    METHODS build_view
      IMPORTING
        is_spec     TYPE zif_tdp_generator=>ty_spec
      EXPORTING
        et_lines    TYPE string_table
        et_messages TYPE string_table.

    "! View auf die Historie: in Stufe 2 der Verlauf, in Stufe 3 zusätzlich mit den Feldwerten
    "! @parameter is_spec     | Beschreibung der Tabelle
    "! @parameter et_lines    | Quelltext der View
    "! @parameter et_messages | Hinweise zu ausgelassenen Feldern; nur in Stufe 3
    METHODS build_history_view
      IMPORTING
        is_spec     TYPE zif_tdp_generator=>ty_spec
      EXPORTING
        et_lines    TYPE string_table
        et_messages TYPE string_table.

    "! Leert Log, Delta-Pointer-Tabelle und Historie für die Initialisierung
    "! @parameter is_spec  | Beschreibung der Tabelle
    "! @parameter rt_lines | Rumpf der AMDP-Methode
    METHODS build_reset
      IMPORTING
        is_spec         TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rt_lines) TYPE string_table.

    "! Zählt Log, Delta-Pointer-Tabelle und Historie für den Monitor
    "! @parameter is_spec  | Beschreibung der Tabelle
    "! @parameter rt_lines | Rumpf der AMDP-Methode
    METHODS build_counters
      IMPORTING
        is_spec         TYPE zif_tdp_generator=>ty_spec
      RETURNING
        VALUE(rt_lines) TYPE string_table.

ENDCLASS.


CLASS zcl_tdp_gen_source IMPLEMENTATION.

  METHOD build.
    check_spec( is_spec ).

    rs_sources-transfer = build_transfer( is_spec ).
    rs_sources-cleanup = build_cleanup( is_spec ).
    rs_sources-reset = build_reset( is_spec ).
    rs_sources-counters = build_counters( is_spec ).
    build_view( EXPORTING is_spec     = is_spec
                IMPORTING et_lines    = rs_sources-view
                          et_messages = rs_sources-messages ).
    IF has_history( is_spec ) = abap_true.
      build_history_view( EXPORTING is_spec     = is_spec
                          IMPORTING et_lines    = rs_sources-view_history
                                    et_messages = DATA(lt_messages) ).
      " Dasselbe ausgelassene Feld wird nur einmal gemeldet
      LOOP AT lt_messages INTO DATA(lv_message).
        IF NOT line_exists( rs_sources-messages[ table_line = lv_message ] ).
          APPEND lv_message TO rs_sources-messages.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD check_spec.
    IF is_spec-tdp_level <> zif_tdp_constants=>tdp_level-state
       AND is_spec-tdp_level <> zif_tdp_constants=>tdp_level-history
       AND is_spec-tdp_level <> zif_tdp_constants=>tdp_level-image.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e017(ztdp) WITH 'TDP_LEVEL' is_spec-tdp_level.
    ENDIF.
    " Noch nicht umgesetzt: der Betrieb ohne Delta-Pointer-Tabelle
    IF is_spec-keep_dpt = abap_false.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e017(ztdp) WITH 'KEEP_DPT' is_spec-keep_dpt.
    ENDIF.

    check_name( is_spec-tabname ).
    check_name( is_spec-log_table ).
    check_name( is_spec-dpt_table ).
    check_name( is_spec-view_state ).
    check_name( is_spec-amdp_class ).
    IF has_history( is_spec ) = abap_true.
      check_name( is_spec-his_table ).
      check_name( is_spec-view_history ).
    ENDIF.
    LOOP AT is_spec-fields INTO DATA(ls_field).
      check_name( ls_field-fieldname ).
      IF ls_field-ref_field IS NOT INITIAL.
        check_name( ls_field-ref_field ).
      ENDIF.
    ENDLOOP.

    " Die Views führen die Schlüsselfelder ohne Mandant
    IF view_key_names( is_spec ) IS INITIAL.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e014(ztdp) WITH is_spec-tabname.
    ENDIF.
  ENDMETHOD.


  METHOD check_name.
    DATA(lv_name) = CONV string( iv_name ).
    IF lv_name IS INITIAL OR NOT lv_name CO c_allowed_chars.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e013(ztdp) WITH lv_name.
    ENDIF.
  ENDMETHOD.


  METHOD has_history.
    rv_result = xsdbool( is_spec-tdp_level = zif_tdp_constants=>tdp_level-history
                         OR is_spec-tdp_level = zif_tdp_constants=>tdp_level-image ).
  ENDMETHOD.


  METHOD key_names.
    LOOP AT is_spec-fields INTO DATA(ls_field) WHERE is_key = abap_true.
      APPEND CONV string( ls_field-fieldname ) TO rt_names.
    ENDLOOP.
  ENDMETHOD.


  METHOD view_key_names.
    LOOP AT is_spec-fields INTO DATA(ls_field) WHERE is_key = abap_true AND is_client = abap_false.
      APPEND to_lower( CONV string( ls_field-fieldname ) ) TO rt_names.
    ENDLOOP.
  ENDMETHOD.


  METHOD image_names.
    IF is_spec-tdp_level <> zif_tdp_constants=>tdp_level-image.
      RETURN.
    ENDIF.
    LOOP AT is_spec-fields INTO DATA(ls_field) WHERE is_key = abap_false AND in_view = abap_true.
      APPEND CONV string( ls_field-fieldname ) TO rt_names.
    ENDLOOP.
  ENDMETHOD.


  METHOD lines_for.
    DATA(lv_count) = lines( it_names ).
    LOOP AT it_names INTO DATA(lv_name).
      DATA(lv_line) = replace( val = iv_template sub = c_placeholder with = lv_name occ = 0 ).
      IF sy-tabix < lv_count.
        lv_line = lv_line && iv_separator.
      ELSE.
        lv_line = lv_line && iv_last.
      ENDIF.
      APPEND lv_line TO rt_lines.
    ENDLOOP.
  ENDMETHOD.


  METHOD build_transfer.
    DATA(lt_keys) = key_names( is_spec ).
    DATA(lt_image) = image_names( is_spec ).
    DATA(lv_log) = to_lower( CONV string( is_spec-log_table ) ).
    DATA(lv_dpt) = to_lower( CONV string( is_spec-dpt_table ) ).

    " Spaltennamen der Quelltabelle stehen in Anführungszeichen, damit auch Namen
    " funktionieren, die in SQL reserviert sind.
    rt_lines = VALUE #(
      ( `    DECLARE lv_deleted BIGINT;` )
      ( `` )
      ( `    ev_dpt_rows = 0;` )
      ( `    ev_his_rows = 0;` )
      ( `` )
      ( `    -- Sichtbare (committete) Logsaetze einmal festhalten.` )
      ( `    -- NO_INLINE verhindert, dass die Abfrage in die folgenden Anweisungen` )
      ( `    -- hineingezogen und dort mit einem neueren Stand erneut ausgefuehrt wird.` )
      ( `    lt_log = SELECT tdp_seq,` ) ) ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `                    "&1"` iv_last = `,` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `                    tdp_recordmode,` )
      ( |                    tdp_changed_at{ COND string( WHEN lt_image IS NOT INITIAL THEN `,` ) }| ) ) TO rt_lines.
    " Stufe 3: die Feldwerte des Abbilds
    APPEND LINES OF lines_for( it_names = lt_image iv_template = `                    "&1"` ) TO rt_lines.
    " Ein After-Image zaehlt als Aenderung; das Before-Image dazu wird nicht eigens gezaehlt
    APPEND LINES OF VALUE string_table(
      ( |               FROM { lv_log }| )
      ( `              ORDER BY tdp_seq` )
      ( `              LIMIT :iv_max_rows` )
      ( `               WITH HINT( NO_INLINE );` )
      ( `` )
      ( `    SELECT COUNT(*),` )
      ( `           COALESCE( SUM( CASE tdp_recordmode WHEN 'N' THEN 1 ELSE 0 END ), 0 ),` )
      ( `           COALESCE( SUM( CASE tdp_recordmode WHEN 'C' THEN 1 WHEN 'A' THEN 1 ELSE 0 END ), 0 ),` )
      ( `           COALESCE( SUM( CASE tdp_recordmode WHEN 'D' THEN 1 ELSE 0 END ), 0 )` )
      ( `      INTO ev_log_rows, ev_cnt_n, ev_cnt_c, ev_cnt_d` )
      ( `      FROM :lt_log;` )
      ( `` )
      ( `    IF :ev_log_rows > 0 THEN` )
      ( `` ) ) TO rt_lines ##NO_TEXT.

    IF has_history( is_spec ) = abap_true.
      APPEND LINES OF transfer_history_lines( is_spec ) TO rt_lines.
    ENDIF.

    APPEND LINES OF VALUE string_table(
      ( `      -- DPT fortschreiben: je Schluessel der letzte Logsatz` )
      ( `      lt_key = SELECT` ) ) TO rt_lines ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `                 "&1"` iv_last = `,` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `                 tdp_recordmode,` )
      ( `                 tdp_changed_at,` )
      ( `                 has_new` )
      ( `            FROM ( SELECT` ) ) TO rt_lines.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `                     "&1"` iv_last = `,` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `                     tdp_recordmode,` )
      ( `                     tdp_changed_at,` )
      ( `                     ROW_NUMBER() OVER ( PARTITION BY` ) ) TO rt_lines.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `                         "&1"` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `                       ORDER BY tdp_seq DESC ) AS rn,` )
      ( `                     MAX( CASE tdp_recordmode WHEN 'N' THEN 1 ELSE 0 END ) OVER ( PARTITION BY` ) ) TO rt_lines ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `                         "&1"` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `                       ) AS has_new` )
      ( `                     FROM :lt_log )` )
      ( `           WHERE rn = 1;` )
      ( `` )
      ( |      MERGE INTO { lv_dpt } AS p| )
      ( `        USING ( SELECT` ) ) TO rt_lines ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `                  "&1"` iv_last = `,` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `                  tdp_recordmode,` )
      ( `                  tdp_changed_at,` )
      ( `                  has_new` )
      ( `                 FROM :lt_key ) AS s` )
      ( `           ON` ) ) TO rt_lines ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `              p."&1" = s."&1"` iv_separator = ` AND` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `        WHEN MATCHED THEN UPDATE SET` )
      ( `             p.tdp_batch         = :iv_batch,` )
      ( `             p.tdp_created_batch = CASE WHEN s.has_new = 1 THEN :iv_batch ELSE p.tdp_created_batch END,` )
      ( `             p.tdp_deleted       = CASE WHEN s.tdp_recordmode = 'D' THEN 'X' ELSE '' END,` )
      ( `             p.tdp_changed_at    = s.tdp_changed_at` )
      ( `        WHEN NOT MATCHED THEN INSERT (` ) ) TO rt_lines ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `             "&1"` iv_last = `,` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `             tdp_batch,` )
      ( `             tdp_created_batch,` )
      ( `             tdp_deleted,` )
      ( `             tdp_changed_at )` )
      ( `          VALUES (` ) ) TO rt_lines.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `             s."&1"` iv_last = `,` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `             :iv_batch,` )
      ( `             CASE WHEN s.has_new = 1 THEN :iv_batch ELSE 0 END,` )
      ( `             CASE WHEN s.tdp_recordmode = 'D' THEN 'X' ELSE '' END,` )
      ( `             s.tdp_changed_at );` )
      ( `      ev_dpt_rows = ::ROWCOUNT;` )
      ( `` )
      ( `      -- Genau die festgehaltenen Logsaetze loeschen` )
      ( |      DELETE FROM { lv_log } WHERE tdp_seq IN ( SELECT tdp_seq FROM :lt_log );| )
      ( `      lv_deleted = ::ROWCOUNT;` )
      ( `      IF :lv_deleted <> :ev_log_rows THEN` )
      ( `        SIGNAL SQL_ERROR_CODE 10001` )
      ( `          SET MESSAGE_TEXT = 'TDP: Anzahl geloeschter Logsaetze weicht von der festgehaltenen Menge ab';` )
      ( `      END IF;` )
      ( `` )
      ( `    END IF;` ) ) TO rt_lines ##NO_TEXT.
  ENDMETHOD.


  METHOD transfer_history_lines.
    DATA(lt_keys) = key_names( is_spec ).
    DATA(lt_image) = image_names( is_spec ).
    DATA(lv_his) = to_lower( CONV string( is_spec-his_table ) ).
    DATA(lv_more) = COND string( WHEN lt_image IS NOT INITIAL THEN `,` ).

    rt_lines = VALUE #(
      ( `      -- Historie: jeden festgehaltenen Logsatz mit dem Batch dieses Laufs schreiben` )
      ( |      INSERT INTO { lv_his } (| ) ) ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `             "&1"` iv_last = `,` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `             tdp_batch,` )
      ( `             tdp_seq,` )
      ( `             tdp_recordmode,` )
      ( |             tdp_changed_at{ COND string( WHEN lt_image IS INITIAL THEN ` )` ELSE `,` ) }| ) ) TO rt_lines.
    APPEND LINES OF lines_for( it_names = lt_image iv_template = `             "&1"` iv_last = ` )` ) TO rt_lines.
    APPEND `        SELECT` TO rt_lines.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `             "&1"` iv_last = `,` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `             :iv_batch,` )
      ( `             tdp_seq,` )
      ( `             tdp_recordmode,` )
      ( |             tdp_changed_at{ lv_more }| ) ) TO rt_lines.
    APPEND LINES OF lines_for( it_names = lt_image iv_template = `             "&1"` ) TO rt_lines.
    APPEND LINES OF VALUE string_table(
      ( `          FROM :lt_log;` )
      ( `      ev_his_rows = ::ROWCOUNT;` )
      ( `` ) ) TO rt_lines ##NO_TEXT.
  ENDMETHOD.


  METHOD build_cleanup.
    DATA(lv_dpt) = to_lower( CONV string( is_spec-dpt_table ) ).

    IF has_history( is_spec ) = abap_true.
      rt_lines = VALUE #(
        ( `    -- Historie: alle Batches vor dem aeltesten noch lesbaren` )
        ( |    DELETE FROM { to_lower( CONV string( is_spec-his_table ) ) }| )
        ( `     WHERE tdp_batch < :iv_min_batch;` )
        ( `    ev_his_deleted = ::ROWCOUNT;` )
        ( `` ) ) ##NO_TEXT.
    ELSE.
      rt_lines = VALUE #(
        ( `    ev_his_deleted = 0;` )
        ( `` ) ).
    ENDIF.

    APPEND LINES OF VALUE string_table(
      ( `    -- DPT: geloeschte Schluessel nach Ablauf ihrer Haltefrist` )
      ( |    DELETE FROM { lv_dpt }| )
      ( `     WHERE tdp_deleted = 'X'` )
      ( `       AND tdp_batch < :iv_del_batch;` )
      ( `    ev_dpt_deleted = ::ROWCOUNT;` ) ) TO rt_lines ##NO_TEXT.
  ENDMETHOD.


  METHOD view_field_lines.
    CLEAR: et_lines, et_messages.

    LOOP AT is_spec-fields INTO DATA(ls_field) WHERE is_key = abap_false AND in_view = abap_true.
      DATA(lv_name) = to_lower( CONV string( ls_field-fieldname ) ).

      IF ls_field-is_amount = abap_true OR ls_field-is_quantity = abap_true.
        DATA(lv_ref_in_view) = abap_false.
        IF ls_field-ref_field IS NOT INITIAL.
          LOOP AT is_spec-fields TRANSPORTING NO FIELDS
               WHERE fieldname = ls_field-ref_field
                 AND is_client = abap_false
                 AND ( is_key = abap_true OR in_view = abap_true ).
            lv_ref_in_view = abap_true.
            EXIT.
          ENDLOOP.
        ENDIF.
        IF lv_ref_in_view = abap_false.
          MESSAGE w025(ztdp) WITH ls_field-fieldname ls_field-ref_field INTO DATA(lv_message).
          APPEND lv_message TO et_messages.
          CONTINUE.
        ENDIF.

        DATA(lv_ref) = to_lower( CONV string( ls_field-ref_field ) ).
        IF ls_field-is_amount = abap_true.
          APPEND |      @Semantics.amount.currencyCode: '{ lv_ref }'| TO et_lines ##NO_TEXT.
        ELSE.
          APPEND |      @Semantics.quantity.unitOfMeasure: '{ lv_ref }'| TO et_lines ##NO_TEXT.
        ENDIF.
      ENDIF.

      APPEND |      { iv_alias }.{ lv_name },| TO et_lines.
    ENDLOOP.

    " Das letzte Element der Liste endet ohne Komma
    DATA(lv_last) = lines( et_lines ).
    IF lv_last > 0.
      ASSIGN et_lines[ lv_last ] TO FIELD-SYMBOL(<lv_last_field>).
      <lv_last_field> = substring( val = <lv_last_field> len = strlen( <lv_last_field> ) - 1 ).
    ENDIF.
  ENDMETHOD.


  METHOD build_view.
    CLEAR: et_lines, et_messages.

    DATA(lt_keys) = view_key_names( is_spec ).
    DATA(lv_src) = to_lower( CONV string( is_spec-tabname ) ).
    DATA(lv_dpt) = to_lower( CONV string( is_spec-dpt_table ) ).

    " Die Werte kommen aus der Quelltabelle: Stand zum Lesezeitpunkt
    view_field_lines( EXPORTING is_spec     = is_spec
                                iv_alias    = `src`
                      IMPORTING et_lines    = DATA(lt_fields)
                                et_messages = et_messages ).

    " Die Zugriffskontrolle zur View legt der Generator mit an (ACCESS_CONDITION)
    et_lines = VALUE #(
      ( `@AccessControl.authorizationCheck: #CHECK` )
      ( |@EndUserText.label: 'TDP Delta Stand: { is_spec-tabname }'| )
      ( |define view entity { is_spec-view_state }| )
      ( `  with parameters` )
      ( `    p_from : ztdp_batchno,` )
      ( `    p_to   : ztdp_batchno` )
      ( |  as select from { lv_dpt } as dpt| )
      ( |    left outer join { lv_src } as src| )
      ( `      on` ) ) ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `          src.&1 = dpt.&1` iv_separator = ` and` ) TO et_lines.
    APPEND `{` TO et_lines.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `  key dpt.&1` iv_last = `,` ) TO et_lines.
    APPEND LINES OF VALUE string_table(
      ( `      dpt.tdp_batch,` )
      ( `      dpt.tdp_changed_at,` )
      ( `      cast( case when dpt.tdp_deleted = 'X' then 'D'` )
      ( `                 when dpt.tdp_created_batch > $parameters.p_from then 'N'` )
      ( `                 else 'C'` )
      ( |            end as ztdp_recordmode preserving type ) as tdp_recordmode{ COND string( WHEN lt_fields IS NOT INITIAL THEN `,` ) }| ) ) TO et_lines ##NO_TEXT.
    APPEND LINES OF lt_fields TO et_lines.
    APPEND LINES OF VALUE string_table(
      ( `}` )
      ( `where` )
      ( `      dpt.tdp_batch >  $parameters.p_from` )
      ( `  and dpt.tdp_batch <= $parameters.p_to` )
      ( `  and (` )
      ( `       dpt.tdp_deleted = 'X'` )
      ( |    or src.{ lt_keys[ 1 ] } is not null| )
      ( `  )` ) ) TO et_lines ##NO_TEXT.
  ENDMETHOD.


  METHOD build_history_view.
    CLEAR: et_lines, et_messages.

    DATA(lt_keys) = view_key_names( is_spec ).
    DATA(lv_his) = to_lower( CONV string( is_spec-his_table ) ).
    DATA(lv_with_image) = xsdbool( is_spec-tdp_level = zif_tdp_constants=>tdp_level-image ).

    " Stufe 3: Die Werte kommen aus der Historie, also der Stand zum Änderungszeitpunkt
    IF lv_with_image = abap_true.
      view_field_lines( EXPORTING is_spec     = is_spec
                                  iv_alias    = `his`
                        IMPORTING et_lines    = DATA(lt_fields)
                                  et_messages = et_messages ).
    ENDIF.

    " Ein Satz je Änderung; Batch und laufende Nummer geben die Lesereihenfolge vor.
    " Die Zugriffskontrolle zur View legt der Generator mit an (ACCESS_CONDITION).
    et_lines = VALUE #(
      ( `@AccessControl.authorizationCheck: #CHECK` )
      ( |@EndUserText.label: 'TDP Delta { COND string( WHEN lv_with_image = abap_true THEN `Abbild` ELSE `Verlauf` ) }: { is_spec-tabname }'| )
      ( |define view entity { is_spec-view_history }| )
      ( `  with parameters` )
      ( `    p_from : ztdp_batchno,` )
      ( `    p_to   : ztdp_batchno` )
      ( |  as select from { lv_his } as his| )
      ( `{` )
      ( `  key his.tdp_batch,` )
      ( `  key his.tdp_seq,` ) ) ##NO_TEXT.
    APPEND LINES OF lines_for( it_names = lt_keys iv_template = `      his.&1` iv_last = `,` ) TO et_lines.
    APPEND LINES OF VALUE string_table(
      ( `      his.tdp_recordmode,` )
      ( |      his.tdp_changed_at{ COND string( WHEN lt_fields IS NOT INITIAL THEN `,` ) }| ) ) TO et_lines.
    APPEND LINES OF lt_fields TO et_lines.
    APPEND LINES OF VALUE string_table(
      ( `}` )
      ( `where` )
      ( `      his.tdp_batch >  $parameters.p_from` )
      ( `  and his.tdp_batch <= $parameters.p_to` ) ) TO et_lines ##NO_TEXT.
  ENDMETHOD.


  METHOD build_reset.
    " DELETE statt TRUNCATE: Die Anweisung bleibt in der Transaktion des Aufrufers
    rt_lines = VALUE #(
      ( `    -- Initialisierung: alles verwerfen, was vor der Aktivierung erfasst wurde` )
      ( |    DELETE FROM { to_lower( CONV string( is_spec-log_table ) ) };| )
      ( `    ev_deleted = ::ROWCOUNT;` )
      ( |    DELETE FROM { to_lower( CONV string( is_spec-dpt_table ) ) };| )
      ( `    ev_deleted = :ev_deleted + ::ROWCOUNT;` ) ) ##NO_TEXT.
    IF has_history( is_spec ) = abap_true.
      APPEND LINES OF VALUE string_table(
        ( |    DELETE FROM { to_lower( CONV string( is_spec-his_table ) ) };| )
        ( `    ev_deleted = :ev_deleted + ::ROWCOUNT;` ) ) TO rt_lines ##NO_TEXT.
    ENDIF.
  ENDMETHOD.


  METHOD build_counters.
    " Nur Anzahlen, Batch-Nummern und Zeitpunkte; keine Schlüssel oder Feldwerte
    rt_lines = VALUE #(
      ( `    SELECT COUNT(*), MIN( tdp_changed_at )` )
      ( `      INTO ev_log_rows, ev_log_oldest_at` )
      ( |      FROM { to_lower( CONV string( is_spec-log_table ) ) };| )
      ( `` )
      ( `    SELECT COUNT(*),` )
      ( `           COALESCE( SUM( CASE tdp_deleted WHEN 'X' THEN 1 ELSE 0 END ), 0 ),` )
      ( `           COALESCE( MAX( tdp_batch ), 0 )` )
      ( `      INTO ev_dpt_rows, ev_dpt_deleted, ev_dpt_max_batch` )
      ( |      FROM { to_lower( CONV string( is_spec-dpt_table ) ) };| )
      ( `` ) ) ##NO_TEXT.

    IF has_history( is_spec ) = abap_true.
      APPEND LINES OF VALUE string_table(
        ( `    SELECT COUNT(*), COALESCE( MIN( tdp_batch ), 0 ), COALESCE( MAX( tdp_batch ), 0 )` )
        ( `      INTO ev_his_rows, ev_his_min_batch, ev_his_max_batch` )
        ( |      FROM { to_lower( CONV string( is_spec-his_table ) ) };| ) ) TO rt_lines ##NO_TEXT.
    ELSE.
      APPEND LINES OF VALUE string_table(
        ( `    ev_his_rows = 0;` )
        ( `    ev_his_min_batch = 0;` )
        ( `    ev_his_max_batch = 0;` ) ) TO rt_lines.
    ENDIF.
  ENDMETHOD.

  METHOD access_condition.
    " Der Name geht als Literal in den Quelltext der Zugriffskontrolle ein
    check_name( iv_tabname ).
    rv_condition = |( ) = aspect pfcg_auth( ZTDP_DLT, ZTDP_TABLE = '{ iv_tabname }', ACTVT = '03' )| ##NO_TEXT.
  ENDMETHOD.
ENDCLASS.

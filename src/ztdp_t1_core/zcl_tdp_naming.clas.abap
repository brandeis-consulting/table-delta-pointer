"! Leitet die Namen der generierten Objekte aus dem Namensstamm ab
"! und schlägt den Namensstamm zu einer Quelltabelle vor.
CLASS zcl_tdp_naming DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES:
      "! Präfixe der drei generierten Tabellen; Präfix und Namensstamm ergeben den Tabellennamen
      BEGIN OF ty_prefixes,
        "! Präfix der Logtabelle
        log TYPE ztdp_prefix,
        "! Präfix der Delta-Pointer-Tabelle
        dpt TYPE ztdp_prefix,
        "! Präfix der Historie
        his TYPE ztdp_prefix,
      END OF ty_prefixes,
      "! Präfixe von Quelltabellen, die beim Vorschlag des Namensstamms wegfallen
      ty_strip_prefixes TYPE STANDARD TABLE OF ztdp_prefix WITH EMPTY KEY,
      "! Namen aller Objekte, die zu einer Quelltabelle generiert werden
      BEGIN OF ty_names,
        "! Logtabelle, in die die Trigger schreiben
        log_table      TYPE ztdp_tabname,
        "! Delta-Pointer-Tabelle
        dpt_table      TYPE ztdp_tabname,
        "! Historie
        his_table      TYPE ztdp_tabname,
        "! Delta-View Stand (Stufe 1)
        view_state     TYPE ztdp_object_name,
        "! Delta-View Verlauf (Stufe 2)
        view_history   TYPE ztdp_object_name,
        "! Generierte AMDP-Klasse der Quelltabelle
        amdp_class     TYPE ztdp_object_name,
        "! Datenbanktrigger für das Einfügen
        trigger_insert TYPE ztdp_object_name,
        "! Datenbanktrigger für das Ändern
        trigger_update TYPE ztdp_object_name,
        "! Datenbanktrigger für das Löschen
        trigger_delete TYPE ztdp_object_name,
      END OF ty_names.

    CONSTANTS:
      "! Das Dictionary erlaubt in Tabellennamen keinen Unterstrich an 2. oder 3. Stelle.
      "! Die Vorschlagswerte haben ihn deshalb an 4. Stelle.
      BEGIN OF c_default_prefixes,
        "! Präfix der Logtabelle
        log TYPE ztdp_prefix VALUE 'ZDL_',
        "! Präfix der Delta-Pointer-Tabelle
        dpt TYPE ztdp_prefix VALUE 'ZDP_',
        "! Präfix der Historie
        his TYPE ztdp_prefix VALUE 'ZDH_',
      END OF c_default_prefixes.
    "! Name der Datenbanksequenz für die Logtabellen
    CONSTANTS c_sequence TYPE ztdp_object_name VALUE 'ZTDP_SEQ'.
    "! Größte Länge eines Tabellennamens im Dictionary
    CONSTANTS c_max_table_name TYPE i VALUE 16.
    "! Länge des Datenelements ZTDP_NAMESTEM
    CONSTANTS c_max_stem TYPE i VALUE 14.

    "! Übernimmt die Präfixe und sortiert die zu entfernenden Präfixe, das längste zuerst
    "! @parameter is_prefixes       | Präfixe der drei Tabellen; leer bedeutet ZDL_, ZDP_, ZDH_
    "! @parameter it_strip_prefixes | Präfixe, die beim Vorschlag des Namensstamms entfernt werden
    METHODS constructor
      IMPORTING
        is_prefixes       TYPE ty_prefixes OPTIONAL
        it_strip_prefixes TYPE ty_strip_prefixes OPTIONAL.

    "! Größte Länge des Namensstamms bei den eingestellten Präfixen
    "! @parameter rv_length | 16 Zeichen abzüglich des längsten Präfixes, höchstens 14
    METHODS max_stem_length
      RETURNING
        VALUE(rv_length) TYPE i.

    "! Schlägt den Namensstamm vor: erst der Tabellenname, dann der Name
    "! ohne ein zu ersetzendes Präfix (längstes zuerst).
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter rv_stem | Leer, wenn kein Vorschlag passt; dann gibt der Benutzer den Stamm ein
    METHODS propose_stem
      IMPORTING
        iv_tabname     TYPE clike
      RETURNING
        VALUE(rv_stem) TYPE ztdp_namestem.

    "! Prüft, ob sich aus dem Namensstamm zulässige Tabellennamen bilden lassen
    "! @parameter iv_stem | Namensstamm
    "! @raising zcx_tdp | Stamm leer, mit unzulässigen Zeichen, zu lang oder mit Unterstrich an 2. oder
    "!                    3. Stelle eines Tabellennamens
    METHODS check_stem
      IMPORTING
        iv_stem TYPE ztdp_namestem
      RAISING
        zcx_tdp.

    "! Bildet die Namen der generierten Objekte aus dem Namensstamm
    "! @parameter iv_stem  | Namensstamm
    "! @parameter rs_names | Namen der Tabellen, Delta-Views, AMDP-Klasse und Trigger
    "! @raising zcx_tdp | Der Namensstamm ist nicht zulässig, siehe check_stem
    METHODS get_names
      IMPORTING
        iv_stem         TYPE ztdp_namestem
      RETURNING
        VALUE(rs_names) TYPE ty_names
      RAISING
        zcx_tdp.

  PRIVATE SECTION.
    TYPES:
      "! Zu entfernendes Präfix mit seiner Länge, nach der sortiert wird
      BEGIN OF ty_strip,
        "! Länge des Präfixes in Zeichen
        length TYPE i,
        "! Präfix in Großbuchstaben
        prefix TYPE string,
      END OF ty_strip.

    "! Zeichen, aus denen ein Namensstamm bestehen darf
    CONSTANTS c_allowed_chars TYPE string VALUE `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_`.

    "! Präfixe der drei Tabellen; leere Angaben sind durch die Vorschlagswerte ersetzt
    DATA ms_prefixes TYPE ty_prefixes.
    "! Zu entfernende Präfixe, das längste zuerst
    DATA mt_strip TYPE STANDARD TABLE OF ty_strip WITH EMPTY KEY.

    "! Prüft einen Kandidaten für den Vorschlag wie check_stem, aber ohne Ausnahme
    "! @parameter iv_stem  | Kandidat für den Namensstamm
    "! @parameter rv_valid | Der Kandidat ergibt zulässige Tabellennamen
    METHODS is_valid_stem
      IMPORTING
        iv_stem         TYPE string
      RETURNING
        VALUE(rv_valid) TYPE abap_bool.

    "! Liefert den ersten der drei Tabellennamen, den das Dictionary ablehnen würde
    "! @parameter iv_stem | Namensstamm
    "! @parameter rv_name | Abgelehnter Tabellenname; leer, wenn alle drei zulässig sind
    METHODS invalid_table_name
      IMPORTING
        iv_stem        TYPE string
      RETURNING
        VALUE(rv_name) TYPE string.

    "! Prüft die Regel des Dictionarys: kein Unterstrich an 2. oder 3. Stelle des Tabellennamens
    "! @parameter iv_name   | Tabellenname
    "! @parameter rv_result | Der Name verletzt die Regel
    METHODS has_underscore_at_2_or_3
      IMPORTING
        iv_name          TYPE string
      RETURNING
        VALUE(rv_result) TYPE abap_bool.

ENDCLASS.


CLASS zcl_tdp_naming IMPLEMENTATION.

  METHOD constructor.
    ms_prefixes = is_prefixes.
    IF ms_prefixes-log IS INITIAL.
      ms_prefixes-log = c_default_prefixes-log.
    ENDIF.
    IF ms_prefixes-dpt IS INITIAL.
      ms_prefixes-dpt = c_default_prefixes-dpt.
    ENDIF.
    IF ms_prefixes-his IS INITIAL.
      ms_prefixes-his = c_default_prefixes-his.
    ENDIF.

    LOOP AT it_strip_prefixes INTO DATA(lv_prefix) WHERE table_line IS NOT INITIAL.
      DATA(lv_upper) = to_upper( CONV string( lv_prefix ) ).
      APPEND VALUE #( length = strlen( lv_upper ) prefix = lv_upper ) TO mt_strip.
    ENDLOOP.
    SORT mt_strip BY length DESCENDING prefix ASCENDING.
  ENDMETHOD.


  METHOD max_stem_length.
    rv_length = c_max_table_name - nmax( val1 = strlen( ms_prefixes-log )
                                         val2 = strlen( ms_prefixes-dpt )
                                         val3 = strlen( ms_prefixes-his ) ).
    rv_length = nmin( val1 = rv_length
                      val2 = c_max_stem ).
  ENDMETHOD.


  METHOD propose_stem.
    DATA lt_candidates TYPE string_table.

    DATA(lv_tabname) = to_upper( condense( CONV string( iv_tabname ) ) ).
    APPEND lv_tabname TO lt_candidates.

    LOOP AT mt_strip INTO DATA(ls_strip).
      IF strlen( lv_tabname ) > ls_strip-length
         AND substring( val = lv_tabname len = ls_strip-length ) = ls_strip-prefix.
        APPEND substring( val = lv_tabname off = ls_strip-length ) TO lt_candidates.
      ENDIF.
    ENDLOOP.

    LOOP AT lt_candidates INTO DATA(lv_candidate).
      IF is_valid_stem( lv_candidate ) = abap_true.
        rv_stem = lv_candidate.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD check_stem.
    DATA(lv_stem) = CONV string( iv_stem ).
    DATA(lv_max) = max_stem_length( ).

    IF lv_stem IS INITIAL.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e004(ztdp).
    ENDIF.
    IF NOT lv_stem CO c_allowed_chars.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e005(ztdp) WITH lv_stem.
    ENDIF.
    IF strlen( lv_stem ) > lv_max.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e006(ztdp) WITH lv_stem |{ lv_max }|.
    ENDIF.
    DATA(lv_invalid_name) = invalid_table_name( lv_stem ).
    IF lv_invalid_name IS NOT INITIAL.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e016(ztdp) WITH lv_invalid_name.
    ENDIF.
  ENDMETHOD.


  METHOD get_names.
    check_stem( iv_stem ).

    DATA(lv_stem) = CONV string( iv_stem ).
    rs_names = VALUE #( log_table      = ms_prefixes-log && lv_stem
                        dpt_table      = ms_prefixes-dpt && lv_stem
                        his_table      = ms_prefixes-his && lv_stem
                        view_state     = |ZTDP_D1_{ lv_stem }|
                        view_history   = |ZTDP_D2_{ lv_stem }|
                        amdp_class     = |ZCL_TDP_A_{ lv_stem }|
                        trigger_insert = |ZTDP_T_{ lv_stem }_I|
                        trigger_update = |ZTDP_T_{ lv_stem }_U|
                        trigger_delete = |ZTDP_T_{ lv_stem }_D| ).
  ENDMETHOD.


  METHOD is_valid_stem.
    rv_valid = xsdbool( iv_stem IS NOT INITIAL
                        AND iv_stem CO c_allowed_chars
                        AND strlen( iv_stem ) <= max_stem_length( )
                        AND invalid_table_name( iv_stem ) IS INITIAL ).
  ENDMETHOD.


  METHOD invalid_table_name.
    DATA(lt_names) = VALUE string_table( ( ms_prefixes-log && iv_stem )
                                         ( ms_prefixes-dpt && iv_stem )
                                         ( ms_prefixes-his && iv_stem ) ).
    LOOP AT lt_names INTO DATA(lv_name).
      IF has_underscore_at_2_or_3( lv_name ) = abap_true.
        rv_name = lv_name.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD has_underscore_at_2_or_3.
    rv_result = xsdbool( ( strlen( iv_name ) >= 2 AND substring( val = iv_name off = 1 len = 1 ) = `_` )
                         OR ( strlen( iv_name ) >= 3 AND substring( val = iv_name off = 2 len = 1 ) = `_` ) ).
  ENDMETHOD.

ENDCLASS.

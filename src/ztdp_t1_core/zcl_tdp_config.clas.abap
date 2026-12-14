"! Lesender Zugriff auf die Einstellungen des Table Delta Pointer
CLASS zcl_tdp_config DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Einstellungen einer Gruppe
    "! @parameter iv_group_id | Gruppe
    "! @parameter rs_group    | Satz aus ZTDP_GRP
    "! @raising zcx_tdp | Die Gruppe ist nicht eingestellt
    METHODS get_group
      IMPORTING
        iv_group_id     TYPE ztdp_group
      RETURNING
        VALUE(rs_group) TYPE ztdp_grp
      RAISING
        zcx_tdp.

    "! Einstellungen einer überwachten Tabelle
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter rs_table   | Satz aus ZTDP_TAB
    "! @raising zcx_tdp | Die Tabelle ist nicht eingestellt
    METHODS get_table
      IMPORTING
        iv_tabname      TYPE ztdp_tabname
      RETURNING
        VALUE(rs_table) TYPE ztdp_tab
      RAISING
        zcx_tdp.

    "! Schlüsselfelder in der Reihenfolge der Quelltabelle
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter rt_fields  | Feldnamen laut Feldeinstellungen; leer, wenn keine gepflegt sind
    METHODS get_key_fields
      IMPORTING
        iv_tabname       TYPE ztdp_tabname
      RETURNING
        VALUE(rt_fields) TYPE zif_tdp_db=>ty_fieldnames.

    "! Änderungsrelevante Nichtschlüsselfelder.
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter rt_fields | Leer, wenn alle Nichtschlüsselfelder änderungsrelevant sind
    METHODS get_relevant_fields
      IMPORTING
        iv_tabname       TYPE ztdp_tabname
      RETURNING
        VALUE(rt_fields) TYPE zif_tdp_db=>ty_fieldnames.

    "! Namensgebung mit den Präfixen aus den globalen Einstellungen
    "! @parameter ro_naming | Namensgebung, die auch die zu entfernenden Präfixe aus ZTDP_PFX kennt
    METHODS get_naming
      RETURNING
        VALUE(ro_naming) TYPE REF TO zcl_tdp_naming.

    "! Globale Einstellungen; leer, wenn noch keine gepflegt sind
    "! @parameter rs_global | Der einzige Satz aus ZTDP_GLOBAL
    METHODS get_global
      RETURNING
        VALUE(rs_global) TYPE ztdp_global.

    "! Feldeinstellungen der Tabelle in der Reihenfolge der Quelltabelle
    "! @parameter iv_tabname  | Quelltabelle
    "! @parameter rt_settings | Je Feld: Schlüsselfeld, Übertragen, Änderungsrelevant
    METHODS get_field_settings
      IMPORTING
        iv_tabname         TYPE ztdp_tabname
      RETURNING
        VALUE(rt_settings) TYPE zif_tdp_dictionary=>ty_field_settings.

  PRIVATE SECTION.

ENDCLASS.


CLASS zcl_tdp_config IMPLEMENTATION.

  METHOD get_group.
    SELECT SINGLE * FROM ztdp_grp WHERE group_id = @iv_group_id INTO @rs_group.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e002(ztdp) WITH iv_group_id.
    ENDIF.
  ENDMETHOD.


  METHOD get_table.
    SELECT SINGLE * FROM ztdp_tab WHERE tabname = @iv_tabname INTO @rs_table.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e001(ztdp) WITH iv_tabname.
    ENDIF.
  ENDMETHOD.


  METHOD get_key_fields.
    SELECT fieldname FROM ztdp_fld
      WHERE tabname = @iv_tabname
        AND is_key  = @abap_true
      ORDER BY field_pos
      INTO TABLE @rt_fields.
  ENDMETHOD.


  METHOD get_relevant_fields.
    SELECT COUNT(*) FROM ztdp_fld
      WHERE tabname  = @iv_tabname
        AND is_key   = @abap_false
        AND relevant = @abap_false
      INTO @DATA(lv_not_relevant).
    IF lv_not_relevant = 0.
      RETURN.
    ENDIF.

    SELECT fieldname FROM ztdp_fld
      WHERE tabname  = @iv_tabname
        AND is_key   = @abap_false
        AND relevant = @abap_true
      ORDER BY field_pos
      INTO TABLE @rt_fields.
  ENDMETHOD.


  METHOD get_naming.
    DATA lt_strip_prefixes TYPE zcl_tdp_naming=>ty_strip_prefixes.

    SELECT SINGLE prefix_log, prefix_dpt, prefix_his FROM ztdp_global
      WHERE settings_id = @zif_tdp_constants=>settings_id
      INTO @DATA(ls_global).
    " Kleine Customizing-Tabelle, es werden bewusst alle Einträge gelesen
    SELECT prefix FROM ztdp_pfx ORDER BY prefix INTO TABLE @lt_strip_prefixes. "#EC CI_NOWHERE

    ro_naming = NEW #( is_prefixes       = VALUE #( log = ls_global-prefix_log
                                                    dpt = ls_global-prefix_dpt
                                                    his = ls_global-prefix_his )
                       it_strip_prefixes = lt_strip_prefixes ).
  ENDMETHOD.


  METHOD get_global.
    SELECT SINGLE * FROM ztdp_global
      WHERE settings_id = @zif_tdp_constants=>settings_id
      INTO @rs_global.
  ENDMETHOD.


  METHOD get_field_settings.
    SELECT tabname, fieldname, field_pos, is_key, transfer, relevant
      FROM ztdp_fld
      WHERE tabname = @iv_tabname
      ORDER BY field_pos
      INTO CORRESPONDING FIELDS OF TABLE @rt_settings.
  ENDMETHOD.
ENDCLASS.

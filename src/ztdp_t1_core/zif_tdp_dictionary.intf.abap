"! Liest die Feldliste einer Quelltabelle aus dem ABAP Dictionary.
"! Der Vertrag liegt in Tier 1. Die Implementierung liegt in Tier 2, weil die für ABAP Cloud
"! freigegebene Dictionary-API Tabellen von SAP nicht sieht, die selbst nicht freigegeben sind.
"! Bezug über ZCL_TDP_DB_FACTORY.
INTERFACE zif_tdp_dictionary PUBLIC.

  TYPES:
    "! Feld einer Quelltabelle mit den Eigenschaften aus dem Dictionary
    BEGIN OF ty_field,
      fieldname   TYPE ztdp_fieldname,
      "! Position in der Tabelle, beginnend mit 1
      field_pos   TYPE i,
      is_key      TYPE abap_boolean,
      "! Mandantenfeld im Schlüssel
      is_client   TYPE abap_boolean,
      "! Feld mit großem Inhalt (String, Rawstring und ähnliche); wird nicht übertragen
      is_lob      TYPE abap_boolean,
      "! Betragsfeld (Dictionary-Typ CURR)
      is_amount   TYPE abap_boolean,
      "! Mengenfeld (Dictionary-Typ QUAN)
      is_quantity TYPE abap_boolean,
      "! Währungs- oder Einheitenfeld, nur wenn es in derselben Tabelle liegt
      ref_field   TYPE ztdp_fieldname,
      "! Eingebauter Dictionary-Typ, zum Beispiel CHAR oder CURR
      datatype    TYPE c LENGTH 4,
    END OF ty_field,
    "! Felder in der Reihenfolge der Tabelle
    ty_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY.

  TYPES:
    "! Einstellung eines Felds. Die Komponenten heißen wie die Felder der Tabelle ZTDP_FLD;
    "! ein eigener Typ, weil eine freigegebene Schnittstelle keine Tabelle als Typ nennen darf.
    BEGIN OF ty_field_setting,
      "! Quelltabelle
      tabname   TYPE ztdp_tabname,
      fieldname TYPE ztdp_fieldname,
      "! Position in der Quelltabelle
      field_pos TYPE i,
      is_key    TYPE abap_boolean,
      "! Feld wird übertragen: Delta-View, in Stufe 3 auch Abbild
      transfer  TYPE abap_boolean,
      "! Eine Änderung nur dieses Felds löst eine Erfassung aus
      relevant  TYPE abap_boolean,
    END OF ty_field_setting,
    "! Einstellungen der Felder einer Tabelle in der Reihenfolge der Tabelle
    ty_field_settings TYPE STANDARD TABLE OF ty_field_setting WITH EMPTY KEY.

  "! Liest die Felder einer Datenbanktabelle mit Schlüssel, Mandant, Typ und Referenzfeld
  "! @parameter iv_tabname | Quelltabelle
  "! @parameter rt_fields  | Felder in der Reihenfolge der Tabelle
  "! @raising zcx_tdp | Die Tabelle ist im Dictionary nicht als Datenbanktabelle vorhanden
  METHODS get_fields
    IMPORTING
      iv_tabname       TYPE ztdp_tabname
    RETURNING
      VALUE(rt_fields) TYPE ty_fields
    RAISING
      zcx_tdp.

  "! Vorschlag für die Feldeinstellungen: alle Felder änderungsrelevant,
  "! alle außer denen mit großem Inhalt werden übertragen
  "! @parameter iv_tabname  | Quelltabelle
  "! @parameter rt_settings | Ein Vorschlag je Feld der Tabelle
  "! @raising zcx_tdp | Die Tabelle ist im Dictionary nicht als Datenbanktabelle vorhanden
  METHODS propose_field_settings
    IMPORTING
      iv_tabname         TYPE ztdp_tabname
    RETURNING
      VALUE(rt_settings) TYPE ty_field_settings
    RAISING
      zcx_tdp.

ENDINTERFACE.

"! Zugriff auf Datenbankobjekte außerhalb des Dictionary: Sequenz und Trigger.
"! Der Vertrag liegt in Tier 1. Die Implementierung braucht natives SQL (ADBC) und
"! liegt deshalb in Tier 2 (klassisches ABAP); sie wird über ZCL_TDP_DB_FACTORY bezogen.
"! Die Schnittstelle nimmt bewusst kein SQL entgegen, sondern nur beschreibende Angaben.
INTERFACE zif_tdp_db PUBLIC.

  "! Liste von Feldnamen einer Tabelle
  TYPES ty_fieldnames TYPE STANDARD TABLE OF ztdp_fieldname WITH EMPTY KEY.

  TYPES:
    "! Beschreibung der Trigger einer überwachten Tabelle
    BEGIN OF ty_trigger_spec,
      "! Quelltabelle
      tabname         TYPE ztdp_tabname,
      "! Logtabelle, in die die Trigger schreiben
      log_table       TYPE ztdp_tabname,
      "! Name des Triggers für INSERT
      trigger_insert  TYPE ztdp_object_name,
      "! Name des Triggers für UPDATE
      trigger_update  TYPE ztdp_object_name,
      "! Name des Triggers für DELETE
      trigger_delete  TYPE ztdp_object_name,
      "! Schlüsselfelder der Quelltabelle in Schlüsselreihenfolge
      key_fields      TYPE ty_fieldnames,
      "! Felder, deren Änderung erfasst wird; leer bedeutet alle Felder
      relevant_fields TYPE ty_fieldnames,
      "! Nichtschlüsselfelder des Abbilds; nur in Stufe 3 ausgewertet.
      "! Sie müssen als Spalten der Logtabelle vorhanden sein.
      image_fields    TYPE ty_fieldnames,
      "! Stufe der Tabelle; in Stufe 3 schreiben die Trigger die Felder des Abbilds mit
      tdp_level       TYPE ztdp_level,
      "! Triggerart; unterstützt ist bisher nur der Zeilentrigger
      trigger_type    TYPE ztdp_trigger_type,
      "! Fehlerverhalten des Triggers; unterstützt ist bisher nur Abbrechen
      error_mode      TYPE ztdp_error_mode,
    END OF ty_trigger_spec.

  TYPES:
    "! Trigger, wie ihn der Datenbankkatalog kennt
    BEGIN OF ty_trigger_info,
      "! Name des Triggers
      name       TYPE ztdp_object_name,
      "! Auslösendes Ereignis laut Katalog, etwa INSERT, UPDATE oder DELETE
      event      TYPE c LENGTH 10,
      "! Der Katalog führt den Trigger als gültig
      is_valid   TYPE abap_boolean,
      "! Anweisung, mit der der Trigger angelegt wurde, wie der Katalog sie führt
      definition TYPE string,
    END OF ty_trigger_info,
    "! Trigger einer Tabelle, nach Namen sortiert
    ty_trigger_infos TYPE STANDARD TABLE OF ty_trigger_info WITH EMPTY KEY.

  "! Legt die Sequenz für die Logtabellen an, falls sie fehlt
  "! @raising zcx_tdp | SQL-Fehler beim Lesen des Katalogs oder beim Anlegen
  METHODS ensure_sequence
    RAISING
      zcx_tdp.

  "! Prüft im Datenbankkatalog, ob es die Sequenz für die Logtabellen gibt
  "! @parameter rv_exists | Die Sequenz ist im Schema des Systems vorhanden
  "! @raising zcx_tdp | SQL-Fehler beim Lesen des Katalogs
  METHODS sequence_exists
    RETURNING
      VALUE(rv_exists) TYPE abap_boolean
    RAISING
      zcx_tdp.

  "! Liefert die CREATE-TRIGGER-Anweisungen, ohne sie auszuführen
  "! @parameter is_spec       | Beschreibung der Trigger
  "! @parameter rt_statements | Drei Anweisungen in der Reihenfolge INSERT, UPDATE, DELETE
  "! @raising zcx_tdp | Unzulässiger Name, keine Schlüsselfelder oder nicht unterstützte Einstellung
  METHODS build_trigger_statements
    IMPORTING
      is_spec              TYPE ty_trigger_spec
    RETURNING
      VALUE(rt_statements) TYPE string_table
    RAISING
      zcx_tdp.

  "! Legt die Trigger der Tabelle neu an; vorhandene Trigger gleichen Namens werden ersetzt
  "! @parameter is_spec | Beschreibung der Trigger
  "! @raising zcx_tdp | Angaben unzulässig wie bei BUILD_TRIGGER_STATEMENTS oder SQL-Fehler
  METHODS create_triggers
    IMPORTING
      is_spec TYPE ty_trigger_spec
    RAISING
      zcx_tdp.

  "! Entfernt die drei Trigger der Tabelle, soweit vorhanden; gebraucht werden nur ihre Namen
  "! @parameter is_spec | Beschreibung der Trigger; ausgewertet werden nur die drei Triggernamen
  "! @raising zcx_tdp | Unzulässiger Triggername oder SQL-Fehler
  METHODS drop_triggers
    IMPORTING
      is_spec TYPE ty_trigger_spec
    RAISING
      zcx_tdp.

  "! Liest die Trigger einer Tabelle aus dem Datenbankkatalog
  "! @parameter iv_tabname  | Quelltabelle
  "! @parameter rt_triggers | Alle Trigger auf der Tabelle, auch fremde; nach Namen sortiert
  "! @raising zcx_tdp | Unzulässiger Tabellenname oder SQL-Fehler
  METHODS get_triggers
    IMPORTING
      iv_tabname         TYPE ztdp_tabname
    RETURNING
      VALUE(rt_triggers) TYPE ty_trigger_infos
    RAISING
      zcx_tdp.

ENDINTERFACE.

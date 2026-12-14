"! Erzeugt die Entwicklungsobjekte einer überwachten Tabelle: Logtabelle, Delta-Pointer-Tabelle,
"! Übertragungsklasse und Delta-View, ab Stufe 2 auch Historie und Verlaufs-View.
"! Der Vertrag liegt in Tier 1. Die generierten Objekte sind klassisches ABAP (Tier 2), deshalb
"! liegt auch die Implementierung in Tier 2; sie wird über ZCL_TDP_DB_FACTORY bezogen.
"! Die Schnittstelle nimmt keinen Quelltext entgegen, sondern nur beschreibende Angaben.
INTERFACE zif_tdp_generator PUBLIC.

  TYPES:
    "! Feld der Quelltabelle, soweit der Generator es kennen muss
    BEGIN OF ty_field,
      fieldname   TYPE ztdp_fieldname,
      "! Schlüsselfeld der Quelltabelle; es kommt in alle generierten Tabellen
      is_key      TYPE abap_boolean,
      "! Mandantenfeld; es erscheint nicht in den Views
      is_client   TYPE abap_boolean,
      "! Nichtschlüsselfeld erscheint in der Delta-View
      in_view     TYPE abap_boolean,
      "! Betragsfeld; REF_FIELD nennt den Währungsschlüssel
      is_amount   TYPE abap_boolean,
      "! Mengenfeld; REF_FIELD nennt die Mengeneinheit
      is_quantity TYPE abap_boolean,
      "! Referenzfeld in derselben Tabelle; leer, wenn es in einer anderen Tabelle liegt
      ref_field   TYPE ztdp_fieldname,
    END OF ty_field,
    "! Felder in der Reihenfolge der Quelltabelle
    ty_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY.

  TYPES:
    "! Beschreibung einer überwachten Tabelle: Stufe, Namen der Objekte, Felder und Ablageort
    BEGIN OF ty_spec,
      "! Quelltabelle
      tabname      TYPE ztdp_tabname,
      "! Stufe; ab Stufe 2 entstehen Historie und Verlaufs-View, in Stufe 3 mit Feldwerten
      tdp_level    TYPE ztdp_level,
      "! Delta-Pointer-Tabelle führen; ohne sie ist bisher keine Stufe unterstützt
      keep_dpt     TYPE abap_boolean,
      "! Name der Logtabelle
      log_table    TYPE ztdp_tabname,
      "! Name der Delta-Pointer-Tabelle
      dpt_table    TYPE ztdp_tabname,
      "! Historie, ab Stufe 2
      his_table    TYPE ztdp_tabname,
      "! Name der Delta-View Stand
      view_state   TYPE ztdp_object_name,
      "! Verlaufs-View, ab Stufe 2
      view_history TYPE ztdp_object_name,
      "! Name der generierten Klasse für Übertragung, Cleanup und Zähler
      amdp_class   TYPE ztdp_object_name,
      "! Felder der Quelltabelle mit den Angaben, die der Generator braucht
      fields       TYPE ty_fields,
      "! Paket für neu angelegte Objekte
      package      TYPE sxco_package,
      "! Transportauftrag; leer bedeutet der Auftrag, in dem das Paket gesperrt ist
      transport    TYPE sxco_transport,
    END OF ty_spec.

  TYPES:
    "! Quelltexte, die der Generator für eine Tabelle erzeugt
    BEGIN OF ty_sources,
      "! SQLScript der AMDP-Methode für die Übertragung
      transfer     TYPE string_table,
      "! SQLScript der AMDP-Methode für den Cleanup
      cleanup      TYPE string_table,
      "! SQLScript der AMDP-Methode, die Log, DPT und Historie bei der Initialisierung leert
      reset        TYPE string_table,
      "! SQLScript der AMDP-Methode, die die Zähler für den Monitor liefert
      counters     TYPE string_table,
      "! Quelltext der Delta-View (Stand)
      view         TYPE string_table,
      "! Quelltext der Verlaufs-View; leer in Stufe 1
      view_history TYPE string_table,
      "! Hinweise, zum Beispiel ausgelassene Felder
      messages     TYPE string_table,
    END OF ty_sources.

  TYPES:
    "! Ergebnis einer Generierung
    BEGIN OF ty_result,
      "! Transportauftrag, in dem die Objekte angelegt wurden
      transport TYPE sxco_transport,
      "! Hinweise und Warnungen der Generierung
      messages  TYPE string_table,
    END OF ty_result.

  "! Liefert die Quelltexte, ohne etwas anzulegen
  "! @parameter is_spec    | Beschreibung der Tabelle
  "! @parameter rs_sources | Quelltexte der AMDP-Methoden und Views sowie Hinweise
  "! @raising zcx_tdp | Unzulässiger Name, fehlender Schlüssel oder nicht unterstützte Einstellung
  METHODS build_sources
    IMPORTING
      is_spec           TYPE ty_spec
    RETURNING
      VALUE(rs_sources) TYPE ty_sources
    RAISING
      zcx_tdp.

  "! Legt die Objekte an oder ersetzt sie und aktiviert sie gemeinsam.
  "! Schließt die laufende Transaktion ab.
  "! @parameter is_spec   | Beschreibung der Tabelle
  "! @parameter rs_result | Verwendeter Transportauftrag und Hinweise
  "! @raising zcx_tdp | Angaben unzulässig, Paket oder Transportauftrag fehlt, Quelltabelle nicht
  "!                    im Dictionary oder Anlegen oder Aktivieren fehlgeschlagen
  METHODS generate
    IMPORTING
      is_spec          TYPE ty_spec
    RETURNING
      VALUE(rs_result) TYPE ty_result
    RAISING
      zcx_tdp.

ENDINTERFACE.

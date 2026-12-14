"! Tier 2: einziger freigegebener Zugang (C1) von Tier 1 zur klassischen Datenbankschicht
"! des Table Delta Pointer. Liefert nur Schnittstellen, die in Tier 1 definiert sind.
CLASS zcl_tdp_db_factory DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE.

  PUBLIC SECTION.
    "! Sequenz und Trigger
    "! @parameter ro_db | Neue Instanz für den Zugriff auf Sequenz und Trigger
    CLASS-METHODS get_db
      RETURNING
        VALUE(ro_db) TYPE REF TO zif_tdp_db.

    "! Übertragung einer Tabelle
    "! @parameter iv_class_name | Name der generierten Klasse, beginnt mit ZCL_TDP_A_
    "! @parameter ro_transfer   | Neue Instanz der generierten Klasse
    "! @raising zcx_tdp | Der Name passt nicht zum Muster, die Klasse fehlt, ist nicht aktiv
    "!                    oder implementiert die Schnittstelle nicht
    CLASS-METHODS get_transfer
      IMPORTING
        iv_class_name      TYPE ztdp_object_name
      RETURNING
        VALUE(ro_transfer) TYPE REF TO zif_tdp_transfer
      RAISING
        zcx_tdp.

    "! Cleanup einer Tabelle
    "! @parameter iv_class_name | Name der generierten Klasse, beginnt mit ZCL_TDP_A_
    "! @parameter ro_cleanup    | Neue Instanz der generierten Klasse
    "! @raising zcx_tdp | Der Name passt nicht zum Muster, die Klasse fehlt, ist nicht aktiv
    "!                    oder implementiert die Schnittstelle nicht
    CLASS-METHODS get_cleanup
      IMPORTING
        iv_class_name     TYPE ztdp_object_name
      RETURNING
        VALUE(ro_cleanup) TYPE REF TO zif_tdp_cleanup
      RAISING
        zcx_tdp.
    "! Generator für die Entwicklungsobjekte einer Tabelle
    "! @parameter ro_generator | Neue Instanz des Generators
    CLASS-METHODS get_generator
      RETURNING
        VALUE(ro_generator) TYPE REF TO zif_tdp_generator.
    "! Feldlisten aus dem ABAP Dictionary
    "! @parameter ro_dictionary | Neue Instanz für das Lesen von Feldlisten
    CLASS-METHODS get_dictionary
      RETURNING
        VALUE(ro_dictionary) TYPE REF TO zif_tdp_dictionary.
    "! Zähler einer Tabelle
    "! @parameter iv_class_name | Name der generierten Klasse, beginnt mit ZCL_TDP_A_
    "! @parameter ro_statistics | Neue Instanz der generierten Klasse
    "! @raising zcx_tdp | Der Name passt nicht zum Muster, die Klasse fehlt, ist nicht aktiv
    "!                    oder implementiert die Schnittstelle nicht
    CLASS-METHODS get_statistics
      IMPORTING
        iv_class_name        TYPE ztdp_object_name
      RETURNING
        VALUE(ro_statistics) TYPE REF TO zif_tdp_statistics
      RAISING
        zcx_tdp.
    "! Kennung des Systems (SID), etwa für Links in die ABAP Development Tools.
    "! In ABAP Cloud gibt es dafür keinen freigegebenen Zugriff.
    "! @parameter rv_system_id | Kennung des Systems, in dem das Programm läuft
    CLASS-METHODS get_system_id
      RETURNING
        VALUE(rv_system_id) TYPE string.
    "! Gibt es das Entwicklungsobjekt im Repository? Aktiv muss es dafür nicht sein.
    "! @parameter iv_object_type | Objektart wie im Objektkatalog, etwa TABL, CLAS oder DDLS
    "! @parameter iv_object_name | Name des Objekts; Groß- und Kleinschreibung ist gleichgültig
    "! @parameter rv_exists      | Das Objekt steht im Objektkatalog und ist nicht als gelöscht markiert
    CLASS-METHODS object_exists
      IMPORTING
        iv_object_type   TYPE csequence
        iv_object_name   TYPE csequence
      RETURNING
        VALUE(rv_exists) TYPE abap_bool.

  PRIVATE SECTION.
    "! Namensmuster der generierten Klassen; nur solche Klassen werden dynamisch erzeugt
    CONSTANTS c_class_pattern TYPE string VALUE `ZCL_TDP_A_*`.

    "! Erzeugt eine Instanz der generierten Klasse einer Tabelle.
    "! Der Name wird vorher gegen das Namensmuster geprüft.
    "! @parameter iv_class_name | Name der generierten Klasse
    "! @parameter ro_object     | Neue Instanz, noch ohne Bezug auf eine Schnittstelle
    "! @raising zcx_tdp | Der Name passt nicht zum Muster oder die Klasse fehlt oder ist nicht aktiv
    CLASS-METHODS create_table_object
      IMPORTING
        iv_class_name    TYPE ztdp_object_name
      RETURNING
        VALUE(ro_object) TYPE REF TO object
      RAISING
        zcx_tdp.

ENDCLASS.


CLASS zcl_tdp_db_factory IMPLEMENTATION.

  METHOD get_db.
    ro_db = NEW zcl_tdp_db( ).
  ENDMETHOD.


  METHOD get_transfer.
    TRY.
        ro_transfer ?= create_table_object( iv_class_name ).
      CATCH cx_sy_move_cast_error INTO DATA(lx_cast).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e012(ztdp) WITH iv_class_name EXPORTING previous = lx_cast.
    ENDTRY.
  ENDMETHOD.


  METHOD get_cleanup.
    TRY.
        ro_cleanup ?= create_table_object( iv_class_name ).
      CATCH cx_sy_move_cast_error INTO DATA(lx_cast).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e012(ztdp) WITH iv_class_name EXPORTING previous = lx_cast.
    ENDTRY.
  ENDMETHOD.


  METHOD create_table_object.
    " Nur die generierten Klassen des Table Delta Pointer, keine beliebigen Klassen
    IF iv_class_name NP c_class_pattern.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e012(ztdp) WITH iv_class_name.
    ENDIF.
    TRY.
        CREATE OBJECT ro_object TYPE (iv_class_name).
      CATCH cx_sy_create_object_error INTO DATA(lx_create).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e012(ztdp) WITH iv_class_name EXPORTING previous = lx_create.
    ENDTRY.
  ENDMETHOD.

  METHOD get_generator.
    ro_generator = NEW zcl_tdp_generator( ).
  ENDMETHOD.

  METHOD get_dictionary.
    ro_dictionary = NEW zcl_tdp_dictionary( ).
  ENDMETHOD.

  METHOD get_statistics.
    TRY.
        ro_statistics ?= create_table_object( iv_class_name ).
      CATCH cx_sy_move_cast_error INTO DATA(lx_cast).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e012(ztdp) WITH iv_class_name EXPORTING previous = lx_cast.
    ENDTRY.
  ENDMETHOD.

  METHOD get_system_id.
    rv_system_id = sy-sysid.
  ENDMETHOD.

  METHOD object_exists.
    DATA(lv_type) = CONV trobjtype( to_upper( iv_object_type ) ).
    DATA(lv_name) = CONV sobj_name( to_upper( iv_object_name ) ).

    " Der Objektkatalog kennt jedes Entwicklungsobjekt, auch ein noch nicht aktiviertes
    SELECT SINGLE @abap_true FROM tadir
      WHERE pgmid    = 'R3TR'
        AND object   = @lv_type
        AND obj_name = @lv_name
        AND delflag  = @abap_false
      INTO @rv_exists.
  ENDMETHOD.
ENDCLASS.

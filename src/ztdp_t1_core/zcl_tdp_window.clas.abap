"! Bestimmt das Lesefenster eines Abnehmers für eine Tabelle und prüft, ob sein Stand noch
"! lückenlos lesbar ist. Der Abnehmer hält seinen letzten gelesenen Batch selbst, liest die
"! Delta-View mit dem gelieferten Fenster und merkt sich danach BATCH_TO als neuen Stand.
"! Wer eine Delta-View ohne diese Prüfung liest, kann nach einem Cleanup Änderungen verpassen.
CLASS zcl_tdp_window DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES:
      "! Lesefenster: gelesen wird mit BATCH größer BATCH_FROM bis einschließlich BATCH_TO
      BEGIN OF ty_window,
        "! Stand des Abnehmers; gelesen wird mit BATCH größer als dieser Wert
        batch_from TYPE ztdp_batchno,
        "! Letzter abgeschlossener Batch der Gruppe; gelesen wird bis einschließlich
        batch_to   TYPE ztdp_batchno,
      END OF ty_window.

    "! Legt die Quelle der Einstellungen fest
    "! @parameter io_config | Einstellungen; ohne Angabe die gespeicherten
    METHODS constructor
      IMPORTING
        io_config TYPE REF TO zcl_tdp_config OPTIONAL.

    "! Fenster für die Delta-View Stand (Stufe 1, über die Delta-Pointer-Tabelle)
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter iv_from    | Letzter vom Abnehmer gelesener Batch
    "! @parameter rs_window  | Lesefenster: BATCH größer BATCH_FROM bis einschließlich BATCH_TO
    "! @raising zcx_tdp | Tabelle nicht aktiv oder Stand liegt vor der Aktivierung
    METHODS for_state
      IMPORTING
        iv_tabname       TYPE ztdp_tabname
        iv_from          TYPE ztdp_batchno
      RETURNING
        VALUE(rs_window) TYPE ty_window
      RAISING
        zcx_tdp.

    "! Fenster für die Verlaufs-View (ab Stufe 2, über die Historie)
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter iv_from    | Letzter vom Abnehmer gelesener Batch
    "! @parameter rs_window  | Lesefenster: BATCH größer BATCH_FROM bis einschließlich BATCH_TO
    "! @raising zcx_tdp | Tabelle nicht aktiv, ohne Historie, oder Stand liegt außerhalb der Haltefrist
    METHODS for_history
      IMPORTING
        iv_tabname       TYPE ztdp_tabname
        iv_from          TYPE ztdp_batchno
      RETURNING
        VALUE(rs_window) TYPE ty_window
      RAISING
        zcx_tdp.
    "! Startstand für einen neuen Abnehmer: der Batch, bei dem die Tabelle aktiviert wurde.
    "! Der Abnehmer merkt sich diesen Wert, liest die Quelltabelle vollständig und danach
    "! das Delta ab diesem Stand. Änderungen während des Vollabzugs gehen so nicht verloren.
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter rv_batch   | Batch der Aktivierung; als IV_FROM an for_state oder for_history zu übergeben
    "! @raising zcx_tdp | Tabelle nicht aktiv
    METHODS start_batch
      IMPORTING
        iv_tabname      TYPE ztdp_tabname
      RETURNING
        VALUE(rv_batch) TYPE ztdp_batchno
      RAISING
        zcx_tdp.

  PRIVATE SECTION.
    TYPES:
      "! Stufe und Batch-Stände einer aktiven Tabelle
      BEGIN OF ty_state,
        "! Stufe der Tabelle: 1 Stand, 2 Verlauf, 3 Abbild
        tdp_level  TYPE ztdp_level,
        "! Batch, bei dem die Tabelle aktiviert wurde
        init_batch TYPE ztdp_batchno,
        "! Ältester Batch, der in der Historie noch lesbar ist
        min_batch  TYPE ztdp_batchno,
        "! Letzter abgeschlossener Batch der Gruppe
        last_batch TYPE ztdp_batchno,
      END OF ty_state.

    "! Einstellungen der Tabellen
    DATA mo_config TYPE REF TO zcl_tdp_config.

    "! Liest Stufe und Batch-Stände; lehnt Tabellen ab, die nicht aktiv sind
    "! @parameter iv_tabname | Quelltabelle
    "! @parameter rs_state   | Stufe der Tabelle, Batch der Aktivierung, ältester lesbarer und letzter Batch
    "! @raising zcx_tdp | Tabelle nicht eingerichtet oder nicht im Status Aktiv
    METHODS read_state
      IMPORTING
        iv_tabname      TYPE ztdp_tabname
      RETURNING
        VALUE(rs_state) TYPE ty_state
      RAISING
        zcx_tdp.

ENDCLASS.


CLASS zcl_tdp_window IMPLEMENTATION.

  METHOD constructor.
    mo_config = COND #( WHEN io_config IS BOUND THEN io_config ELSE NEW zcl_tdp_config( ) ).
  ENDMETHOD.


  METHOD for_state.
    DATA(ls_state) = read_state( iv_tabname ).

    " Die Delta-Pointer-Tabelle kennt nur Änderungen seit der Aktivierung
    IF iv_from < ls_state-init_batch.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e029(ztdp) WITH |{ iv_from }| |{ ls_state-init_batch }| iv_tabname.
    ENDIF.

    rs_window = VALUE #( batch_from = iv_from
                         batch_to   = ls_state-last_batch ).
  ENDMETHOD.


  METHOD for_history.
    DATA(ls_state) = read_state( iv_tabname ).

    IF ls_state-tdp_level < zif_tdp_constants=>tdp_level-history.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e028(ztdp) WITH iv_tabname ls_state-tdp_level.
    ENDIF.
    " Der Abnehmer braucht alle Batches ab seinem Stand plus eins
    IF iv_from < ls_state-min_batch - 1.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e009(ztdp) WITH |{ iv_from }| |{ ls_state-min_batch }| iv_tabname.
    ENDIF.

    rs_window = VALUE #( batch_from = iv_from
                         batch_to   = ls_state-last_batch ).
  ENDMETHOD.


  METHOD read_state.
    DATA(ls_table) = mo_config->get_table( iv_tabname ).
    rs_state-tdp_level = ls_table-tdp_level.

    SELECT SINGLE status, init_batch, min_batch FROM ztdp_stat
      WHERE tabname = @iv_tabname
      INTO @DATA(ls_stat).
    " Nur eine aktive Tabelle liefert ein lückenloses Delta; Tabellen im Status Lücke werden abgelehnt
    IF ls_stat-status <> zif_tdp_constants=>status-active.
      RAISE EXCEPTION TYPE zcx_tdp MESSAGE e008(ztdp) WITH iv_tabname ls_stat-status.
    ENDIF.
    rs_state-init_batch = ls_stat-init_batch.
    rs_state-min_batch  = ls_stat-min_batch.

    SELECT SINGLE last_batch FROM ztdp_ctl
      WHERE group_id = @ls_table-group_id
      INTO @rs_state-last_batch.
  ENDMETHOD.

  METHOD start_batch.
    " READ_STATE lehnt Tabellen ab, die nicht aktiv sind; Tabellen im Status Lücke werden abgelehnt
    rv_batch = read_state( iv_tabname )-init_batch.
  ENDMETHOD.
ENDCLASS.

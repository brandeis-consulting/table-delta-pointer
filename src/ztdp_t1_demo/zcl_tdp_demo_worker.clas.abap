"! Aufgabe für den Lasttest der Abnahme (ZCL_TDP_DEMO_ACCEPT). Jede Instanz läuft über
"! CL_ABAP_PARALLEL in einer eigenen Sitzung, also mit eigener Datenbanktransaktion.
"! <ul>
"! <li>Schreiber: legt Aufträge mit Positionen an, ändert und löscht sie und ändert gemeinsame
"! Aufträge, die auch die anderen Schreiber ändern. Jede Runde ist eine Transaktion; jede
"! siebte bleibt vor dem Commit eine Weile offen.</li>
"! <li>Übertragungsjob: überträgt das Log der Gruppe wiederholt, solange die Schreiber Logsätze
"! liefern. Er endet nach einer Folge leerer Läufe oder spätestens nach einer Höchstdauer.</li>
"! </ul>
CLASS zcl_tdp_demo_worker DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_abap_parallel.

    CONSTANTS:
      "! Rolle der Aufgabe
      BEGIN OF c_role,
        "! Ändert die Demo-Tabellen
        writer   TYPE c LENGTH 1 VALUE 'W',
        "! Überträgt das Log der Gruppe
        transfer TYPE c LENGTH 1 VALUE 'T',
      END OF c_role.
    "! Gruppe der Demo-Tabellen
    CONSTANTS c_group TYPE ztdp_group VALUE 'DEMO'.
    "! Anzahl der gemeinsamen Aufträge SHARED0000 bis SHARED0004
    CONSTANTS c_shared_orders TYPE i VALUE 5.
    "! Übertragungsjob: längste Laufzeit in Sekunden, auch wenn nie ein Logsatz ankommt
    CONSTANTS c_job_max_seconds TYPE i VALUE 60.

    "! Rolle der Aufgabe, siehe C_ROLE
    DATA mv_role TYPE c LENGTH 1 READ-ONLY.
    "! Nummer des Schreibers
    DATA mv_number TYPE i READ-ONLY.
    "! Phase des Tests
    DATA mv_phase TYPE i READ-ONLY.
    "! Schreiber: Transaktionen. Übertragungsjob: leere Läufe in Folge, nach denen er endet.
    DATA mv_rounds TYPE i READ-ONLY.
    "! Beginn der Aufgabe in ihrer Sitzung
    DATA mv_started_at TYPE utclong READ-ONLY.
    "! Ende der Aufgabe in ihrer Sitzung
    DATA mv_ended_at TYPE utclong READ-ONLY.
    "! Schreiber: Anzahl der Änderungsanweisungen. Übertragungsjob: Läufe mit Batch.
    DATA mv_count TYPE i READ-ONLY.
    "! Übertragungsjob: übertragene Logsätze
    DATA mv_log_rows TYPE int8 READ-ONLY.
    "! Leer, wenn die Aufgabe ohne Fehler durchlief
    DATA mv_error TYPE string READ-ONLY.

    "! @parameter iv_role   | Rolle der Aufgabe, siehe C_ROLE
    "! @parameter iv_number | Nummer des Schreibers; bestimmt seine Auftragsnummern
    "! @parameter iv_phase  | Phase des Tests; hält die Auftragsnummern der Phasen auseinander
    "! @parameter iv_rounds | Schreiber: Transaktionen. Übertragungsjob: leere Läufe in Folge,
    "!                        nach denen er endet.
    METHODS constructor
      IMPORTING
        iv_role   TYPE clike
        iv_number TYPE i DEFAULT 0
        iv_phase  TYPE i DEFAULT 1
        iv_rounds TYPE i.

    "! Auftragsnummer eines Schreibers in einer Runde
    "! @parameter iv_number   | Nummer des Schreibers
    "! @parameter iv_phase    | Phase des Tests
    "! @parameter iv_round    | Runde des Schreibers
    "! @parameter rv_order_id | Auftragsnummer
    CLASS-METHODS order_id
      IMPORTING
        iv_number          TYPE i
        iv_phase           TYPE i
        iv_round           TYPE i
      RETURNING
        VALUE(rv_order_id) TYPE ztdp_demo_hdr-order_id.

    "! Nummer eines gemeinsamen Auftrags
    "! @parameter iv_index    | Laufende Nummer ab 0, kleiner als C_SHARED_ORDERS
    "! @parameter rv_order_id | Auftragsnummer
    CLASS-METHODS shared_order_id
      IMPORTING
        iv_index           TYPE i
      RETURNING
        VALUE(rv_order_id) TYPE ztdp_demo_hdr-order_id.

  PRIVATE SECTION.
    "! Rolle Schreiber: legt an, ändert und löscht; eine Transaktion je Runde
    METHODS write.

    "! Rolle Übertragungsjob: überträgt, bis nach dem ersten Lauf mit Logsätzen MV_ROUNDS Läufe
    "! in Folge leer waren, höchstens C_JOB_MAX_SECONDS lang
    METHODS transfer.

    "! Hält die Sitzung für die angegebene Zeit beschäftigt
    "! @parameter iv_millis | Dauer in Millisekunden
    METHODS pause
      IMPORTING
        iv_millis TYPE i.

ENDCLASS.


CLASS zcl_tdp_demo_worker IMPLEMENTATION.

  METHOD constructor.
    mv_role   = iv_role.
    mv_number = iv_number.
    mv_phase  = iv_phase.
    mv_rounds = iv_rounds.
  ENDMETHOD.


  METHOD order_id.
    rv_order_id = |W{ iv_number }P{ iv_phase }{ iv_round WIDTH = 5 ALIGN = RIGHT PAD = '0' }|.
  ENDMETHOD.


  METHOD shared_order_id.
    rv_order_id = |SHARED{ iv_index WIDTH = 4 ALIGN = RIGHT PAD = '0' }|.
  ENDMETHOD.


  METHOD if_abap_parallel~do.
    mv_started_at = utclong_current( ).
    CASE mv_role.
      WHEN c_role-writer.
        write( ).
      WHEN c_role-transfer.
        transfer( ).
    ENDCASE.
    mv_ended_at = utclong_current( ).
  ENDMETHOD.


  METHOD write.
    TRY.
        DO mv_rounds TIMES.
          DATA(lv_round) = sy-index.
          DATA(lv_order) = order_id( iv_number = mv_number iv_phase = mv_phase iv_round = lv_round ).

          " Neuer Auftrag mit zwei Positionen
          INSERT ztdp_demo_hdr FROM @( VALUE #( order_id     = lv_order
                                                customer     = |K{ mv_number }|
                                                order_date   = '20261213'
                                                order_status = 'A'
                                                amount       = lv_round
                                                currency     = 'EUR'
                                                note         = |Schreiber { mv_number }, Runde { lv_round }|
                                                changed_at   = utclong_current( ) ) ) ##NO_TEXT.
          INSERT ztdp_demo_itm FROM TABLE @( VALUE #( order_id = lv_order unit = 'ST'
                                                      ( item_no = '000010' material = 'M-01' quantity = lv_round )
                                                      ( item_no = '000020' material = 'M-02' quantity = 1 ) ) ).
          mv_count += 2.

          " Den Auftrag von vor zwei Runden ändern: Kopf und eine Position
          IF lv_round > 2.
            DATA(lv_earlier) = order_id( iv_number = mv_number iv_phase = mv_phase iv_round = lv_round - 2 ).
            UPDATE ztdp_demo_hdr SET order_status = 'B',
                                     amount       = amount + 10,
                                     changed_at   = @( utclong_current( ) )
              WHERE order_id = @lv_earlier.
            UPDATE ztdp_demo_itm SET quantity = quantity + 1
              WHERE order_id = @lv_earlier AND item_no = '000010'.
            mv_count += 2.
          ENDIF.

          " Jede fünfte Runde: den Auftrag von vor vier Runden löschen, erst die Positionen
          IF lv_round MOD 5 = 0 AND lv_round > 4.
            DATA(lv_old) = order_id( iv_number = mv_number iv_phase = mv_phase iv_round = lv_round - 4 ).
            DELETE FROM ztdp_demo_itm WHERE order_id = @lv_old.
            DELETE FROM ztdp_demo_hdr WHERE order_id = @lv_old.
            mv_count += 2.
          ENDIF.

          " Ein gemeinsamer Auftrag, den auch die anderen Schreiber ändern: Die Zeilensperre
          " bringt die Änderungen am selben Schlüssel in eine Reihenfolge
          DATA(lv_shared) = shared_order_id( lv_round MOD c_shared_orders ).
          UPDATE ztdp_demo_hdr SET amount     = amount + 1,
                                   note       = @( |Schreiber { mv_number }, Runde { lv_round }| ),
                                   changed_at = @( utclong_current( ) )
            WHERE order_id = @lv_shared ##NO_TEXT.
          mv_count += 1.

          " Lange Transaktion: Ihre Logsätze werden erst sichtbar, wenn spätere schon übertragen sind
          IF lv_round MOD 7 = 0.
            pause( 300 ).
          ENDIF.
          COMMIT WORK.
        ENDDO.

      CATCH cx_sy_open_sql_db INTO DATA(lx_sql).
        ROLLBACK WORK.
        mv_error = lx_sql->get_text( ).
    ENDTRY.
  ENDMETHOD.


  METHOD transfer.
    DATA(lo_transfer) = NEW zcl_tdp_transfer( ).
    DATA(lv_deadline) = utclong_add( val     = utclong_current( )
                                     seconds = c_job_max_seconds ).
    DATA(lv_empty_runs) = 0.

    WHILE utclong_current( ) < lv_deadline.
      DATA(ls_run) = lo_transfer->run( c_group ).
      IF ls_run-run_result <> zif_tdp_constants=>run_result-success.
        mv_error = ls_run-message_text.
        RETURN.
      ENDIF.

      IF ls_run-batch_no > 0.
        mv_count += 1.
        mv_log_rows += ls_run-log_rows.
        lv_empty_runs = 0.
      ELSEIF mv_count > 0.
        " Leere Läufe zählen erst, nachdem die Schreiber begonnen haben
        lv_empty_runs += 1.
        IF lv_empty_runs >= mv_rounds.
          RETURN.
        ENDIF.
      ENDIF.
      pause( 100 ).
    ENDWHILE.
  ENDMETHOD.


  METHOD pause.
    DATA(lv_until) = utclong_add( val     = utclong_current( )
                                  seconds = CONV decfloat34( iv_millis ) / 1000 ).
    WHILE utclong_current( ) < lv_until.
      " Beschäftigt warten: Die Transaktion der Sitzung bleibt dabei offen
    ENDWHILE.
  ENDMETHOD.

ENDCLASS.

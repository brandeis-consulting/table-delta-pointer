"! Hintergrundoperation für eine Aktion des Table Delta Pointer.
"! Generieren und Aktivieren legen Entwicklungs- und Datenbankobjekte an und schließen dabei
"! die Transaktion ab. Das darf nicht innerhalb der RAP-Verarbeitung geschehen; die Pflege der
"! Einstellungen plant die Aktion deshalb hier ein. Sie startet mit dem Commit des Aufrufers.
CLASS zcl_tdp_bg_action DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_bgmc_op_single_tx_uncontr.

    "! Merkt sich, welche Aktion die Operation für welche Tabelle ausführen soll
    "! @parameter iv_action  | Aktion, siehe Konstante C_ACTION der Klasse ZCL_TDP_ACTION
    "! @parameter iv_tabname | Quelltabelle
    METHODS constructor
      IMPORTING
        iv_action  TYPE zcl_tdp_action=>ty_action
        iv_tabname TYPE ztdp_tabname.

    "! Plant die Aktion zur Ausführung im Hintergrund ein.
    "! Muss in der Sicherungsphase des Aufrufers laufen.
    "! @parameter iv_action  | Aktion, siehe Konstante C_ACTION der Klasse ZCL_TDP_ACTION
    "! @parameter iv_tabname | Quelltabelle
    "! @raising zcx_tdp | Der Hintergrundprozess lässt sich nicht einplanen
    CLASS-METHODS enqueue
      IMPORTING
        iv_action  TYPE zcl_tdp_action=>ty_action
        iv_tabname TYPE ztdp_tabname
      RAISING
        zcx_tdp.

  PRIVATE SECTION.
    "! Auszuführende Aktion
    DATA mv_action TYPE zcl_tdp_action=>ty_action.
    "! Quelltabelle, für die die Aktion läuft
    DATA mv_tabname TYPE ztdp_tabname.

ENDCLASS.


CLASS zcl_tdp_bg_action IMPLEMENTATION.

  METHOD constructor.
    mv_action = iv_action.
    mv_tabname = iv_tabname.
  ENDMETHOD.


  METHOD enqueue.
    TRY.
        DATA(lo_process) = cl_bgmc_process_factory=>get_default( )->create( ).
        lo_process->set_name( CONV #( |TDP { iv_action } { iv_tabname }| ) ).
        lo_process->set_operation_tx_uncontrolled( NEW zcl_tdp_bg_action( iv_action  = iv_action
                                                                          iv_tabname = iv_tabname ) ).
        lo_process->save_for_execution( ).
      CATCH cx_bgmc INTO DATA(lx_bgmc).
        RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno = '053'
                                                iv_v1    = iv_tabname
                                                iv_text  = lx_bgmc->get_text( )
                                                previous = lx_bgmc ).
    ENDTRY.
  ENDMETHOD.


  METHOD if_bgmc_op_single_tx_uncontr~execute.
    " Fehler stehen im Laufprotokoll; die Operation selbst gilt als erledigt
    NEW zcl_tdp_action( )->execute( iv_action  = mv_action
                                    iv_tabname = mv_tabname ).
  ENDMETHOD.

ENDCLASS.

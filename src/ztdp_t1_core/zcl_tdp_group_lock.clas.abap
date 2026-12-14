"! Sperre einer Konsistenzgruppe (Sperrobjekt EZTDP_GRP).
"! Übertragung und Cleanup einer Gruppe laufen nie gleichzeitig: Beide ändern die
"! Delta-Pointer-Tabelle, und der Cleanup verschiebt den ältesten lesbaren Batch.
CLASS zcl_tdp_group_lock DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Sperrt die Gruppe für den laufenden Übertragungs- oder Cleanup-Lauf.
    "! Die Sperre hängt an der Sitzung und geht nicht an die Verbuchung über.
    "! @parameter iv_group_id | Gruppe
    "! @raising zcx_tdp | Die Gruppe ist durch einen anderen Lauf gesperrt,
    "!                    oder die Sperre lässt sich aus technischen Gründen nicht setzen
    CLASS-METHODS lock
      IMPORTING
        iv_group_id TYPE ztdp_group
      RAISING
        zcx_tdp.

    "! Gibt die Sperre frei; ein Fehler dabei wird nicht gemeldet
    "! @parameter iv_group_id | Gruppe
    CLASS-METHODS unlock
      IMPORTING
        iv_group_id TYPE ztdp_group.

  PRIVATE SECTION.
    "! Name des Sperrobjekts mit dem Sperrparameter GROUP_ID
    CONSTANTS c_lock_object TYPE if_abap_lock_object=>tv_name VALUE 'EZTDP_GRP'.

ENDCLASS.


CLASS zcl_tdp_group_lock IMPLEMENTATION.

  METHOD lock.
    TRY.
        cl_abap_lock_object_factory=>get_instance( iv_name = c_lock_object )->enqueue(
          it_parameter = VALUE #( ( name = 'GROUP_ID' value = REF #( iv_group_id ) ) )
          _scope       = if_abap_lock_object=>cs_scope-no_update_program ).
      CATCH cx_abap_foreign_lock INTO DATA(lx_foreign).
        RAISE EXCEPTION TYPE zcx_tdp MESSAGE e010(ztdp) WITH iv_group_id EXPORTING previous = lx_foreign.
      CATCH cx_abap_lock_failure INTO DATA(lx_failure).
        RAISE EXCEPTION zcx_tdp=>new_with_text( iv_msgno = '003'
                                                iv_v1    = 'ENQUEUE'
                                                iv_text  = lx_failure->get_text( )
                                                previous = lx_failure ).
    ENDTRY.
  ENDMETHOD.


  METHOD unlock.
    TRY.
        cl_abap_lock_object_factory=>get_instance( iv_name = c_lock_object )->dequeue(
          it_parameter = VALUE #( ( name = 'GROUP_ID' value = REF #( iv_group_id ) ) )
          _scope       = if_abap_lock_object=>cs_scope-no_update_program ).
      CATCH cx_abap_lock_failure ##NO_HANDLER.
        " Die Sperre fällt spätestens mit dem Ende der Sitzung
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

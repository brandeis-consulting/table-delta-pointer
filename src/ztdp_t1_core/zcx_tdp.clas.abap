"! Ausnahme des Table Delta Pointer.
"! Auslösen mit RAISE EXCEPTION TYPE zcx_tdp MESSAGE e001(ztdp) WITH ...
"! oder mit RAISE EXCEPTION zcx_tdp=>new_with_text( ... ), wenn ein langer Fremdtext mitgegeben wird.
CLASS zcx_tdp DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_t100_message.
    INTERFACES if_t100_dyn_msg.

    "! Weitere Meldungen zum Fehler, zum Beispiel alle Befunde einer Generierung
    DATA details TYPE string_table READ-ONLY.

    "! Erzeugt die Ausnahme zu einer Nachricht; ohne Nachricht gilt der Standardtext der Ausnahmeklassen
    "! @parameter textid   | Schlüssel der Nachricht mit den Namen der Attribute für die Platzhalter
    "! @parameter previous | Ausnahme, die den Fehler ausgelöst hat
    METHODS constructor
      IMPORTING
        textid   LIKE if_t100_message=>t100key OPTIONAL
        previous LIKE previous OPTIONAL.

    "! Erzeugt eine Ausnahme zu einer Nachricht der Klasse ZTDP, deren Variablen 2 bis 4
    "! einen langen Text aufnehmen (zum Beispiel den Text eines SQL-Fehlers).
    "! @parameter iv_msgno   | Nachricht mit den Platzhaltern &1 und &2&3&4
    "! @parameter iv_v1      | Wert für &1
    "! @parameter iv_text    | Text für &2&3&4, wird auf 150 Zeichen gekürzt
    "! @parameter it_details | Weitere Meldungen, ungekürzt
    "! @parameter previous   | Ausnahme, die den Fehler ausgelöst hat
    "! @parameter ro_exception | Ausnahme vom Typ E, bereit für RAISE EXCEPTION
    CLASS-METHODS new_with_text
      IMPORTING
        iv_msgno            TYPE symsgno
        iv_v1               TYPE clike OPTIONAL
        iv_text             TYPE csequence
        it_details          TYPE string_table OPTIONAL
        previous            TYPE REF TO cx_root OPTIONAL
      RETURNING
        VALUE(ro_exception) TYPE REF TO zcx_tdp.
    "! Teilt einen Text auf drei Nachrichtenvariablen zu je 50 Zeichen auf.
    "! Nachrichtenvariablen verlieren Leerzeichen am Ende; ein Leerzeichen an der Trennstelle
    "! wandert deshalb an den Anfang des nächsten Teils. Der Rest über 150 Zeichen entfällt.
    "! @parameter iv_text  | Text beliebiger Länge
    "! @parameter ev_part1 | Erster Teil, höchstens 50 Zeichen
    "! @parameter ev_part2 | Zweiter Teil; leer, wenn der Text in den ersten Teil passt
    "! @parameter ev_part3 | Dritter Teil; leer, wenn der Text in die ersten beiden Teile passt
    CLASS-METHODS split_text
      IMPORTING
        iv_text  TYPE csequence
      EXPORTING
        ev_part1 TYPE symsgv
        ev_part2 TYPE symsgv
        ev_part3 TYPE symsgv.

  PROTECTED SECTION.

  PRIVATE SECTION.

ENDCLASS.


CLASS zcx_tdp IMPLEMENTATION.

  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    CLEAR me->textid.
    IF textid IS INITIAL.
      if_t100_message~t100key = if_t100_message=>default_textid.
    ELSE.
      if_t100_message~t100key = textid.
    ENDIF.
  ENDMETHOD.


  METHOD new_with_text.
    ro_exception = NEW #( textid   = VALUE #( msgid = 'ZTDP'
                                              msgno = iv_msgno
                                              attr1 = 'IF_T100_DYN_MSG~MSGV1'
                                              attr2 = 'IF_T100_DYN_MSG~MSGV2'
                                              attr3 = 'IF_T100_DYN_MSG~MSGV3'
                                              attr4 = 'IF_T100_DYN_MSG~MSGV4' )
                          previous = previous ).
    ro_exception->if_t100_dyn_msg~msgty = 'E'.
    ro_exception->if_t100_dyn_msg~msgv1 = iv_v1.
    split_text( EXPORTING iv_text  = iv_text
                IMPORTING ev_part1 = ro_exception->if_t100_dyn_msg~msgv2
                          ev_part2 = ro_exception->if_t100_dyn_msg~msgv3
                          ev_part3 = ro_exception->if_t100_dyn_msg~msgv4 ).
    ro_exception->details = it_details.
  ENDMETHOD.

  METHOD split_text.
    CONSTANTS lc_part_length TYPE i VALUE 50.
    DATA lt_parts TYPE string_table.

    CLEAR: ev_part1, ev_part2, ev_part3.

    DATA(lv_rest) = CONV string( iv_text ).
    DO 3 TIMES.
      IF lv_rest IS INITIAL.
        EXIT.
      ENDIF.
      DATA(lv_length) = nmin( val1 = strlen( lv_rest )
                              val2 = lc_part_length ).
      " Leerzeichen am Ende des Teils dem nächsten Teil überlassen
      WHILE lv_length > 1 AND substring( val = lv_rest off = lv_length - 1 len = 1 ) = ` `.
        lv_length -= 1.
      ENDWHILE.
      APPEND substring( val = lv_rest len = lv_length ) TO lt_parts.
      lv_rest = substring( val = lv_rest off = lv_length ).
    ENDDO.

    ev_part1 = VALUE #( lt_parts[ 1 ] OPTIONAL ).
    ev_part2 = VALUE #( lt_parts[ 2 ] OPTIONAL ).
    ev_part3 = VALUE #( lt_parts[ 3 ] OPTIONAL ).
  ENDMETHOD.
ENDCLASS.

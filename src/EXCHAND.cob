      *================================================================*
      * HTTP-EXCEPTION  -  RAISE HTTPException(status, detail)         *
      * MIRRORS: fastapi/exceptions.py  HTTPException                  *
      * AND THE {"detail": ...} SHAPE OF fastapi/exception_handlers.py *
      * SATIRE: THE ORIGINAL RAISES AN EXCEPTION. WE FILL IN A FORM,   *
      * IN TRIPLICATE, AND HAND BACK THE CARBON COPY.                 *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. HTTP-EXCEPTION.
       AUTHOR. FASTCOBOL TEAM.
       DATE-WRITTEN. 2026-12-04.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
      * THE JSON WORK AREA IS SHARED WITH EVERYBODY WHO ASKS FOR IT.
      * WE RESET IT BEFORE USE, THE WAY YOUR MOTHER TAUGHT YOU TO
      * WASH A DISH BEFORE YOU PUT THE NEXT ONE IN THE SINK.
       COPY JSONBUF.

       LINKAGE SECTION.
       COPY HTTPRESP.
       01  LS-STATUS               PIC 9(3).
       01  LS-DETAIL               PIC X(256).

       PROCEDURE DIVISION USING HTTP-RESPONSE LS-STATUS LS-DETAIL.

       0000-MAIN.
           PERFORM 1000-BUILD-DETAIL-JSON
           MOVE LS-STATUS TO RESP-STATUS
           GOBACK.

      *----------------------------------------------------------------*
      * BUILD {"detail":"<LS-DETAIL>"} THROUGH THE JSON WRITER.        *
      * THE WRITER ESCAPES THE TEXT, SO A DETAIL WITH A QUOTE IN IT    *
      * IS STILL LEGAL JSON. NOBODY CHECKS THIS, BUT IT IS LEGAL.      *
      *----------------------------------------------------------------*
       1000-BUILD-DETAIL-JSON.
           SET JB-OP-RESET TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           END-CALL
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-BEGIN TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           END-CALL
           MOVE "detail" TO JB-KEY
           MOVE LS-DETAIL TO JB-VAL
           MOVE 0 TO JB-VAL-LEN
           SET JB-OP-STRING TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           END-CALL
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-END TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           END-CALL
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE
           END-CALL.

       END PROGRAM HTTP-EXCEPTION.

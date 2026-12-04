      *================================================================*
      * JSONWRT  -  JSON WRITER AND JSON RESPONDER                     *
      * MIRRORS:  fastapi/encoders.py (jsonable_encoder) and the       *
      *           JSONResponse(...) call that ships its result.        *
      * JSON-WRITER  BUILDS JSON TEXT ONE MEMBER AT A TIME IN JB-DATA. *
      * JSON-RESPOND COPIES THE FINISHED TEXT INTO HTTP-RESPONSE.      *
      * NO JSON LIBRARY WAS HARMED IN THE MAKING OF THIS PROGRAM.      *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. JSON-WRITER.
       AUTHOR. FASTCOBOL FRAMEWORK GROUP.
       DATE-WRITTEN. 2026-12-04.
      *----------------------------------------------------------------*
      * NOTE FOR MAINTAINERS: COMMA BOOKKEEPING LIVES IN              *
      * JB-NEED-COMMA(JB-DEPTH + 1). THE FIRST MEMBER OF A CONTAINER   *
      * IS THE ONLY ONE THAT DOES NOT GET A COMMA IN FRONT OF IT.      *
      * THIS IS CALLED "STRUCTURED OUTPUT". THE 1979 MANUAL SAYS SO.   *
      *----------------------------------------------------------------*
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-PTR                  PIC 9(5) COMP.
       01  WS-FRAG                 PIC X(2048).
       01  WS-FRAG-LEN             PIC 9(5) COMP.
       01  WS-SRC                  PIC X(2048).
       01  WS-SRC-LEN              PIC 9(5) COMP.
       01  WS-VAL-LEN-WORK         PIC 9(5) COMP.
       01  WS-ESC                  PIC X(8).
       01  WS-ESC-LEN              PIC 9(2) COMP.
       01  WS-ONE-CHAR             PIC X.
       01  WS-CHAR-POS             PIC 9(5) COMP.
       01  WS-CHAR-CODE            PIC 9(3) COMP.
       01  WS-HI                   PIC 9(2) COMP.
       01  WS-LO                   PIC 9(2) COMP.
       01  WS-HEX-DIGITS           PIC X(16) VALUE "0123456789abcdef".
       01  WS-DEPTH-IDX            PIC 9(2) COMP.
       01  WS-NUM-EDIT             PIC -(13)9.9(4).
       01  WS-INT-WORK             PIC S9(13).
       01  WS-INT-EDIT             PIC -(13)9.
       01  WS-NUM-TEXT             PIC X(32).
       01  WS-NUM-LEN              PIC 9(2) COMP.
       01  WS-OVERFLOW-FLAG        PIC X VALUE "N".
           88  WS-OVERFLOWED           VALUE "Y".
           88  WS-ROOM-LEFT            VALUE "N".
      *
       LINKAGE SECTION.
       COPY JSONBUF.
      *
       PROCEDURE DIVISION USING JSON-BUFFER.
      *----------------------------------------------------------------*
      * 0000  DISPATCH. ONE CALL, ONE OP, ONE GOBACK. THE CALLER       *
      *       IS EXPECTED TO KNOW WHAT IT IS DOING. WE DO NOT CHECK.   *
      *----------------------------------------------------------------*
       0000-MAIN.
           EVALUATE TRUE
               WHEN JB-OP-RESET
                   PERFORM 1000-RESET
               WHEN JB-OP-OBJ-BEGIN
                   PERFORM 2000-OBJ-BEGIN
               WHEN JB-OP-OBJ-END
                   PERFORM 2050-OBJ-END
               WHEN JB-OP-ARR-BEGIN
                   PERFORM 2100-ARR-BEGIN
               WHEN JB-OP-ARR-END
                   PERFORM 2150-ARR-END
               WHEN JB-OP-STRING
                   PERFORM 2200-STRING-VALUE
               WHEN JB-OP-INTEGER
                   PERFORM 2300-INTEGER-VALUE
               WHEN JB-OP-NUMBER
                   PERFORM 2400-NUMBER-VALUE
               WHEN JB-OP-BOOLEAN
                   PERFORM 2500-BOOLEAN-VALUE
               WHEN JB-OP-NULL
                   PERFORM 2600-NULL-VALUE
               WHEN JB-OP-RAW
                   PERFORM 2700-RAW-VALUE
               WHEN OTHER
                   CONTINUE
           END-EVALUATE
      *    THE VALUE HAS BEEN CONSUMED. SAY SO, SO NOBODY IS SURPRISED.
           MOVE 0 TO JB-VAL-LEN
           GOBACK.

      *----------------------------------------------------------------*
      * 1000  RESET. WIPES THE BUFFER AND THE COMMA FLAGS. THE BUFFER  *
      *       ITSELF IS NOT BLANKED: NOBODY READS PAST JB-LEN.        *
      *----------------------------------------------------------------*
       1000-RESET.
           MOVE 0 TO JB-DEPTH
           MOVE 0 TO JB-LEN
           SET WS-ROOM-LEFT TO TRUE
           PERFORM VARYING WS-DEPTH-IDX FROM 1 BY 1
                   UNTIL WS-DEPTH-IDX > 32
               MOVE "N" TO JB-NEED-COMMA(WS-DEPTH-IDX)
           END-PERFORM.

      *----------------------------------------------------------------*
      * 2000  OBJECT OPEN. A MEMBER OF THE PARENT, SO IT GETS A COMMA  *
      *       AND A KEY (IF ANY). THEN WE DESCEND ONE LEVEL.           *
      *----------------------------------------------------------------*
       2000-OBJ-BEGIN.
           PERFORM 8100-MEMBER-START
           MOVE "{" TO WS-FRAG
           MOVE 1 TO WS-FRAG-LEN
           PERFORM 8010-EMIT-FRAG
           PERFORM 8400-PUSH-DEPTH.

      *----------------------------------------------------------------*
      * 2050  OBJECT CLOSE. WE CLIMB BACK UP AND SHUT THE DOOR.        *
      *----------------------------------------------------------------*
       2050-OBJ-END.
           PERFORM 8450-POP-DEPTH
           MOVE "}" TO WS-FRAG
           MOVE 1 TO WS-FRAG-LEN
           PERFORM 8010-EMIT-FRAG.

      *----------------------------------------------------------------*
      * 2100  ARRAY OPEN. SAME AS AN OBJECT, BUT WITH SQUARE BRACKETS  *
      *       AND A BETTER UNION REPRESENTATIVE.                       *
      *----------------------------------------------------------------*
       2100-ARR-BEGIN.
           PERFORM 8100-MEMBER-START
           MOVE "[" TO WS-FRAG
           MOVE 1 TO WS-FRAG-LEN
           PERFORM 8010-EMIT-FRAG
           PERFORM 8400-PUSH-DEPTH.

      *----------------------------------------------------------------*
      * 2150  ARRAY CLOSE.                                             *
      *----------------------------------------------------------------*
       2150-ARR-END.
           PERFORM 8450-POP-DEPTH
           MOVE "]" TO WS-FRAG
           MOVE 1 TO WS-FRAG-LEN
           PERFORM 8010-EMIT-FRAG.

      *----------------------------------------------------------------*
      * 2200  STRING. ESCAPED, QUOTED, AND NOT TRUSTED.                *
      *----------------------------------------------------------------*
       2200-STRING-VALUE.
           PERFORM 8100-MEMBER-START
           MOVE JB-VAL TO WS-SRC
           PERFORM 8150-VAL-LENGTH
           MOVE WS-VAL-LEN-WORK TO WS-SRC-LEN
           PERFORM 8300-EMIT-ESCAPED-SRC.

      *----------------------------------------------------------------*
      * 2300  INTEGER. THE INTEGER PART OF JB-NUM. THE FRACTION IS     *
      *       SILENTLY DROPPED, WHICH IS WHAT "INTEGER" MEANS HERE.    *
      *----------------------------------------------------------------*
       2300-INTEGER-VALUE.
           PERFORM 8100-MEMBER-START
           MOVE JB-NUM TO WS-INT-WORK
           MOVE WS-INT-WORK TO WS-INT-EDIT
           MOVE FUNCTION TRIM(WS-INT-EDIT) TO WS-NUM-TEXT
           MOVE FUNCTION LENGTH(FUNCTION TRIM(WS-INT-EDIT))
               TO WS-NUM-LEN
           PERFORM 8020-EMIT-NUM-TEXT.

      *----------------------------------------------------------------*
      * 2400  NUMBER. EDITED, TRIMMED, THEN THE TRAILING ZEROS ARE     *
      *       STRIPPED OFF THE DECIMAL PART. "10.5000" BECOMES "10.5", *
      *       "7.0000" BECOMES "7", AND THE INTEGER PART IS NEVER      *
      *       TOUCHED BECAUSE THE "." STOPS THE STRIPPING.             *
      *----------------------------------------------------------------*
       2400-NUMBER-VALUE.
           PERFORM 8100-MEMBER-START
           MOVE JB-NUM TO WS-NUM-EDIT
           MOVE FUNCTION TRIM(WS-NUM-EDIT) TO WS-NUM-TEXT
           MOVE FUNCTION LENGTH(FUNCTION TRIM(WS-NUM-EDIT))
               TO WS-NUM-LEN
           PERFORM 2410-STRIP-TRAILING-ZEROS
           PERFORM 8020-EMIT-NUM-TEXT.

      *----------------------------------------------------------------*
      * 2410  STRIP TRAILING DECIMAL ZEROS, THEN A DANGLING ".".       *
      *----------------------------------------------------------------*
       2410-STRIP-TRAILING-ZEROS.
           PERFORM UNTIL WS-NUM-TEXT(WS-NUM-LEN:1) NOT = "0"
               SUBTRACT 1 FROM WS-NUM-LEN
           END-PERFORM
           IF WS-NUM-TEXT(WS-NUM-LEN:1) = "."
               SUBTRACT 1 FROM WS-NUM-LEN
           END-IF.

      *----------------------------------------------------------------*
      * 2500  BOOLEAN. ONE OF TWO LITERALS, NO NEGOTIATION.            *
      *----------------------------------------------------------------*
       2500-BOOLEAN-VALUE.
           PERFORM 8100-MEMBER-START
           IF JB-TRUE
               MOVE "true" TO WS-FRAG
               MOVE 4 TO WS-FRAG-LEN
           ELSE
               MOVE "false" TO WS-FRAG
               MOVE 5 TO WS-FRAG-LEN
           END-IF
           PERFORM 8010-EMIT-FRAG.

      *----------------------------------------------------------------*
      * 2600  NULL. THE NOTHING THAT EVERYBODY AGREES ON.              *
      *----------------------------------------------------------------*
       2600-NULL-VALUE.
           PERFORM 8100-MEMBER-START
           MOVE "null" TO WS-FRAG
           MOVE 4 TO WS-FRAG-LEN
           PERFORM 8010-EMIT-FRAG.

      *----------------------------------------------------------------*
      * 2700  RAW. VERBATIM TEXT, TRUSTED BECAUSE SOMEBODY ELSE        *
      *       CHECKED IT. THIS IS THE SAME TRUST MODEL AS PRODUCTION.  *
      *----------------------------------------------------------------*
       2700-RAW-VALUE.
           PERFORM 8100-MEMBER-START
           MOVE JB-VAL TO WS-SRC
           PERFORM 8150-VAL-LENGTH
           IF WS-VAL-LEN-WORK > 0
               MOVE WS-SRC(1:WS-VAL-LEN-WORK) TO WS-FRAG
               MOVE WS-VAL-LEN-WORK TO WS-FRAG-LEN
               PERFORM 8010-EMIT-FRAG
           END-IF.

      *================================================================*
      * 8xxx  HELPERS. NOBODY CALLS THESE BUT US, AND WE ARE TIRED.    *
      *================================================================*

      *----------------------------------------------------------------*
      * 8010  APPEND WS-FRAG(1:WS-FRAG-LEN) TO JB-DATA. THE POINTER    *
      *       IS THE ONLY THING STANDING BETWEEN US AND A BUFFER       *
      *       OVERRUN, AND IT IS DOING ITS BEST.                       *
      *----------------------------------------------------------------*
       8010-EMIT-FRAG.
           IF WS-FRAG-LEN > 0 AND WS-ROOM-LEFT
               COMPUTE WS-PTR = JB-LEN + 1
               STRING WS-FRAG(1:WS-FRAG-LEN) DELIMITED BY SIZE
                   INTO JB-DATA WITH POINTER WS-PTR
                   ON OVERFLOW SET WS-OVERFLOWED TO TRUE
               END-STRING
               COMPUTE JB-LEN = WS-PTR - 1
           END-IF.

      *----------------------------------------------------------------*
      * 8020  EMIT THE TEXT IN WS-NUM-TEXT(1:WS-NUM-LEN).              *
      *----------------------------------------------------------------*
       8020-EMIT-NUM-TEXT.
           MOVE WS-NUM-TEXT(1:WS-NUM-LEN) TO WS-FRAG
           MOVE WS-NUM-LEN TO WS-FRAG-LEN
           PERFORM 8010-EMIT-FRAG.

      *----------------------------------------------------------------*
      * 8100  MEMBER START. COMMA IF NOT THE FIRST, THEN THE KEY IF    *
      *       ONE WAS GIVEN. MARKS THE CURRENT LEVEL AS "NOT FIRST".   *
      *----------------------------------------------------------------*
       8100-MEMBER-START.
           COMPUTE WS-DEPTH-IDX = JB-DEPTH + 1
           IF JB-NEED-COMMA(WS-DEPTH-IDX) = "Y"
               MOVE "," TO WS-FRAG
               MOVE 1 TO WS-FRAG-LEN
               PERFORM 8010-EMIT-FRAG
           END-IF
           MOVE "Y" TO JB-NEED-COMMA(WS-DEPTH-IDX)
           IF JB-KEY NOT = SPACES
               MOVE JB-KEY TO WS-SRC
               MOVE FUNCTION LENGTH(FUNCTION TRIM(JB-KEY TRAILING))
                   TO WS-SRC-LEN
               PERFORM 8300-EMIT-ESCAPED-SRC
               MOVE ":" TO WS-FRAG
               MOVE 1 TO WS-FRAG-LEN
               PERFORM 8010-EMIT-FRAG
           END-IF.

      *----------------------------------------------------------------*
      * 8150  WORK OUT THE LENGTH OF JB-VAL. IF THE CALLER GAVE A      *
      *       LENGTH WE BELIEVE IT (CAPPED AT THE FIELD SIZE). IF NOT  *
      *       WE TRIM TRAILING SPACES, WHICH IS WHAT THE COPYBOOK      *
      *       PROMISES AND WHAT THE CALLERS ALWAYS FORGET.             *
      *----------------------------------------------------------------*
       8150-VAL-LENGTH.
           EVALUATE TRUE
               WHEN JB-VAL-LEN > 0
                   MOVE JB-VAL-LEN TO WS-VAL-LEN-WORK
               WHEN JB-VAL = SPACES
                   MOVE 0 TO WS-VAL-LEN-WORK
               WHEN OTHER
                   MOVE FUNCTION LENGTH(FUNCTION TRIM(JB-VAL TRAILING))
                       TO WS-VAL-LEN-WORK
           END-EVALUATE
           IF WS-VAL-LEN-WORK > 2048
               MOVE 2048 TO WS-VAL-LEN-WORK
           END-IF.

      *----------------------------------------------------------------*
      * 8300  EMIT WS-SRC(1:WS-SRC-LEN) AS A QUOTED, ESCAPED JSON      *
      *       STRING. ONE CHARACTER AT A TIME, LIKE A PROPER MAINFRAME *
      *       PROGRAM WOULD. THE INPUT IS NOT ASSUMED TO BE UTF-8;     *
      *       BYTES ABOVE 127 PASS THROUGH UNTOUCHED.                  *
      *----------------------------------------------------------------*
       8300-EMIT-ESCAPED-SRC.
           MOVE '"' TO WS-FRAG
           MOVE 1 TO WS-FRAG-LEN
           PERFORM 8010-EMIT-FRAG
           PERFORM VARYING WS-CHAR-POS FROM 1 BY 1
                   UNTIL WS-CHAR-POS > WS-SRC-LEN
               MOVE WS-SRC(WS-CHAR-POS:1) TO WS-ONE-CHAR
               PERFORM 8310-ESCAPE-ONE-CHAR
               MOVE WS-ESC(1:WS-ESC-LEN) TO WS-FRAG
               MOVE WS-ESC-LEN TO WS-FRAG-LEN
               PERFORM 8010-EMIT-FRAG
           END-PERFORM
           MOVE '"' TO WS-FRAG
           MOVE 1 TO WS-FRAG-LEN
           PERFORM 8010-EMIT-FRAG.

      *----------------------------------------------------------------*
      * 8310  ESCAPE WS-ONE-CHAR INTO WS-ESC. SIX CASES, ONE OF WHICH  *
      *       IS "DO NOTHING", WHICH IS THE ONE THAT PAYS THE RENT.    *
      *----------------------------------------------------------------*
       8310-ESCAPE-ONE-CHAR.
           MOVE SPACES TO WS-ESC
           MOVE 1 TO WS-ESC-LEN
           MOVE WS-ONE-CHAR TO WS-ESC(1:1)
           COMPUTE WS-CHAR-CODE = FUNCTION ORD(WS-ONE-CHAR) - 1
           EVALUATE TRUE
               WHEN WS-ONE-CHAR = '"'
                   MOVE '\"' TO WS-ESC
                   MOVE 2 TO WS-ESC-LEN
               WHEN WS-ONE-CHAR = "\"
                   MOVE "\\" TO WS-ESC
                   MOVE 2 TO WS-ESC-LEN
               WHEN WS-CHAR-CODE = 10
                   MOVE "\n" TO WS-ESC
                   MOVE 2 TO WS-ESC-LEN
               WHEN WS-CHAR-CODE = 13
                   MOVE "\r" TO WS-ESC
                   MOVE 2 TO WS-ESC-LEN
               WHEN WS-CHAR-CODE = 9
                   MOVE "\t" TO WS-ESC
                   MOVE 2 TO WS-ESC-LEN
               WHEN WS-CHAR-CODE = 8
                   MOVE "\b" TO WS-ESC
                   MOVE 2 TO WS-ESC-LEN
               WHEN WS-CHAR-CODE = 12
                   MOVE "\f" TO WS-ESC
                   MOVE 2 TO WS-ESC-LEN
               WHEN WS-CHAR-CODE < 32
                   COMPUTE WS-HI = WS-CHAR-CODE / 16
                   COMPUTE WS-LO = FUNCTION MOD(WS-CHAR-CODE, 16)
                   STRING "\u00" WS-HEX-DIGITS(WS-HI + 1:1)
                       WS-HEX-DIGITS(WS-LO + 1:1)
                       DELIMITED BY SIZE INTO WS-ESC
                   END-STRING
                   MOVE 6 TO WS-ESC-LEN
               WHEN OTHER
                   CONTINUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 8400  DESCEND ONE LEVEL. CAPPED AT 31, BECAUSE THE TABLE IS 32 *
      *       ENTRIES AND WE ARE NOT ASKING FOR A BIGGER ONE.          *
      *----------------------------------------------------------------*
       8400-PUSH-DEPTH.
           IF JB-DEPTH < 31
               ADD 1 TO JB-DEPTH
               COMPUTE WS-DEPTH-IDX = JB-DEPTH + 1
               MOVE "N" TO JB-NEED-COMMA(WS-DEPTH-IDX)
           END-IF.

      *----------------------------------------------------------------*
      * 8450  CLIMB ONE LEVEL. NOTHING HAPPENS AT THE ROOT, WHICH IS   *
      *       THE SAME AS MOST OF OUR OTHER MANAGEMENT CHAINS.         *
      *----------------------------------------------------------------*
       8450-POP-DEPTH.
           IF JB-DEPTH > 0
               SUBTRACT 1 FROM JB-DEPTH
           END-IF.

       END PROGRAM JSON-WRITER.

      *================================================================*
      * JSON-RESPOND  -  MOVE THE FINISHED BUFFER INTO THE RESPONSE.   *
      * MIRRORS:  JSONResponse(content=...). STATUS IS NOT OUR BUSINESS*
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. JSON-RESPOND.
       AUTHOR. FASTCOBOL FRAMEWORK GROUP.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       LINKAGE SECTION.
       COPY JSONBUF.
       COPY HTTPRESP.
      *
       PROCEDURE DIVISION USING JSON-BUFFER HTTP-RESPONSE.
      *----------------------------------------------------------------*
      * 0000  COPY BODY, SET LENGTH, SET CONTENT TYPE. THAT IS ALL.    *
      *       THE STATUS CODE BELONGS TO WHOEVER CALLED US.            *
      *----------------------------------------------------------------*
       0000-MAIN.
           IF JB-LEN > 0
               MOVE JB-DATA(1:JB-LEN) TO RESP-BODY
           ELSE
               MOVE SPACES TO RESP-BODY
           END-IF
           MOVE JB-LEN TO RESP-BODY-LEN
           MOVE "application/json" TO RESP-CONTENT-TYPE
           GOBACK.

       END PROGRAM JSON-RESPOND.

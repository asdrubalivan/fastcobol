       IDENTIFICATION DIVISION.
       PROGRAM-ID. HTTP-PARSE.
       AUTHOR. THE FASTCOBOL WORKING GROUP.
       DATE-WRITTEN. 2026-12-04.
      *================================================================*
      * HTTP-PARSE  -  REQUEST LINE, HEADERS AND BODY                  *
      * EQUIVALENT OF: starlette.requests.Request (the parts of it     *
      * that a clerk could read in one afternoon).                     *
      * THIS SOURCE FILE ALSO HOUSES QUERY-PARSE AND PCT-DECODE. THE   *
      * SPEC ASKED FOR TWO PROGRAMS AND THE PROJECT LEAD ASKED FOR     *
      * ONE SOURCE FILE. THE THIRD PROGRAM IS THE COMPROMISE.          *
      *================================================================*
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-CONSTANTS.
           05  WS-CRLF             PIC XX VALUE X"0D0A".

       01  WS-SCAN-WORK.
           05  WS-SCAN-FROM        PIC 9(5) COMP.
           05  WS-SCAN             PIC 9(5) COMP.
           05  WS-CRLF-POS         PIC 9(5) COMP.
           05  WS-RL-END           PIC 9(5) COMP.
           05  WS-CURSOR           PIC 9(5) COMP.
           05  WS-LINE-LEN         PIC 9(5) COMP.
           05  WS-COLON-POS        PIC 9(5) COMP.
           05  WS-BODY-START       PIC 9(5) COMP.
           05  WS-BODY-AVAIL       PIC 9(5) COMP.
           05  WS-BODY-COUNT       PIC 9(5) COMP.
           05  WS-CL-NUM           PIC 9(9) COMP.
           05  WS-TGT-LEN          PIC 9(4) COMP.
           05  WS-QMARK-POS        PIC 9(4) COMP.
           05  WS-PATH-LEN         PIC 9(4) COMP.
           05  WS-QUERY-LEN        PIC 9(4) COMP.

       01  WS-TEXT-WORK.
           05  WS-METHOD-TXT       PIC X(8).
           05  WS-TARGET           PIC X(512).
           05  WS-VERSION-TXT      PIC X(8).
           05  WS-LINE             PIC X(512).
           05  WS-CL-TEXT          PIC X(32).

       01  WS-HEADER-STATE.
           05  WS-HDR-FLAG         PIC X VALUE "M".
               88  HDR-MORE            VALUE "M".
               88  HDR-END             VALUE "E".

       01  WS-PD-IN                PIC X(512).
       01  WS-PD-IN-LEN            PIC 9(4) COMP.
       01  WS-PD-OUT               PIC X(512).
       01  WS-PD-OUT-LEN           PIC 9(4) COMP.
       01  WS-PD-PLUS              PIC X VALUE "N".
           88  PD-PLUS-IS-SPACE        VALUE "Y".
           88  PD-PLUS-IS-LITERAL      VALUE "N".

       LINKAGE SECTION.
       01  LS-RAW-BUFFER           PIC X(16384).
       01  LS-RAW-LEN              PIC 9(5) COMP.
           COPY HTTPREQ.

       PROCEDURE DIVISION USING LS-RAW-BUFFER LS-RAW-LEN HTTP-REQUEST.
      *----------------------------------------------------------------*
       0000-MAIN.
      *    THE CLERK CLEARS THE FORM BEFORE FILLING IT IN. ALWAYS.
           INITIALIZE HTTP-REQUEST
           IF LS-RAW-LEN > 0
               PERFORM 1000-PARSE-REQUEST-LINE
               PERFORM 2000-PARSE-HEADERS
               PERFORM 3000-PARSE-BODY
           END-IF
           GOBACK.

      *----------------------------------------------------------------*
       1000-PARSE-REQUEST-LINE.
      *    METHOD, TARGET AND VERSION, SEPARATED BY SPACES, AS GOD
      *    AND THE RFC INTENDED.
           MOVE 1 TO WS-SCAN-FROM
           PERFORM 9000-FIND-CRLF
           MOVE WS-CRLF-POS TO WS-RL-END
           IF WS-CRLF-POS = 0
               MOVE LS-RAW-LEN TO WS-LINE-LEN
           ELSE
               COMPUTE WS-LINE-LEN = WS-CRLF-POS - 1
           END-IF
           MOVE SPACES TO WS-METHOD-TXT
           MOVE SPACES TO WS-TARGET
           MOVE SPACES TO WS-VERSION-TXT
           IF WS-LINE-LEN > 0
               UNSTRING LS-RAW-BUFFER(1:WS-LINE-LEN)
                   DELIMITED BY ALL SPACE
                   INTO WS-METHOD-TXT WS-TARGET WS-VERSION-TXT
               END-UNSTRING
           END-IF
           MOVE WS-METHOD-TXT TO REQ-METHOD
           MOVE WS-VERSION-TXT TO REQ-VERSION
           PERFORM 1100-SPLIT-TARGET
           .

       1100-SPLIT-TARGET.
      *    EVERYTHING BEFORE THE QUESTION MARK IS THE PATH. EVERYTHING
      *    AFTER IT IS THE QUERY, WHICH IS QUERY-PARSE'S PROBLEM NOW.
           MOVE 0 TO WS-TGT-LEN
           MOVE 0 TO WS-QMARK-POS
           IF WS-TARGET NOT = SPACES
               COMPUTE WS-TGT-LEN =
                   FUNCTION LENGTH(FUNCTION TRIM(WS-TARGET TRAILING))
           END-IF
           IF WS-TGT-LEN > 0
               INSPECT WS-TARGET(1:WS-TGT-LEN) TALLYING WS-QMARK-POS
                   FOR CHARACTERS BEFORE INITIAL "?"
           END-IF
           IF WS-QMARK-POS < WS-TGT-LEN
               MOVE WS-QMARK-POS TO WS-PATH-LEN
               COMPUTE WS-QUERY-LEN = WS-TGT-LEN - WS-QMARK-POS - 1
           ELSE
               MOVE WS-TGT-LEN TO WS-PATH-LEN
               MOVE 0 TO WS-QUERY-LEN
           END-IF
           MOVE SPACES TO WS-PD-IN
           IF WS-PATH-LEN > 0
               MOVE WS-TARGET(1:WS-PATH-LEN) TO WS-PD-IN
           END-IF
           MOVE WS-PATH-LEN TO WS-PD-IN-LEN
      *    THE PATH KEEPS ITS PLUS SIGNS. ONLY QUERY STRINGS ARE
      *    TREATED AS HTML FORM DATA.
           SET PD-PLUS-IS-LITERAL TO TRUE
           CALL "PCT-DECODE" USING WS-PD-IN WS-PD-IN-LEN WS-PD-OUT
               WS-PD-OUT-LEN WS-PD-PLUS
           END-CALL
           MOVE SPACES TO REQ-PATH
           MOVE WS-PD-OUT TO REQ-PATH
           IF WS-PD-OUT-LEN > 256
               MOVE 256 TO REQ-PATH-LEN
           ELSE
               MOVE WS-PD-OUT-LEN TO REQ-PATH-LEN
           END-IF
           MOVE SPACES TO REQ-QUERY
           MOVE 0 TO REQ-QUERY-LEN
           IF WS-QUERY-LEN > 0
               MOVE WS-TARGET(WS-PATH-LEN + 2:WS-QUERY-LEN) TO REQ-QUERY
               MOVE WS-QUERY-LEN TO REQ-QUERY-LEN
           END-IF
           .

      *----------------------------------------------------------------*
       2000-PARSE-HEADERS.
      *    HEADERS ARE LINES, LINES ARE CRLF-TERMINATED, AND THE FIRST
      *    EMPTY LINE MEANS THE PAPERWORK IS OVER.
           IF WS-RL-END = 0
               COMPUTE WS-CURSOR = LS-RAW-LEN + 1
           ELSE
               COMPUTE WS-CURSOR = WS-RL-END + 2
           END-IF
           SET HDR-MORE TO TRUE
           PERFORM 2100-PARSE-ONE-HEADER UNTIL HDR-END
           .

       2100-PARSE-ONE-HEADER.
           MOVE WS-CURSOR TO WS-SCAN-FROM
           PERFORM 9000-FIND-CRLF
           EVALUATE TRUE
               WHEN WS-CRLF-POS = 0
                   COMPUTE WS-BODY-START = LS-RAW-LEN + 1
                   SET HDR-END TO TRUE
               WHEN WS-CRLF-POS = WS-CURSOR
                   COMPUTE WS-BODY-START = WS-CURSOR + 2
                   SET HDR-END TO TRUE
               WHEN OTHER
                   COMPUTE WS-LINE-LEN = WS-CRLF-POS - WS-CURSOR
                   PERFORM 2200-STORE-HEADER
                   COMPUTE WS-CURSOR = WS-CRLF-POS + 2
           END-EVALUATE
           .

       2200-STORE-HEADER.
      *    NAME IS LOWER-CASED, VALUE LOSES ITS LEADING SPACES. THIRTY
      *    TWO HEADERS IS THE LIMIT. ANYTHING MORE IS SOMEBODY ELSE'S
      *    PROBLEM, AND IS SILENTLY FILED IN THE WASTEBASKET.
           IF WS-LINE-LEN > 512
               MOVE 512 TO WS-LINE-LEN
           END-IF
           MOVE SPACES TO WS-LINE
           MOVE LS-RAW-BUFFER(WS-CURSOR:WS-LINE-LEN) TO WS-LINE
           MOVE 0 TO WS-COLON-POS
           INSPECT WS-LINE(1:WS-LINE-LEN) TALLYING WS-COLON-POS
               FOR CHARACTERS BEFORE INITIAL ":"
           IF WS-COLON-POS > 0 AND WS-COLON-POS < WS-LINE-LEN
               AND REQ-HEADER-COUNT < 32
               ADD 1 TO REQ-HEADER-COUNT
               SET REQ-HDR-IDX TO REQ-HEADER-COUNT
               MOVE FUNCTION LOWER-CASE(
                   FUNCTION TRIM(WS-LINE(1:WS-COLON-POS)))
                   TO REQ-HDR-NAME(REQ-HDR-IDX)
               IF WS-COLON-POS + 2 <= WS-LINE-LEN
                   MOVE FUNCTION TRIM(
                       WS-LINE(WS-COLON-POS + 2:
                           WS-LINE-LEN - WS-COLON-POS - 1)
                       LEADING)
                       TO REQ-HDR-VALUE(REQ-HDR-IDX)
               END-IF
           END-IF
           .

      *----------------------------------------------------------------*
       3000-PARSE-BODY.
      *    THE BODY IS WHATEVER CONTENT-LENGTH SAYS, BOUNDED BY WHAT
      *    WE ACTUALLY HAVE AND BY THE 8192 BYTE FORM ON THE DESK.
           IF WS-BODY-START <= LS-RAW-LEN
               COMPUTE WS-BODY-AVAIL = LS-RAW-LEN - WS-BODY-START + 1
           ELSE
               MOVE 0 TO WS-BODY-AVAIL
           END-IF
           PERFORM 3100-FIND-CONTENT-LENGTH
           MOVE WS-BODY-AVAIL TO WS-BODY-COUNT
           IF WS-CL-NUM < WS-BODY-COUNT
               MOVE WS-CL-NUM TO WS-BODY-COUNT
           END-IF
           IF WS-BODY-COUNT > 8192
               MOVE 8192 TO WS-BODY-COUNT
           END-IF
           MOVE WS-BODY-COUNT TO REQ-BODY-LEN
           MOVE SPACES TO REQ-BODY
           IF WS-BODY-COUNT > 0
               MOVE LS-RAW-BUFFER(WS-BODY-START:WS-BODY-COUNT)
                   TO REQ-BODY
           END-IF
           .

       3100-FIND-CONTENT-LENGTH.
           MOVE 0 TO WS-CL-NUM
           SET REQ-HDR-IDX TO 1
           SEARCH REQ-HEADER
               AT END
                   CONTINUE
               WHEN REQ-HDR-NAME(REQ-HDR-IDX) = "content-length"
                   PERFORM 3110-CONVERT-CONTENT-LENGTH
           END-SEARCH
           .

       3110-CONVERT-CONTENT-LENGTH.
           MOVE FUNCTION TRIM(REQ-HDR-VALUE(REQ-HDR-IDX)) TO WS-CL-TEXT
           IF WS-CL-TEXT(1:1) IS NUMERIC
               IF FUNCTION TEST-NUMVAL(WS-CL-TEXT) = 0
                   COMPUTE WS-CL-NUM = FUNCTION NUMVAL(WS-CL-TEXT)
               END-IF
           END-IF
           .

      *----------------------------------------------------------------*
       9000-FIND-CRLF.
      *    LOOK FOR THE NEXT CRLF FROM WS-SCAN-FROM. ZERO MEANS NOT
      *    FOUND, WHICH IS A FORM THAT WAS NEVER FINISHED.
           MOVE 0 TO WS-CRLF-POS
           PERFORM VARYING WS-SCAN FROM WS-SCAN-FROM BY 1
               UNTIL WS-SCAN >= LS-RAW-LEN OR WS-CRLF-POS > 0
               IF LS-RAW-BUFFER(WS-SCAN:2) = WS-CRLF
                   MOVE WS-SCAN TO WS-CRLF-POS
               END-IF
           END-PERFORM
           .

       END PROGRAM HTTP-PARSE.

      *================================================================*
      * QUERY-PARSE  -  QUERY STRING PARAMETERS                        *
      * EQUIVALENT OF: starlette.datastructures.QueryParams            *
      * SPLITS ON AMPERSAND, THEN ON EQUALS. PLUS SIGNS BECOME SPACES. *
      * APPENDS TO QP-ENTRY. THE CALLER IS RESPONSIBLE FOR QP-COUNT    *
      * BEING ZERO BEFORE THE FIRST CALL. NOBODY IS RESPONSIBLE FOR    *
      * FIXING IT IF IT ISN'T.                                         *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. QUERY-PARSE.
       AUTHOR. THE FASTCOBOL WORKING GROUP.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-SEG-WORK.
           05  WS-SCAN             PIC 9(4) COMP.
           05  WS-EQ-SCAN          PIC 9(4) COMP.
           05  WS-SEG-START        PIC 9(4) COMP.
           05  WS-SEG-END          PIC 9(4) COMP.
           05  WS-EQ-POS           PIC 9(4) COMP.
           05  WS-NAME-LEN         PIC 9(4) COMP.
           05  WS-VALUE-LEN        PIC 9(4) COMP.

       01  WS-PD-IN                PIC X(512).
       01  WS-PD-IN-LEN            PIC 9(4) COMP.
       01  WS-PD-OUT               PIC X(512).
       01  WS-PD-OUT-LEN           PIC 9(4) COMP.
       01  WS-PD-PLUS              PIC X VALUE "Y".
           88  PD-PLUS-IS-SPACE        VALUE "Y".

       01  WS-NAME-DEC             PIC X(512).
       01  WS-VALUE-DEC            PIC X(512).

       LINKAGE SECTION.
           COPY HTTPREQ.
           COPY REQPARAM.

       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS.
      *----------------------------------------------------------------*
       0000-MAIN.
      *    WALK THE QUERY ONE BYTE AT A TIME, LIKE A CLERK WITH A RULER
      *    AND NO PATIENCE FOR SHORTCUTS.
           IF REQ-QUERY-LEN > 0
               MOVE 1 TO WS-SEG-START
               PERFORM VARYING WS-SCAN FROM 1 BY 1
                   UNTIL WS-SCAN > REQ-QUERY-LEN
                   IF REQ-QUERY(WS-SCAN:1) = "&"
                       COMPUTE WS-SEG-END = WS-SCAN - 1
                       PERFORM 2000-STORE-SEGMENT
                       COMPUTE WS-SEG-START = WS-SCAN + 1
                   END-IF
               END-PERFORM
               MOVE REQ-QUERY-LEN TO WS-SEG-END
               PERFORM 2000-STORE-SEGMENT
           END-IF
           GOBACK.

      *----------------------------------------------------------------*
       2000-STORE-SEGMENT.
      *    ONE NAME=VALUE PAIR. A PAIR WITHOUT AN EQUALS SIGN IS A NAME
      *    WITH AN EMPTY VALUE, WHICH IS HOW THE WEB HAS ALWAYS BEEN.
           IF WS-SEG-END >= WS-SEG-START AND QP-COUNT < 16
               PERFORM 2100-FIND-EQUALS
               IF WS-EQ-POS = 0
                   COMPUTE WS-NAME-LEN = WS-SEG-END - WS-SEG-START + 1
                   MOVE 0 TO WS-VALUE-LEN
               ELSE
                   COMPUTE WS-NAME-LEN = WS-EQ-POS - WS-SEG-START
                   COMPUTE WS-VALUE-LEN = WS-SEG-END - WS-EQ-POS
               END-IF
               PERFORM 2200-DECODE-NAME
               PERFORM 2300-DECODE-VALUE
               IF WS-NAME-DEC NOT = SPACES
                   ADD 1 TO QP-COUNT
                   SET QP-IDX TO QP-COUNT
                   MOVE WS-NAME-DEC TO QP-NAME(QP-IDX)
                   MOVE WS-VALUE-DEC TO QP-VALUE(QP-IDX)
               END-IF
           END-IF
           .

       2100-FIND-EQUALS.
           MOVE 0 TO WS-EQ-POS
           PERFORM VARYING WS-EQ-SCAN FROM WS-SEG-START BY 1
               UNTIL WS-EQ-SCAN > WS-SEG-END OR WS-EQ-POS > 0
               IF REQ-QUERY(WS-EQ-SCAN:1) = "="
                   MOVE WS-EQ-SCAN TO WS-EQ-POS
               END-IF
           END-PERFORM
           .

       2200-DECODE-NAME.
           MOVE SPACES TO WS-PD-IN
           MOVE WS-NAME-LEN TO WS-PD-IN-LEN
           IF WS-NAME-LEN > 0
               MOVE REQ-QUERY(WS-SEG-START:WS-NAME-LEN) TO WS-PD-IN
           END-IF
           SET PD-PLUS-IS-SPACE TO TRUE
           CALL "PCT-DECODE" USING WS-PD-IN WS-PD-IN-LEN WS-PD-OUT
               WS-PD-OUT-LEN WS-PD-PLUS
           END-CALL
           MOVE WS-PD-OUT TO WS-NAME-DEC
           .

       2300-DECODE-VALUE.
           MOVE SPACES TO WS-PD-IN
           MOVE WS-VALUE-LEN TO WS-PD-IN-LEN
           IF WS-VALUE-LEN > 0
               MOVE REQ-QUERY(WS-EQ-POS + 1:WS-VALUE-LEN) TO WS-PD-IN
           END-IF
           SET PD-PLUS-IS-SPACE TO TRUE
           CALL "PCT-DECODE" USING WS-PD-IN WS-PD-IN-LEN WS-PD-OUT
               WS-PD-OUT-LEN WS-PD-PLUS
           END-CALL
           MOVE WS-PD-OUT TO WS-VALUE-DEC
           .

       END PROGRAM QUERY-PARSE.

      *================================================================*
      * PCT-DECODE  -  PERCENT-ESCAPE DECODER (RFC 3986 SECTION 2.1)   *
      * EQUIVALENT OF: urllib.parse.unquote, in a form a clerk can     *
      * follow with a pencil. %XX BECOMES ONE BYTE. A MALFORMED ESCAPE *
      * IS COPIED THROUGH UNTOUCHED, SO THE CLIENT CAN SEE WHAT WENT   *
      * WRONG IN THE 422 MESSAGE.                                      *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. PCT-DECODE.
       AUTHOR. THE FASTCOBOL WORKING GROUP.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-DEC-WORK.
           05  WS-IN-POS           PIC 9(4) COMP.
           05  WS-OUT-POS          PIC 9(4) COMP.
           05  WS-STEP             PIC 9(4) COMP.
           05  WS-HEX-HI           PIC 9(3) COMP.
           05  WS-HEX-LO           PIC 9(3) COMP.
           05  WS-HEX-DIGIT        PIC 9(3) COMP.
           05  WS-BYTE-VAL         PIC 9(3) COMP.

       01  WS-CH                   PIC X.
       01  WS-OUT-CH               PIC X.
       01  WS-HEX-CH               PIC X.

       01  WS-HEX-STATE            PIC X VALUE "Y".
           88  HEX-OK                  VALUE "Y".
           88  HEX-BAD                 VALUE "N".

       LINKAGE SECTION.
       01  LS-PD-IN                PIC X(512).
       01  LS-PD-IN-LEN            PIC 9(4) COMP.
       01  LS-PD-OUT               PIC X(512).
       01  LS-PD-OUT-LEN           PIC 9(4) COMP.
       01  LS-PD-PLUS              PIC X.
           88  LS-PD-PLUS-IS-SPACE     VALUE "Y".

       PROCEDURE DIVISION USING LS-PD-IN LS-PD-IN-LEN LS-PD-OUT
           LS-PD-OUT-LEN LS-PD-PLUS.
      *----------------------------------------------------------------*
       0000-MAIN.
           MOVE SPACES TO LS-PD-OUT
           MOVE 0 TO WS-OUT-POS
           MOVE 1 TO WS-IN-POS
           PERFORM 1000-DECODE-ONE-BYTE UNTIL WS-IN-POS > LS-PD-IN-LEN
           MOVE WS-OUT-POS TO LS-PD-OUT-LEN
           GOBACK.

       1000-DECODE-ONE-BYTE.
           MOVE LS-PD-IN(WS-IN-POS:1) TO WS-CH
           MOVE WS-CH TO WS-OUT-CH
           MOVE 1 TO WS-STEP
           EVALUATE TRUE
               WHEN WS-CH = "%"
                   PERFORM 1100-DECODE-ESCAPE
               WHEN WS-CH = "+" AND LS-PD-PLUS-IS-SPACE
                   MOVE SPACE TO WS-OUT-CH
           END-EVALUATE
           ADD 1 TO WS-OUT-POS
           MOVE WS-OUT-CH TO LS-PD-OUT(WS-OUT-POS:1)
           ADD WS-STEP TO WS-IN-POS
           .

       1100-DECODE-ESCAPE.
           IF WS-IN-POS + 2 <= LS-PD-IN-LEN
               SET HEX-OK TO TRUE
               MOVE LS-PD-IN(WS-IN-POS + 1:1) TO WS-HEX-CH
               PERFORM 1200-HEX-DIGIT-VALUE
               MOVE WS-HEX-DIGIT TO WS-HEX-HI
               MOVE LS-PD-IN(WS-IN-POS + 2:1) TO WS-HEX-CH
               PERFORM 1200-HEX-DIGIT-VALUE
               MOVE WS-HEX-DIGIT TO WS-HEX-LO
               IF HEX-OK
                   COMPUTE WS-BYTE-VAL = WS-HEX-HI * 16 + WS-HEX-LO
                   MOVE FUNCTION CHAR(WS-BYTE-VAL + 1) TO WS-OUT-CH
                   MOVE 3 TO WS-STEP
               END-IF
           END-IF
           .

       1200-HEX-DIGIT-VALUE.
      *    HEX DIGITS ARE 0-9, A-F, AND A-F AGAIN IN LOWER CASE FOR
      *    THE BENEFIT OF THE ONE CLIENT THAT USES THEM.
           MOVE 0 TO WS-HEX-DIGIT
           EVALUATE TRUE
               WHEN WS-HEX-CH >= "0" AND WS-HEX-CH <= "9"
                   COMPUTE WS-HEX-DIGIT =
                       FUNCTION ORD(WS-HEX-CH) - FUNCTION ORD("0")
               WHEN WS-HEX-CH >= "A" AND WS-HEX-CH <= "F"
                   COMPUTE WS-HEX-DIGIT =
                       FUNCTION ORD(WS-HEX-CH) - FUNCTION ORD("A") + 10
               WHEN WS-HEX-CH >= "a" AND WS-HEX-CH <= "f"
                   COMPUTE WS-HEX-DIGIT =
                       FUNCTION ORD(WS-HEX-CH) - FUNCTION ORD("a") + 10
               WHEN OTHER
                   SET HEX-BAD TO TRUE
           END-EVALUATE
           .

       END PROGRAM PCT-DECODE.

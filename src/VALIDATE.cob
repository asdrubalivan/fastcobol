      *================================================================*
      * VALIDATE  -  BODY-VALIDATE AND VALIDATION-RESPONSE             *
      * MIRRORS:  pydantic model validation (flat objects only) and    *
      *           fastapi's RequestValidationError -> 422 handler.     *
      * THE PARSER IS A HAND-ROLLED STATE MACHINE. EVERY STATE HAS A   *
      * CONDITION NAME, A PARAGRAPH, AND A DEEP MISTRUST OF WHATEVER   *
      * THE CLIENT SENT. NESTED OBJECTS ARE SKIPPED, NOT UNDERSTOOD.   *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. BODY-VALIDATE.
       AUTHOR. FASTCOBOL FRAMEWORK GROUP.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-BODY                 PIC X(8192).
       01  WS-BODY-LEN             PIC 9(5) COMP.
       01  WS-POS                  PIC 9(5) COMP.
       01  WS-CUR-CHAR             PIC X.
           88  CH-IS-WS                VALUE SPACE X"0A" X"0D" X"09".
           88  CH-IS-QUOTE             VALUE '"'.
           88  CH-IS-ESCAPE            VALUE "\".
           88  CH-IS-OPENER            VALUE "{" "[".
           88  CH-IS-CLOSER            VALUE "}" "]".
           88  CH-IS-MINUS             VALUE "-".
           88  CH-IS-LIT-START         VALUE "t" "f" "n".
           88  CH-IS-LETTER            VALUE "a" THRU "z".
           88  CH-IS-NUM-CHAR          VALUE "0" THRU "9" "." "e" "E"
                                             "+" "-".
       01  WS-APPEND-CH            PIC X.
       01  WS-PSTATE               PIC X(2) VALUE "00".
           88  ST-START                VALUE "00".
           88  ST-KEY-FIRST            VALUE "01".
           88  ST-KEY-NEXT             VALUE "02".
           88  ST-IN-KEY               VALUE "03".
           88  ST-EXPECT-COLON         VALUE "04".
           88  ST-EXPECT-VALUE         VALUE "05".
           88  ST-IN-STRING            VALUE "06".
           88  ST-IN-NUMBER            VALUE "07".
           88  ST-IN-LITERAL           VALUE "08".
           88  ST-SKIP-NESTED          VALUE "09".
           88  ST-AFTER-VALUE          VALUE "10".
           88  ST-DONE                 VALUE "11".
           88  ST-ESCAPE               VALUE "12".
           88  ST-UNICODE              VALUE "13".
           88  ST-ERROR                VALUE "99".
       01  WS-RET-STATE            PIC X(2) VALUE "00".
       01  WS-REREAD               PIC X VALUE "N".
           88  REREAD-NEEDED           VALUE "Y".
           88  REREAD-NOT-NEEDED       VALUE "N".
       01  WS-TOKEN                PIC X(512).
       01  WS-TOKEN-LEN            PIC 9(4) COMP.
       01  WS-KEY-NAME             PIC X(32).
       01  WS-CAND-VALUE           PIC X(512).
       01  WS-CAND-TYPE            PIC X(8).
       01  WS-NEST-START           PIC 9(5) COMP.
       01  WS-NEST-LEN             PIC 9(5) COMP.
       01  WS-NEST-DEPTH           PIC 9(3) COMP.
       01  WS-NEST-QUOTE           PIC X VALUE "N".
           88  NEST-IN-QUOTE           VALUE "Y".
           88  NEST-OUT-QUOTE          VALUE "N".
       01  WS-NEST-ESC             PIC X VALUE "N".
           88  NEST-ESC-PENDING        VALUE "Y".
           88  NEST-NO-ESC             VALUE "N".
       01  WS-HEX-COUNT            PIC 9 COMP.
       01  WS-HEX-VALUE            PIC 9(5) COMP.
       01  WS-HEX-VAL              PIC 9(2) COMP.
       01  WS-HEX-I                PIC 9(2) COMP.
       01  WS-HEX-DIGITS           PIC X(16) VALUE "0123456789abcdef".
       01  WS-LOWER-CH             PIC X.
       01  WS-CHK-CH               PIC X.
           88  CHK-IS-MINUS            VALUE "-".
           88  CHK-IS-DOT              VALUE ".".
           88  CHK-IS-DIGIT            VALUE "0" THRU "9".
       01  WS-CHK-I                PIC 9(5) COMP.
       01  WS-DOT-COUNT            PIC 9(3) COMP.
       01  WS-DIGIT-COUNT          PIC 9(3) COMP.
       01  WS-NUM-POS              PIC 9(4) COMP.
       01  WS-NUM-KIND             PIC X VALUE "I".
           88  WANT-INTEGER            VALUE "I".
           88  WANT-DECIMAL            VALUE "D".
       01  WS-TEXT-BAD             PIC X VALUE "N".
           88  TEXT-HAS-BAD            VALUE "Y".
           88  TEXT-CLEAN              VALUE "N".
       01  WS-TEXT-OK              PIC X VALUE "N".
           88  TEXT-IS-OK              VALUE "Y".
           88  TEXT-NOT-OK             VALUE "N".
       01  WS-SRC-TEXT             PIC X(512).
       01  WS-VLEN                 PIC 9(4) COMP.
       01  WS-ERR-POS              PIC 9(5) COMP.
       01  WS-ERR-EDIT             PIC Z(4)9.
       01  WS-FIELD-STATE          PIC X VALUE "A".
           88  FLD-PRESENT             VALUE "P".
           88  FLD-ABSENT              VALUE "A".
       01  WS-FLD-I                PIC 9(2) COMP.
       01  WS-FLD-NAME             PIC X(32).
       01  WS-MAX-EDIT             PIC Z(3)9.
       01  WS-E-TYPE               PIC X(32).
       01  WS-E-LOC2               PIC X(32).
       01  WS-E-MSG                PIC X(128).
       01  WS-E-INPUT              PIC X(512).
       01  WS-E-KIND               PIC X VALUE "N".
           88  E-KIND-STR              VALUE "S".
           88  E-KIND-RAW              VALUE "R".
           88  E-KIND-NULL             VALUE "N".
      *
       LINKAGE SECTION.
       COPY HTTPREQ.
       COPY REQPARAM.
       COPY SCHEMAS.
       01  LS-SCHEMA-NAME          PIC X(32).
       COPY VALERR.
      *
       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS
           SCHEMA-TABLE LS-SCHEMA-NAME VALIDATION-ERRORS.
      *----------------------------------------------------------------*
      * 0000  PARSE, THEN VALIDATE IF THE PARSE SURVIVED. A BODY THAT  *
      *       FAILS TO PARSE IS REPORTED AS json_invalid, WHICH IS     *
      *       WHAT PYDANTIC DOES WHEN IT HAS NO OPINION ABOUT THE      *
      *       SHAPE OF YOUR BROKEN JSON. IT JUST COMPLAINS.            *
      *----------------------------------------------------------------*
       0000-MAIN.
           PERFORM 1000-INITIALIZE
           EVALUATE TRUE
               WHEN REQ-BODY-LEN = 0
                   PERFORM 1100-EMPTY-BODY
               WHEN OTHER
                   PERFORM 2000-PARSE-BODY
                   EVALUATE TRUE
                       WHEN ST-DONE
                           PERFORM 3000-VALIDATE-FIELDS
                       WHEN OTHER
                           PERFORM 1200-JSON-INVALID
                   END-EVALUATE
           END-EVALUATE
           GOBACK.

      *----------------------------------------------------------------*
      * 1000  CLEAR THE BODY FIELDS. REQUEST-PARAMS IS SHARED WITH     *
      *       THE ROUTER, SO WE TOUCH ONLY BF-, NOTHING ELSE.          *
      *----------------------------------------------------------------*
       1000-INITIALIZE.
           MOVE 0 TO BF-COUNT
           PERFORM VARYING BF-IDX FROM 1 BY 1 UNTIL BF-IDX > 16
               MOVE SPACES TO BF-NAME(BF-IDX)
               MOVE SPACES TO BF-VALUE(BF-IDX)
               MOVE SPACES TO BF-TYPE(BF-IDX)
           END-PERFORM
           MOVE REQ-BODY-LEN TO WS-BODY-LEN
           MOVE SPACES TO WS-BODY
           IF WS-BODY-LEN > 0
               MOVE REQ-BODY(1:WS-BODY-LEN) TO WS-BODY
           END-IF
           MOVE 1 TO WS-POS
           MOVE 0 TO WS-ERR-POS
           MOVE 0 TO WS-TOKEN-LEN
           SET ST-START TO TRUE.

      *----------------------------------------------------------------*
      * 1100  NO BODY AT ALL. FASTAPI SAYS "FIELD REQUIRED" ON LOC     *
      *       ["body"], WHICH IS TRUE, IF UNHELPFUL.                   *
      *----------------------------------------------------------------*
       1100-EMPTY-BODY.
           MOVE "missing" TO WS-E-TYPE
           MOVE SPACES TO WS-E-LOC2
           MOVE "Field required" TO WS-E-MSG
           MOVE SPACES TO WS-E-INPUT
           SET E-KIND-NULL TO TRUE
           PERFORM 8000-ADD-ERROR.

      *----------------------------------------------------------------*
      * 1200  THE BODY DID NOT PARSE. LOC IS ["body", <position>],     *
      *       WHERE THE POSITION IS ZERO-BASED, LIKE PYTHON.           *
      *----------------------------------------------------------------*
       1200-JSON-INVALID.
           MOVE "json_invalid" TO WS-E-TYPE
           MOVE WS-ERR-POS TO WS-ERR-EDIT
           MOVE FUNCTION TRIM(WS-ERR-EDIT) TO WS-E-LOC2
           MOVE "JSON decode error" TO WS-E-MSG
           MOVE "{}" TO WS-E-INPUT
           SET E-KIND-RAW TO TRUE
           PERFORM 8000-ADD-ERROR.

      *----------------------------------------------------------------*
      * 2000  DRIVE THE STATE MACHINE ACROSS THE WHOLE BODY. STOP AT   *
      *       THE END OR AT THE FIRST SIGN OF TROUBLE, WHICHEVER COMES *
      *       FIRST, AS IS TRADITIONAL.                                *
      *----------------------------------------------------------------*
       2000-PARSE-BODY.
           PERFORM 2010-SCAN-ONE-CHAR
               UNTIL WS-POS > WS-BODY-LEN OR ST-ERROR
           IF NOT ST-DONE AND NOT ST-ERROR
               MOVE WS-BODY-LEN TO WS-ERR-POS
               SET ST-ERROR TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * 2010  ONE CHARACTER. SOME STATES (END OF A NUMBER OR LITERAL)  *
      *       NEED THE SAME CHARACTER AGAIN IN THE NEXT STATE, SO WE   *
      *       DISPATCH TWICE WHEN THE SCALAR HAS ASKED FOR IT.         *
      *----------------------------------------------------------------*
       2010-SCAN-ONE-CHAR.
           MOVE WS-BODY(WS-POS:1) TO WS-CUR-CHAR
           SET REREAD-NOT-NEEDED TO TRUE
           PERFORM 2100-DISPATCH-CHAR
           IF REREAD-NEEDED
               SET REREAD-NOT-NEEDED TO TRUE
               PERFORM 2100-DISPATCH-CHAR
           END-IF
           ADD 1 TO WS-POS.

      *----------------------------------------------------------------*
      * 2100  THE STATE TABLE. ONE WHEN PER STATE, NO FALL-THROUGH.    *
      *----------------------------------------------------------------*
       2100-DISPATCH-CHAR.
           EVALUATE TRUE
               WHEN ST-START
                   PERFORM 2110-START-CHAR
               WHEN ST-KEY-FIRST
                   PERFORM 2120-KEY-FIRST-CHAR
               WHEN ST-KEY-NEXT
                   PERFORM 2130-KEY-NEXT-CHAR
               WHEN ST-IN-KEY
                   PERFORM 2140-IN-KEY-CHAR
               WHEN ST-EXPECT-COLON
                   PERFORM 2150-COLON-CHAR
               WHEN ST-EXPECT-VALUE
                   PERFORM 2160-VALUE-START-CHAR
               WHEN ST-IN-STRING
                   PERFORM 2170-IN-STRING-CHAR
               WHEN ST-IN-NUMBER
                   PERFORM 2180-IN-NUMBER-CHAR
               WHEN ST-IN-LITERAL
                   PERFORM 2190-IN-LITERAL-CHAR
               WHEN ST-SKIP-NESTED
                   PERFORM 2200-SKIP-NESTED-CHAR
               WHEN ST-AFTER-VALUE
                   PERFORM 2210-AFTER-VALUE-CHAR
               WHEN ST-DONE
                   PERFORM 2220-DONE-CHAR
               WHEN ST-ESCAPE
                   PERFORM 8700-DECODE-ESCAPE
               WHEN ST-UNICODE
                   PERFORM 8710-UNICODE-DIGIT
               WHEN OTHER
                   CONTINUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2110  BEFORE THE OPENING BRACE. WHITESPACE IS TOLERATED, ANY   *
      *       OTHER CHARACTER IS NOT. NOT AN OBJECT, NOT A BODY.       *
      *----------------------------------------------------------------*
       2110-START-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-WS
                   CONTINUE
               WHEN WS-CUR-CHAR = "{"
                   SET ST-KEY-FIRST TO TRUE
               WHEN OTHER
                   PERFORM 8900-FAIL-PARSE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2120  FIRST KEY, OR THE CLOSING BRACE OF AN EMPTY OBJECT.      *
      *----------------------------------------------------------------*
       2120-KEY-FIRST-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-WS
                   CONTINUE
               WHEN WS-CUR-CHAR = "}"
                   SET ST-DONE TO TRUE
               WHEN CH-IS-QUOTE
                   PERFORM 2300-BEGIN-KEY
               WHEN OTHER
                   PERFORM 8900-FAIL-PARSE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2130  A KEY AFTER A COMMA. A TRAILING COMMA IS AN ERROR, AS    *
      *       IT SHOULD BE, AND NOT THE KIND OF ERROR YOU CAN FIX.     *
      *----------------------------------------------------------------*
       2130-KEY-NEXT-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-WS
                   CONTINUE
               WHEN CH-IS-QUOTE
                   PERFORM 2300-BEGIN-KEY
               WHEN OTHER
                   PERFORM 8900-FAIL-PARSE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2140  INSIDE A KEY. BACKSLASH SENDS US TO THE ESCAPE STATE,    *
      *       THE QUOTE ENDS THE KEY, EVERYTHING ELSE IS APPENDED.     *
      *----------------------------------------------------------------*
       2140-IN-KEY-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-ESCAPE
                   MOVE WS-PSTATE TO WS-RET-STATE
                   SET ST-ESCAPE TO TRUE
               WHEN CH-IS-QUOTE
                   MOVE WS-TOKEN TO WS-KEY-NAME
                   SET ST-EXPECT-COLON TO TRUE
               WHEN OTHER
                   MOVE WS-CUR-CHAR TO WS-APPEND-CH
                   PERFORM 8500-APPEND-TOKEN
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2150  THE COLON BETWEEN KEY AND VALUE. NOTHING CLEVER.         *
      *----------------------------------------------------------------*
       2150-COLON-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-WS
                   CONTINUE
               WHEN WS-CUR-CHAR = ":"
                   SET ST-EXPECT-VALUE TO TRUE
               WHEN OTHER
                   PERFORM 8900-FAIL-PARSE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2160  THE FIRST CHARACTER OF A VALUE DECIDES WHAT KIND OF      *
      *       VALUE IT IS. THE DECISION IS FINAL. LIKE A TAX AUDIT.    *
      *----------------------------------------------------------------*
       2160-VALUE-START-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-WS
                   CONTINUE
               WHEN CH-IS-QUOTE
                   PERFORM 2310-BEGIN-STRING-VALUE
               WHEN CH-IS-MINUS
                   PERFORM 2320-BEGIN-NUMBER
               WHEN WS-CUR-CHAR IS NUMERIC
                   PERFORM 2320-BEGIN-NUMBER
               WHEN CH-IS-LIT-START
                   PERFORM 2330-BEGIN-LITERAL
               WHEN CH-IS-OPENER
                   PERFORM 2340-BEGIN-NESTED
               WHEN OTHER
                   PERFORM 8900-FAIL-PARSE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2170  INSIDE A STRING VALUE. SAME AS A KEY, EXCEPT THE         *
      *       RESULT GOES INTO THE BODY FIELD TABLE.                   *
      *----------------------------------------------------------------*
       2170-IN-STRING-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-ESCAPE
                   MOVE WS-PSTATE TO WS-RET-STATE
                   SET ST-ESCAPE TO TRUE
               WHEN CH-IS-QUOTE
                   MOVE WS-TOKEN TO WS-CAND-VALUE
                   MOVE "string" TO WS-CAND-TYPE
                   PERFORM 8650-STORE-ENTRY
                   SET ST-AFTER-VALUE TO TRUE
               WHEN OTHER
                   MOVE WS-CUR-CHAR TO WS-APPEND-CH
                   PERFORM 8500-APPEND-TOKEN
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2180  DIGITS, SIGNS, DOTS AND EXPONENTS ACCUMULATE. ANYTHING   *
      *       ELSE ENDS THE NUMBER, AND WE HAND THE CHARACTER BACK.    *
      *----------------------------------------------------------------*
       2180-IN-NUMBER-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-NUM-CHAR
                   MOVE WS-CUR-CHAR TO WS-APPEND-CH
                   PERFORM 8500-APPEND-TOKEN
               WHEN OTHER
                   PERFORM 2400-FINISH-NUMBER
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2190  true / false / null ARE LETTERS. WE COLLECT THEM AND     *
      *       COMPARE AT THE END, LIKE A CLERK WITH A STAMP.           *
      *----------------------------------------------------------------*
       2190-IN-LITERAL-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-LETTER
                   MOVE WS-CUR-CHAR TO WS-APPEND-CH
                   PERFORM 8500-APPEND-TOKEN
               WHEN OTHER
                   PERFORM 2410-FINISH-LITERAL
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2200  INSIDE A NESTED OBJECT OR ARRAY. WE COUNT BRACKETS AND  *
      *       IGNORE QUOTES AND ESCAPES THAT COULD FOOL US. THE TEXT   *
      *       IS STORED RAW AND NEVER LOOKED AT AGAIN BY THIS PROGRAM. *
      *----------------------------------------------------------------*
       2200-SKIP-NESTED-CHAR.
           EVALUATE TRUE
               WHEN NEST-ESC-PENDING
                   SET NEST-NO-ESC TO TRUE
               WHEN NEST-IN-QUOTE AND CH-IS-ESCAPE
                   SET NEST-ESC-PENDING TO TRUE
               WHEN NEST-IN-QUOTE AND CH-IS-QUOTE
                   SET NEST-OUT-QUOTE TO TRUE
               WHEN NEST-IN-QUOTE
                   CONTINUE
               WHEN CH-IS-QUOTE
                   SET NEST-IN-QUOTE TO TRUE
               WHEN CH-IS-OPENER
                   ADD 1 TO WS-NEST-DEPTH
               WHEN CH-IS-CLOSER
                   SUBTRACT 1 FROM WS-NEST-DEPTH
                   IF WS-NEST-DEPTH = 0
                       PERFORM 2420-FINISH-NESTED
                   END-IF
               WHEN OTHER
                   CONTINUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2210  AFTER A VALUE: A COMMA FOR MORE, A BRACE FOR THE END.    *
      *----------------------------------------------------------------*
       2210-AFTER-VALUE-CHAR.
           EVALUATE TRUE
               WHEN CH-IS-WS
                   CONTINUE
               WHEN WS-CUR-CHAR = ","
                   SET ST-KEY-NEXT TO TRUE
               WHEN WS-CUR-CHAR = "}"
                   SET ST-DONE TO TRUE
               WHEN OTHER
                   PERFORM 8900-FAIL-PARSE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2220  AFTER THE CLOSING BRACE, ONLY WHITESPACE IS PERMITTED.   *
      *       ANYTHING ELSE IS "EXTRA DATA", WHICH PYTHON ALSO HATES.  *
      *----------------------------------------------------------------*
       2220-DONE-CHAR.
           IF NOT CH-IS-WS
               PERFORM 8900-FAIL-PARSE
           END-IF.

      *----------------------------------------------------------------*
      * 2300-2340  STATE ENTRY PARAGRAPHS. EACH RESETS THE TOKEN AREA  *
      *       AND SETS THE NEXT STATE. NOTHING ELSE HAPPENS HERE.      *
      *----------------------------------------------------------------*
       2300-BEGIN-KEY.
           MOVE SPACES TO WS-TOKEN
           MOVE 0 TO WS-TOKEN-LEN
           SET ST-IN-KEY TO TRUE.

       2310-BEGIN-STRING-VALUE.
           MOVE SPACES TO WS-TOKEN
           MOVE 0 TO WS-TOKEN-LEN
           SET ST-IN-STRING TO TRUE.

       2320-BEGIN-NUMBER.
           MOVE SPACES TO WS-TOKEN
           MOVE 0 TO WS-TOKEN-LEN
           MOVE WS-CUR-CHAR TO WS-APPEND-CH
           PERFORM 8500-APPEND-TOKEN
           SET ST-IN-NUMBER TO TRUE.

       2330-BEGIN-LITERAL.
           MOVE SPACES TO WS-TOKEN
           MOVE 0 TO WS-TOKEN-LEN
           MOVE WS-CUR-CHAR TO WS-APPEND-CH
           PERFORM 8500-APPEND-TOKEN
           SET ST-IN-LITERAL TO TRUE.

       2340-BEGIN-NESTED.
           MOVE WS-POS TO WS-NEST-START
           MOVE 1 TO WS-NEST-DEPTH
           SET NEST-OUT-QUOTE TO TRUE
           SET NEST-NO-ESC TO TRUE
           SET ST-SKIP-NESTED TO TRUE.

      *----------------------------------------------------------------*
      * 2400  A NUMBER ENDS HERE. WE ARE GENEROUS: IT MUST START WITH  *
      *       A SIGN OR DIGIT AND END WITH A DIGIT. "1.5e" IS REJECTED *
      *       BY THE LAST-CHARACTER TEST, WHICH IS GOOD ENOUGH FOR US. *
      *----------------------------------------------------------------*
       2400-FINISH-NUMBER.
           PERFORM 2450-CHECK-NUMBER-GRAMMAR
           IF TEXT-IS-OK
               MOVE WS-TOKEN TO WS-CAND-VALUE
               MOVE "number" TO WS-CAND-TYPE
               PERFORM 8650-STORE-ENTRY
               SET ST-AFTER-VALUE TO TRUE
               SET REREAD-NEEDED TO TRUE
           ELSE
               PERFORM 8900-FAIL-PARSE
           END-IF.

      *----------------------------------------------------------------*
      * 2450  THE JSON NUMBER GRAMMAR, TAKEN LITERALLY:                *
      *       -? DIGITS (. DIGITS)? ([eE] [+-]? DIGITS)?               *
      *       ANYTHING LEFT OVER AT THE END IS A FAILURE. "1-2" AND    *
      *       "--3" ARE NOT NUMBERS, NO MATTER WHAT THE CLIENT THINKS.  *
      *----------------------------------------------------------------*
       2450-CHECK-NUMBER-GRAMMAR.
           SET TEXT-IS-OK TO TRUE
           MOVE 1 TO WS-NUM-POS
           IF WS-TOKEN(1:1) = "-"
               ADD 1 TO WS-NUM-POS
           END-IF
           PERFORM 2455-SCAN-DIGITS
           IF WS-DIGIT-COUNT = 0
               SET TEXT-NOT-OK TO TRUE
           END-IF
           IF WS-NUM-POS <= WS-TOKEN-LEN
               AND WS-TOKEN(WS-NUM-POS:1) = "."
               ADD 1 TO WS-NUM-POS
               PERFORM 2455-SCAN-DIGITS
               IF WS-DIGIT-COUNT = 0
                   SET TEXT-NOT-OK TO TRUE
               END-IF
           END-IF
           IF WS-NUM-POS <= WS-TOKEN-LEN
               AND (WS-TOKEN(WS-NUM-POS:1) = "e"
                    OR WS-TOKEN(WS-NUM-POS:1) = "E")
               ADD 1 TO WS-NUM-POS
               IF WS-NUM-POS <= WS-TOKEN-LEN
                   AND (WS-TOKEN(WS-NUM-POS:1) = "+"
                        OR WS-TOKEN(WS-NUM-POS:1) = "-")
                   ADD 1 TO WS-NUM-POS
               END-IF
               PERFORM 2455-SCAN-DIGITS
               IF WS-DIGIT-COUNT = 0
                   SET TEXT-NOT-OK TO TRUE
               END-IF
           END-IF
           IF WS-NUM-POS <= WS-TOKEN-LEN
               SET TEXT-NOT-OK TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * 2455  COUNT DIGITS FROM WS-NUM-POS ON, ADVANCING PAST THEM.    *
      *----------------------------------------------------------------*
       2455-SCAN-DIGITS.
           MOVE 0 TO WS-DIGIT-COUNT
           PERFORM UNTIL WS-NUM-POS > WS-TOKEN-LEN
                   OR WS-TOKEN(WS-NUM-POS:1) IS NOT NUMERIC
               ADD 1 TO WS-DIGIT-COUNT
               ADD 1 TO WS-NUM-POS
           END-PERFORM.

      *----------------------------------------------------------------*
      * 2410  THE LITERAL MUST BE ONE OF THREE WORDS. "TRUE" IN ANY    *
      *       OTHER CASE IS NOT "TRUE" AND WE SAY SO.                  *
      *----------------------------------------------------------------*
       2410-FINISH-LITERAL.
           EVALUATE TRUE
               WHEN WS-TOKEN(1:WS-TOKEN-LEN) = "true"
                   MOVE "true" TO WS-CAND-VALUE
                   MOVE "boolean" TO WS-CAND-TYPE
                   PERFORM 8650-STORE-ENTRY
                   SET ST-AFTER-VALUE TO TRUE
                   SET REREAD-NEEDED TO TRUE
               WHEN WS-TOKEN(1:WS-TOKEN-LEN) = "false"
                   MOVE "false" TO WS-CAND-VALUE
                   MOVE "boolean" TO WS-CAND-TYPE
                   PERFORM 8650-STORE-ENTRY
                   SET ST-AFTER-VALUE TO TRUE
                   SET REREAD-NEEDED TO TRUE
               WHEN WS-TOKEN(1:WS-TOKEN-LEN) = "null"
                   MOVE SPACES TO WS-CAND-VALUE
                   MOVE "null" TO WS-CAND-TYPE
                   PERFORM 8650-STORE-ENTRY
                   SET ST-AFTER-VALUE TO TRUE
                   SET REREAD-NEEDED TO TRUE
               WHEN OTHER
                   PERFORM 8900-FAIL-PARSE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2420  THE NESTED VALUE IS STORED VERBATIM, TRUNCATED TO 512.   *
      *----------------------------------------------------------------*
       2420-FINISH-NESTED.
           COMPUTE WS-NEST-LEN = WS-POS - WS-NEST-START + 1
           MOVE WS-BODY(WS-NEST-START:WS-NEST-LEN) TO WS-CAND-VALUE
           MOVE "raw" TO WS-CAND-TYPE
           PERFORM 8650-STORE-ENTRY
           SET ST-AFTER-VALUE TO TRUE.

      *================================================================*
      * 3xxx  SCHEMA VALIDATION. THE PARSE HAS SUCCEEDED, SO WE ARE    *
      *       NOW FREE TO DISAGREE WITH THE CLIENT ABOUT ITS TYPES.    *
      *================================================================*

      *----------------------------------------------------------------*
      * 3000  FIND THE SCHEMA BY NAME, THEN CHECK EACH DECLARED FIELD. *
      *       A SCHEMA WE DO NOT KNOW IS NOT AN ERROR. IT IS A MYSTERY.*
      *----------------------------------------------------------------*
       3000-VALIDATE-FIELDS.
           SET SC-IDX TO 1
           SEARCH SC-ENTRY
               AT END
                   CONTINUE
               WHEN SC-NAME(SC-IDX) = LS-SCHEMA-NAME
                   PERFORM 3100-CHECK-ONE-FIELD
                       VARYING WS-FLD-I FROM 1 BY 1
                       UNTIL WS-FLD-I > SC-FIELD-COUNT(SC-IDX)
           END-SEARCH.

      *----------------------------------------------------------------*
      * 3100  ONE DECLARED FIELD: PRESENT, ABSENT, OR NULL-AND-OPTIONAL*
      *       (WHICH IS FINE, AND WHICH PYDANTIC ALSO ALLOWS).         *
      *----------------------------------------------------------------*
       3100-CHECK-ONE-FIELD.
           MOVE SC-FLD-NAME(SC-IDX, WS-FLD-I) TO WS-FLD-NAME
           PERFORM 3110-FIND-BODY-FIELD
           EVALUATE TRUE
               WHEN FLD-ABSENT
                   IF SC-FLD-IS-REQUIRED(SC-IDX, WS-FLD-I)
                       PERFORM 3120-MISSING-FIELD
                   END-IF
               WHEN BF-IS-NULL(BF-IDX)
                   IF SC-FLD-IS-REQUIRED(SC-IDX, WS-FLD-I)
                       PERFORM 3200-CHECK-TYPE
                   END-IF
               WHEN OTHER
                   PERFORM 3200-CHECK-TYPE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 3110  LINEAR SEARCH OF THE BODY FIELD TABLE. NAMES ARE SPACE  *
      *       PADDED, SO AN EMPTY SLOT CAN NEVER MATCH A REAL FIELD.   *
      *----------------------------------------------------------------*
       3110-FIND-BODY-FIELD.
           SET FLD-ABSENT TO TRUE
           SET BF-IDX TO 1
           SEARCH BF-ENTRY
               AT END
                   CONTINUE
               WHEN BF-NAME(BF-IDX) = WS-FLD-NAME
                   SET FLD-PRESENT TO TRUE
           END-SEARCH.

      *----------------------------------------------------------------*
      * 3120  A REQUIRED FIELD WAS NOT SENT. THE INPUT IS THE WHOLE    *
      *       BODY, TRUNCATED BY THE MOVE TO 512 BYTES, AS PROMISED.   *
      *----------------------------------------------------------------*
       3120-MISSING-FIELD.
           MOVE "missing" TO WS-E-TYPE
           MOVE WS-FLD-NAME TO WS-E-LOC2
           MOVE "Field required" TO WS-E-MSG
           IF WS-BODY-LEN > 512
      *        A TRUNCATED BODY IS NOT JSON. RATHER THAN LIE, WE SAY null.
               MOVE SPACES TO WS-E-INPUT
               SET E-KIND-NULL TO TRUE
           ELSE
               MOVE WS-BODY(1:WS-BODY-LEN) TO WS-E-INPUT
               SET E-KIND-RAW TO TRUE
           END-IF
           PERFORM 8000-ADD-ERROR.

      *----------------------------------------------------------------*
      * 3200  DISPATCH ON THE DECLARED TYPE OF THE FIELD.              *
      *----------------------------------------------------------------*
       3200-CHECK-TYPE.
           MOVE WS-FLD-NAME TO WS-E-LOC2
           EVALUATE TRUE
               WHEN SC-FLD-IS-STRING(SC-IDX, WS-FLD-I)
                   PERFORM 3300-STRING-RULE
               WHEN SC-FLD-IS-INTEGER(SC-IDX, WS-FLD-I)
                   PERFORM 3400-INTEGER-RULE
               WHEN SC-FLD-IS-NUMBER(SC-IDX, WS-FLD-I)
                   PERFORM 3500-NUMBER-RULE
               WHEN SC-FLD-IS-BOOLEAN(SC-IDX, WS-FLD-I)
                   PERFORM 3600-BOOLEAN-RULE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 3300  STRING FIELD. ONLY A JSON STRING IS A STRING. NUMBERS    *
      *       ARE NOT STRINGS, NO MATTER HOW HARD THEY TRY.            *
      *----------------------------------------------------------------*
       3300-STRING-RULE.
           EVALUATE TRUE
               WHEN BF-IS-STRING(BF-IDX)
                   PERFORM 3310-STRING-LENGTH-RULE
               WHEN OTHER
                   MOVE "string_type" TO WS-E-TYPE
                   MOVE "Input should be a valid string" TO WS-E-MSG
                   PERFORM 3900-INPUT-FROM-BF
                   PERFORM 8000-ADD-ERROR
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 3310  MAX LENGTH, IN CHARACTERS (BYTES, REALLY; WE ARE NOT     *
      *       TELLING ANYONE ABOUT UTF-8 TODAY).                       *
      *----------------------------------------------------------------*
       3310-STRING-LENGTH-RULE.
           IF SC-FLD-MAX-LENGTH(SC-IDX, WS-FLD-I) > 0
               PERFORM 3320-MEASURE-VALUE
               IF WS-VLEN > SC-FLD-MAX-LENGTH(SC-IDX, WS-FLD-I)
                   MOVE "string_too_long" TO WS-E-TYPE
                   MOVE SC-FLD-MAX-LENGTH(SC-IDX, WS-FLD-I)
                       TO WS-MAX-EDIT
                   MOVE SPACES TO WS-E-MSG
                   STRING "String should have at most "
                       FUNCTION TRIM(WS-MAX-EDIT) " characters"
                       DELIMITED BY SIZE INTO WS-E-MSG
                   END-STRING
                   PERFORM 3900-INPUT-FROM-BF
                   PERFORM 8000-ADD-ERROR
               END-IF
           END-IF.

      *----------------------------------------------------------------*
      * 3320  LENGTH OF THE CURRENT BODY FIELD VALUE, TRAILING BLANKS  *
      *       NOT COUNTED. AN EMPTY STRING IS LENGTH ZERO, NOT ONE.    *
      *----------------------------------------------------------------*
       3320-MEASURE-VALUE.
           MOVE BF-VALUE(BF-IDX) TO WS-SRC-TEXT
           IF WS-SRC-TEXT = SPACES
               MOVE 0 TO WS-VLEN
           ELSE
               MOVE FUNCTION LENGTH(FUNCTION TRIM(WS-SRC-TEXT TRAILING))
                   TO WS-VLEN
           END-IF.

      *----------------------------------------------------------------*
      * 3400  INTEGER FIELD. A JSON INTEGER, OR A STRING OF DIGITS     *
      *       (LAX MODE). 12.5 IS NOT AN INTEGER, EVEN IF IT IS CLOSE. *
      *----------------------------------------------------------------*
       3400-INTEGER-RULE.
           EVALUATE TRUE
               WHEN BF-IS-NUMBER(BF-IDX)
                   PERFORM 3410-CHECK-INTEGRAL
                   IF TEXT-NOT-OK
                       PERFORM 3450-INT-TYPE-ERROR
                   END-IF
               WHEN BF-IS-STRING(BF-IDX)
                   SET WANT-INTEGER TO TRUE
                   PERFORM 8600-CHECK-TEXT-NUMBER
                   IF TEXT-NOT-OK
                       PERFORM 3460-INT-PARSING-ERROR
                   END-IF
               WHEN OTHER
                   PERFORM 3450-INT-TYPE-ERROR
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 3410  A JSON NUMBER IS INTEGRAL IF IT HAS NO POINT AND NO      *
      *       EXPONENT. "1e3" IS A DIFFERENT KIND OF SIN; WE REJECT IT.*
      *----------------------------------------------------------------*
       3410-CHECK-INTEGRAL.
           MOVE 0 TO WS-DOT-COUNT
           INSPECT BF-VALUE(BF-IDX) TALLYING WS-DOT-COUNT
               FOR ALL "." ALL "e" ALL "E"
           IF WS-DOT-COUNT = 0
               SET TEXT-IS-OK TO TRUE
           ELSE
               SET TEXT-NOT-OK TO TRUE
           END-IF.

       3450-INT-TYPE-ERROR.
           MOVE "int_type" TO WS-E-TYPE
           MOVE "Input should be a valid integer" TO WS-E-MSG
           PERFORM 3900-INPUT-FROM-BF
           PERFORM 8000-ADD-ERROR.

       3460-INT-PARSING-ERROR.
           MOVE "int_parsing" TO WS-E-TYPE
           MOVE SPACES TO WS-E-MSG
           STRING "Input should be a valid integer, unable to parse "
               "string as an integer" DELIMITED BY SIZE
               INTO WS-E-MSG
           END-STRING
           PERFORM 3900-INPUT-FROM-BF
           PERFORM 8000-ADD-ERROR.

      *----------------------------------------------------------------*
      * 3500  NUMBER FIELD. A JSON NUMBER, OR A NUMERIC STRING, which  *
      *       is what the original Python does when nobody is looking. *
      *----------------------------------------------------------------*
       3500-NUMBER-RULE.
           EVALUATE TRUE
               WHEN BF-IS-NUMBER(BF-IDX)
                   CONTINUE
               WHEN BF-IS-STRING(BF-IDX)
                   SET WANT-DECIMAL TO TRUE
                   PERFORM 8600-CHECK-TEXT-NUMBER
                   IF TEXT-NOT-OK
                       PERFORM 3510-FLOAT-PARSING-ERROR
                   END-IF
               WHEN OTHER
                   PERFORM 3520-FLOAT-TYPE-ERROR
           END-EVALUATE.

       3510-FLOAT-PARSING-ERROR.
           MOVE "float_parsing" TO WS-E-TYPE
           MOVE SPACES TO WS-E-MSG
           STRING "Input should be a valid number, unable to parse "
               "string as a number" DELIMITED BY SIZE
               INTO WS-E-MSG
           END-STRING
           PERFORM 3900-INPUT-FROM-BF
           PERFORM 8000-ADD-ERROR.

       3520-FLOAT-TYPE-ERROR.
           MOVE "float_type" TO WS-E-TYPE
           MOVE "Input should be a valid number" TO WS-E-MSG
           PERFORM 3900-INPUT-FROM-BF
           PERFORM 8000-ADD-ERROR.

      *----------------------------------------------------------------*
      * 3600  BOOLEAN FIELD. TRUE, FALSE, OR THE STRINGS "true" and    *
      *       "false". ANYTHING ELSE IS bool_parsing, BECAUSE THAT IS  *
      *       WHAT THE SPEC SAYS AND THE SPEC IS LAW.                  *
      *----------------------------------------------------------------*
       3600-BOOLEAN-RULE.
           EVALUATE TRUE
               WHEN BF-IS-BOOLEAN(BF-IDX)
                   CONTINUE
               WHEN BF-IS-STRING(BF-IDX)
                   PERFORM 3610-CHECK-BOOL-TEXT
                   IF TEXT-NOT-OK
                       PERFORM 3620-BOOL-PARSING-ERROR
                   END-IF
               WHEN OTHER
                   PERFORM 3620-BOOL-PARSING-ERROR
           END-EVALUATE.

       3610-CHECK-BOOL-TEXT.
           MOVE BF-VALUE(BF-IDX) TO WS-SRC-TEXT
           IF WS-SRC-TEXT = "true" OR WS-SRC-TEXT = "false"
               SET TEXT-IS-OK TO TRUE
           ELSE
               SET TEXT-NOT-OK TO TRUE
           END-IF.

       3620-BOOL-PARSING-ERROR.
           MOVE "bool_parsing" TO WS-E-TYPE
           MOVE SPACES TO WS-E-MSG
           STRING "Input should be a valid boolean, unable to "
               "interpret input" DELIMITED BY SIZE
               INTO WS-E-MSG
           END-STRING
           PERFORM 3900-INPUT-FROM-BF
           PERFORM 8000-ADD-ERROR.

      *----------------------------------------------------------------*
      * 3900  THE INPUT FIELD OF AN ERROR IS THE VALUE AS THE CLIENT   *
      *       SENT IT: A STRING IS RENDERED AS A STRING, A NUMBER OR   *
      *       BOOLEAN OR NESTED THING AS RAW JSON, A NULL AS null.     *
      *----------------------------------------------------------------*
       3900-INPUT-FROM-BF.
           MOVE BF-VALUE(BF-IDX) TO WS-E-INPUT
           EVALUATE TRUE
               WHEN BF-IS-STRING(BF-IDX)
                   SET E-KIND-STR TO TRUE
               WHEN BF-IS-NULL(BF-IDX)
                   MOVE SPACES TO WS-E-INPUT
                   SET E-KIND-NULL TO TRUE
               WHEN OTHER
                   SET E-KIND-RAW TO TRUE
           END-EVALUATE.

      *================================================================*
      * 8xxx  HELPERS. NOBODY CALLS THESE BUT US, AND WE ARE TIRED.    *
      *================================================================*

      *----------------------------------------------------------------*
      * 8000  APPEND THE STAGED ERROR TO VALIDATION-ERRORS. IF THE     *
      *       TABLE IS FULL, THE ERROR IS DROPPED. THE CLIENT WILL     *
      *       HAVE TO FIX SIXTEEN THINGS BEFORE SEEING THE REST.       *
      *----------------------------------------------------------------*
       8000-ADD-ERROR.
           IF VE-COUNT < 16
               ADD 1 TO VE-COUNT
               SET VE-IDX TO VE-COUNT
               MOVE WS-E-TYPE TO VE-TYPE(VE-IDX)
               MOVE "body" TO VE-LOC-1(VE-IDX)
               MOVE WS-E-LOC2 TO VE-LOC-2(VE-IDX)
               MOVE WS-E-MSG TO VE-MSG(VE-IDX)
               MOVE WS-E-INPUT TO VE-INPUT(VE-IDX)
               MOVE WS-E-KIND TO VE-INPUT-KIND(VE-IDX)
           END-IF.

      *----------------------------------------------------------------*
      * 8500  APPEND WS-APPEND-CH TO THE TOKEN, IF THERE IS ROOM.      *
      *----------------------------------------------------------------*
       8500-APPEND-TOKEN.
           IF WS-TOKEN-LEN < 512
               ADD 1 TO WS-TOKEN-LEN
               MOVE WS-APPEND-CH TO WS-TOKEN(WS-TOKEN-LEN:1)
           END-IF.

      *----------------------------------------------------------------*
      * 8600  IS WS-SRC-TEXT A NUMBER? DIGITS, ONE OPTIONAL LEADING    *
      *       MINUS, AND (IF WANT-DECIMAL) ONE OPTIONAL POINT. NO      *
      *       EXPONENTS, NO SPACES, NO HOPE.                           *
      *----------------------------------------------------------------*
       8600-CHECK-TEXT-NUMBER.
           PERFORM 3320-MEASURE-VALUE
           MOVE 0 TO WS-DIGIT-COUNT
           MOVE 0 TO WS-DOT-COUNT
           SET TEXT-CLEAN TO TRUE
           PERFORM 8610-CHECK-ONE-TEXT-CHAR
               VARYING WS-CHK-I FROM 1 BY 1
               UNTIL WS-CHK-I > WS-VLEN
           IF WS-DIGIT-COUNT = 0 OR TEXT-HAS-BAD
               SET TEXT-NOT-OK TO TRUE
           ELSE
               SET TEXT-IS-OK TO TRUE
           END-IF.

       8610-CHECK-ONE-TEXT-CHAR.
           MOVE WS-SRC-TEXT(WS-CHK-I:1) TO WS-CHK-CH
           EVALUATE TRUE
               WHEN CHK-IS-DIGIT
                   ADD 1 TO WS-DIGIT-COUNT
               WHEN CHK-IS-MINUS AND WS-CHK-I = 1
                   CONTINUE
               WHEN CHK-IS-DOT AND WANT-DECIMAL AND WS-DOT-COUNT = 0
                   ADD 1 TO WS-DOT-COUNT
               WHEN OTHER
                   SET TEXT-HAS-BAD TO TRUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 8650  STORE A BODY FIELD. CAND-VALUE AND CAND-TYPE ARE SET BY  *
      *       THE CALLER, THE NAME IS WHATEVER KEY WE LAST CLOSED.     *
      *       DUPLICATE KEYS ARE KEPT; THE FIRST ONE WINS IN SEARCH.   *
      *----------------------------------------------------------------*
       8650-STORE-ENTRY.
           IF BF-COUNT < 16
               ADD 1 TO BF-COUNT
               SET BF-IDX TO BF-COUNT
               MOVE WS-KEY-NAME TO BF-NAME(BF-IDX)
               MOVE WS-CAND-VALUE TO BF-VALUE(BF-IDX)
               MOVE WS-CAND-TYPE TO BF-TYPE(BF-IDX)
           END-IF.

      *----------------------------------------------------------------*
      * 8700  ONE CHARACTER AFTER A BACKSLASH. THE SIMPLE ONES MAP     *
      *       STRAIGHT ACROSS; "u" STARTS A FOUR-DIGIT COLLECTION.     *
      *----------------------------------------------------------------*
       8700-DECODE-ESCAPE.
           EVALUATE WS-CUR-CHAR
               WHEN "u"
                   MOVE 0 TO WS-HEX-COUNT
                   MOVE 0 TO WS-HEX-VALUE
                   SET ST-UNICODE TO TRUE
               WHEN '"'
                   MOVE '"' TO WS-APPEND-CH
                   PERFORM 8720-APPEND-AND-RESUME
               WHEN "\"
                   MOVE "\" TO WS-APPEND-CH
                   PERFORM 8720-APPEND-AND-RESUME
               WHEN "/"
                   MOVE "/" TO WS-APPEND-CH
                   PERFORM 8720-APPEND-AND-RESUME
               WHEN "n"
                   MOVE X"0A" TO WS-APPEND-CH
                   PERFORM 8720-APPEND-AND-RESUME
               WHEN "r"
                   MOVE X"0D" TO WS-APPEND-CH
                   PERFORM 8720-APPEND-AND-RESUME
               WHEN "t"
                   MOVE X"09" TO WS-APPEND-CH
                   PERFORM 8720-APPEND-AND-RESUME
               WHEN "b"
                   MOVE X"08" TO WS-APPEND-CH
                   PERFORM 8720-APPEND-AND-RESUME
               WHEN "f"
                   MOVE X"0C" TO WS-APPEND-CH
                   PERFORM 8720-APPEND-AND-RESUME
               WHEN OTHER
                   PERFORM 8900-FAIL-PARSE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 8710  ONE HEX DIGIT OF A \uXXXX. FOUR OF THEM, THEN WE DECIDE. *
      *       ASCII IS KEPT, ANYTHING ELSE BECOMES A QUESTION MARK,    *
      *       BECAUSE WE DO NOT DO UNICODE. WE ARE A COBOL PROGRAM.    *
      *----------------------------------------------------------------*
       8710-UNICODE-DIGIT.
           PERFORM 8715-HEX-VALUE-OF-CUR
           IF WS-HEX-VAL > 15
               PERFORM 8900-FAIL-PARSE
           ELSE
               COMPUTE WS-HEX-VALUE = WS-HEX-VALUE * 16 + WS-HEX-VAL
               ADD 1 TO WS-HEX-COUNT
               IF WS-HEX-COUNT = 4
                   IF WS-HEX-VALUE < 128
                       MOVE FUNCTION CHAR(WS-HEX-VALUE + 1)
                           TO WS-APPEND-CH
                   ELSE
                       MOVE "?" TO WS-APPEND-CH
                   END-IF
                   PERFORM 8500-APPEND-TOKEN
                   MOVE WS-RET-STATE TO WS-PSTATE
               END-IF
           END-IF.

      *----------------------------------------------------------------*
      * 8715  VALUE OF WS-CUR-CHAR AS A HEX DIGIT, OR 99 IF IT IS NOT. *
      *----------------------------------------------------------------*
       8715-HEX-VALUE-OF-CUR.
           MOVE 99 TO WS-HEX-VAL
           MOVE FUNCTION LOWER-CASE(WS-CUR-CHAR) TO WS-LOWER-CH
           PERFORM VARYING WS-HEX-I FROM 1 BY 1 UNTIL WS-HEX-I > 16
               IF WS-HEX-DIGITS(WS-HEX-I:1) = WS-LOWER-CH
                   COMPUTE WS-HEX-VAL = WS-HEX-I - 1
               END-IF
           END-PERFORM.

      *----------------------------------------------------------------*
      * 8720  APPEND THE DECODED CHARACTER AND RETURN TO WHERE WE CAME *
      *       FROM, WHICH IS A KEY OR A VALUE. THE STATE REMEMBERS.    *
      *----------------------------------------------------------------*
       8720-APPEND-AND-RESUME.
           PERFORM 8500-APPEND-TOKEN
           MOVE WS-RET-STATE TO WS-PSTATE.

      *----------------------------------------------------------------*
      * 8900  SOMETHING IS WRONG WITH THE BODY. RECORD WHERE, AND      *
      *       STOP. THE CALLER WILL SAY json_invalid, POLITELY.        *
      *----------------------------------------------------------------*
       8900-FAIL-PARSE.
           SET ST-ERROR TO TRUE
           COMPUTE WS-ERR-POS = WS-POS - 1.

       END PROGRAM BODY-VALIDATE.

      *================================================================*
      * VALIDATION-RESPONSE  -  RENDER THE 422 BODY.                   *
      * MIRRORS:  fastapi.exception_handlers.request_validation_       *
      *           exception_handler, which returns                     *
      *           {"detail": [ {type, loc, msg, input}, ... ]}.        *
      * THE SAME PROGRAM ALSO KNOWS THAT A json_invalid POSITION IS A  *
      * NUMBER, NOT A STRING, BECAUSE PYTHON DOES, AND WE ARE PROUD.   *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. VALIDATION-RESPONSE.
       AUTHOR. FASTCOBOL FRAMEWORK GROUP.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY JSONBUF.
       01  WS-LOC2-TEXT            PIC X(32).
       01  WS-LOC2-LEN             PIC 9(2) COMP.
       LINKAGE SECTION.
       COPY VALERR.
       COPY HTTPRESP.
      *
       PROCEDURE DIVISION USING VALIDATION-ERRORS HTTP-RESPONSE.
      *----------------------------------------------------------------*
      * 0000  BUILD THE DOCUMENT, SET THE STATUS, HAND IT TO THE       *
      *       RESPONDER. 422 IS THE STATUS FOR "YOU DID IT WRONG".     *
      *----------------------------------------------------------------*
       0000-MAIN.
           PERFORM 1000-BUILD-DETAIL
           MOVE 422 TO RESP-STATUS
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE
           GOBACK.

      *----------------------------------------------------------------*
      * 1000  {"detail":[ ... ]}. ONE ARRAY, ONE ELEMENT PER ERROR.    *
      *----------------------------------------------------------------*
       1000-BUILD-DETAIL.
           SET JB-OP-RESET TO TRUE
           PERFORM 8000-CALL-WRITER
           SET JB-OP-OBJ-BEGIN TO TRUE
           MOVE SPACES TO JB-KEY
           PERFORM 8000-CALL-WRITER
           MOVE "detail" TO JB-KEY
           SET JB-OP-ARR-BEGIN TO TRUE
           PERFORM 8000-CALL-WRITER
           PERFORM 1100-ONE-ERROR
               VARYING VE-IDX FROM 1 BY 1
               UNTIL VE-IDX > VE-COUNT
           SET JB-OP-ARR-END TO TRUE
           PERFORM 8000-CALL-WRITER
           SET JB-OP-OBJ-END TO TRUE
           PERFORM 8000-CALL-WRITER.

      *----------------------------------------------------------------*
      * 1100  ONE ERROR OBJECT: type, loc, msg, input. IN THAT ORDER,  *
      *       BECAUSE PYDANTIC SAYS SO AND THE CLIENTS ARE PICKY.      *
      *----------------------------------------------------------------*
       1100-ONE-ERROR.
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-BEGIN TO TRUE
           PERFORM 8000-CALL-WRITER
           MOVE "type" TO JB-KEY
           MOVE VE-TYPE(VE-IDX) TO JB-VAL
           SET JB-OP-STRING TO TRUE
           PERFORM 8000-CALL-WRITER
           MOVE "loc" TO JB-KEY
           SET JB-OP-ARR-BEGIN TO TRUE
           PERFORM 8000-CALL-WRITER
           MOVE SPACES TO JB-KEY
           MOVE VE-LOC-1(VE-IDX) TO JB-VAL
           SET JB-OP-STRING TO TRUE
           PERFORM 8000-CALL-WRITER
           IF VE-LOC-2(VE-IDX) NOT = SPACES
               PERFORM 1200-EMIT-LOC-2
           END-IF
           SET JB-OP-ARR-END TO TRUE
           PERFORM 8000-CALL-WRITER
           MOVE "msg" TO JB-KEY
           MOVE VE-MSG(VE-IDX) TO JB-VAL
           SET JB-OP-STRING TO TRUE
           PERFORM 8000-CALL-WRITER
           MOVE "input" TO JB-KEY
           PERFORM 1300-EMIT-INPUT
           SET JB-OP-OBJ-END TO TRUE
           PERFORM 8000-CALL-WRITER.

      *----------------------------------------------------------------*
      * 1200  THE SECOND LOC ELEMENT. A JSON POSITION FROM A           *
      *       json_invalid IS EMITTED AS A NUMBER; A FIELD NAME IS A   *
      *       STRING, AS GOD AND PYDANTIC INTENDED.                    *
      *----------------------------------------------------------------*
       1200-EMIT-LOC-2.
           MOVE FUNCTION TRIM(VE-LOC-2(VE-IDX)) TO WS-LOC2-TEXT
           MOVE FUNCTION LENGTH(FUNCTION TRIM(VE-LOC-2(VE-IDX)))
               TO WS-LOC2-LEN
           MOVE SPACES TO JB-KEY
           EVALUATE TRUE
               WHEN VE-TYPE(VE-IDX) = "json_invalid"
                   AND VE-LOC-1(VE-IDX) = "body"
                   AND WS-LOC2-TEXT(1:WS-LOC2-LEN) IS NUMERIC
                   MOVE WS-LOC2-TEXT TO JB-VAL
                   SET JB-OP-RAW TO TRUE
               WHEN OTHER
                   MOVE VE-LOC-2(VE-IDX) TO JB-VAL
                   SET JB-OP-STRING TO TRUE
           END-EVALUATE
           PERFORM 8000-CALL-WRITER.

      *----------------------------------------------------------------*
      * 1300  THE INPUT ELEMENT, RENDERED AS IT WAS STAGED: A STRING,  *
      *       RAW JSON, OR null.                                       *
      *----------------------------------------------------------------*
       1300-EMIT-INPUT.
           EVALUATE TRUE
               WHEN VE-INPUT-IS-STRING(VE-IDX)
                   MOVE VE-INPUT(VE-IDX) TO JB-VAL
                   SET JB-OP-STRING TO TRUE
               WHEN VE-INPUT-IS-RAW(VE-IDX)
                   MOVE VE-INPUT(VE-IDX) TO JB-VAL
                   SET JB-OP-RAW TO TRUE
               WHEN OTHER
                   SET JB-OP-NULL TO TRUE
           END-EVALUATE
           PERFORM 8000-CALL-WRITER.

       8000-CALL-WRITER.
           CALL "JSON-WRITER" USING JSON-BUFFER.

       END PROGRAM VALIDATION-RESPONSE.

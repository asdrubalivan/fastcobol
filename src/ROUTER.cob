      *================================================================*
      * ROUTER  -  REQUEST ROUTER AND HANDLER DISPATCHER               *
      * MIRRORS: fastapi/routing.py  (APIRoute matching and dispatch) *
      *          fastapi/exception_handlers.py  (404 405 422 500)      *
      * SATIRE: WE HAVE NO DECORATORS. WE HAVE A ROUTE TABLE, WHICH    *
      * IS A DECORATOR THAT WAS FILED IN TRIPLICATE AND SIGNED OFF.    *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. ROUTER.
       AUTHOR. FASTCOBOL TEAM.
       DATE-WRITTEN. 2026-12-04.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
      * PER-REQUEST SCRATCH PADS. THEY SURVIVE BETWEEN CALLS BECAUSE
      * COBOL NEVER FORGETS ANYTHING. WE WIPE THEM AT THE START OF
      * EVERY REQUEST, LIKE A NIGHT SHIFT CLEANING A DESK NOBODY
      * ASKED ABOUT.
       COPY REQPARAM.
       COPY VALERR.

      *----- PATH SPLITTING ------------------------------------------*
       01  WS-SPLIT-TEXT           PIC X(256).
       01  WS-SPLIT-LEN            PIC 9(4) COMP.
       01  WS-SPLIT-PTR            PIC 9(4) COMP.
       01  WS-SPLIT-SW             PIC X VALUE "N".
           88  WS-SPLIT-OVERFLOW       VALUE "Y".
           88  WS-SPLIT-FITS           VALUE "N".
       01  WS-SEG-COUNT            PIC 9(2) COMP.
       01  WS-SEG-IDX              PIC 9(2) COMP.
       01  WS-SEG-TABLE.
           05  WS-SEG OCCURS 32 TIMES  PIC X(256).
       01  WS-REQ-SEG-COUNT        PIC 9(2) COMP.
       01  WS-REQ-SEG-TABLE.
           05  WS-REQ-SEG OCCURS 32 TIMES  PIC X(256).
       01  WS-REQ-SPLIT-SW         PIC X VALUE "N".
           88  WS-REQ-IS-TOO-LONG      VALUE "Y".
           88  WS-REQ-FITS             VALUE "N".

      *----- SEGMENT MATCHING ----------------------------------------*
       01  WS-SEG-KIND-SW          PIC X VALUE "L".
           88  WS-SEG-IS-LITERAL       VALUE "L".
           88  WS-SEG-IS-PARAM         VALUE "P".
       01  WS-NAME-LEN             PIC 9(4) COMP.
       01  WS-NAME-SPAN            PIC 9(4) COMP.
       01  WS-MATCH-SW             PIC X VALUE "N".
           88  WS-PATH-MATCHES         VALUE "Y".
           88  WS-PATH-DIFFERS         VALUE "N".

      *----- ROUTE SCAN ----------------------------------------------*
       01  WS-ROUTE-NO             PIC 9(2) COMP.
       01  WS-FOUND-NO             PIC 9(2) COMP.
       01  WS-ROUTE-SW             PIC X VALUE "N".
           88  WS-ROUTE-FOUND          VALUE "Y".
           88  WS-ROUTE-NOT-FOUND      VALUE "N".
       01  WS-PATH-SEEN-SW         PIC X VALUE "N".
           88  WS-PATH-WAS-SEEN        VALUE "Y".
           88  WS-PATH-NOT-SEEN        VALUE "N".

      *----- PARAMETER LOOKUP AND VALIDATION -------------------------*
       01  WS-PARAM-SW             PIC X VALUE "N".
           88  WS-PARAM-PRESENT        VALUE "Y".
           88  WS-PARAM-ABSENT         VALUE "N".
       01  WS-CHK-LOC              PIC X(8).
       01  WS-CHK-NAME             PIC X(32).
       01  WS-CHK-VALUE            PIC X(256).
       01  WS-CHK-LEN              PIC 9(4) COMP.
       01  WS-CHK-START            PIC 9(4) COMP.
       01  WS-CHK-POS              PIC 9(4) COMP.
       01  WS-DIGIT-COUNT          PIC 9(4) COMP.
       01  WS-VALUE-SW             PIC X VALUE "N".
           88  WS-VALUE-OK             VALUE "Y".
           88  WS-VALUE-BAD            VALUE "N".
       01  WS-DOT-SW               PIC X VALUE "N".
           88  WS-DOT-SEEN             VALUE "Y".
           88  WS-DOT-NOT-SEEN         VALUE "N".

      *----- VALIDATION ERROR WORK AREA ------------------------------*
       01  WS-ERR-TYPE             PIC X(32).
       01  WS-ERR-MSG              PIC X(128).
       01  WS-ERR-INPUT-KIND       PIC X VALUE "S".
           88  WS-ERR-INPUT-STRING     VALUE "S".
           88  WS-ERR-INPUT-NULL       VALUE "N".

      * THE MESSAGES ARE LONGER THAN A PUNCH CARD, SO EACH IS BUILT
      * FROM TWO FILLER PIECES, SPLIT AT A WORD BOUNDARY. THE MOVE
      * TO WS-ERR-MSG PADS THE REST WITH SPACES, AS GOD INTENDED.
       01  WS-MSG-INT-PARSE.
           05  FILLER              PIC X(48) VALUE
               "Input should be a valid integer, unable to parse".
           05  FILLER              PIC X(21) VALUE
               " string as an integer".
       01  WS-MSG-FLOAT-PARSE.
           05  FILLER              PIC X(47) VALUE
               "Input should be a valid number, unable to parse".
           05  FILLER              PIC X(19) VALUE
               " string as a number".
       01  WS-MSG-FIELD-REQUIRED   PIC X(128) VALUE "Field required".

      *----- DISPATCH AND ERRORS -------------------------------------*
       01  WS-HANDLER-NAME         PIC X(30).
       01  WS-EXC-STATUS           PIC 9(3).
       01  WS-EXC-DETAIL           PIC X(256).

       LINKAGE SECTION.
       COPY APPCFG.
       COPY ROUTES.
       COPY SCHEMAS.
       COPY HTTPREQ.
       COPY HTTPRESP.

       PROCEDURE DIVISION USING APP-CONFIG ROUTE-TABLE SCHEMA-TABLE
                                HTTP-REQUEST HTTP-RESPONSE.

      *================================================================*
      * 0000  MAIN LINE. EVERY REQUEST IS A SHORT, STRICTLY FILED      *
      * ADVENTURE THAT ENDS IN ONE OF FOUR PLACES: 404, 405, A        *
      * SINGLE HANDLER CALL, OR AN INTERNAL HANDLER CALL.              *
      *================================================================*
       0000-MAIN.
           PERFORM 1000-INITIALIZE
           PERFORM 2000-FIND-ROUTE
           EVALUATE TRUE
               WHEN WS-ROUTE-NOT-FOUND
                   PERFORM 6000-REJECT-NO-ROUTE
               WHEN RT-IS-INTERNAL(RT-IDX)
                   PERFORM 4500-CALL-INTERNAL
               WHEN OTHER
                   PERFORM 3000-PROCESS-ROUTE
           END-EVALUATE
           GOBACK.

      *----------------------------------------------------------------*
      * 1000  CLEAN THE DESK AND SPLIT THE INCOMING PATH.              *
      *----------------------------------------------------------------*
       1000-INITIALIZE.
           INITIALIZE REQUEST-PARAMS
           INITIALIZE VALIDATION-ERRORS
           MOVE 200 TO RESP-STATUS
           MOVE "application/json" TO RESP-CONTENT-TYPE
           MOVE 0 TO RESP-BODY-LEN
           SET WS-PATH-NOT-SEEN TO TRUE
           PERFORM 1100-SPLIT-REQUEST-PATH.

       1100-SPLIT-REQUEST-PATH.
      * THE REQUEST PATH IS SPLIT ONCE. THE TEMPLATES ARE SPLIT ONE
      * AT A TIME, BECAUSE NOBODY HAS EVER FOUND A SINGLE TABLE BIG
      * ENOUGH FOR EVERY ROUTE AND EVERY SEGMENT AT ONCE.
           MOVE REQ-PATH TO WS-SPLIT-TEXT
           PERFORM 2900-SPLIT-PATH-INTO-SEGMENTS
           MOVE WS-SEG-TABLE TO WS-REQ-SEG-TABLE
           MOVE WS-SEG-COUNT TO WS-REQ-SEG-COUNT
           IF WS-SPLIT-OVERFLOW
               SET WS-REQ-IS-TOO-LONG TO TRUE
           ELSE
               SET WS-REQ-FITS TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * 2000  WALK THE ROUTE TABLE. A PATH MATCH WITH THE WRONG METHOD *
      * IS REMEMBERED (405). A PATH MATCH WITH THE RIGHT METHOD ENDS   *
      * THE SEARCH. NO MATCH AT ALL IS A 404, WHICH IS THE NORMAL      *
      * OUTCOME OF MOST OF THE INTERNET.                               *
      *----------------------------------------------------------------*
       2000-FIND-ROUTE.
           SET WS-ROUTE-NOT-FOUND TO TRUE
           PERFORM VARYING WS-ROUTE-NO FROM 1 BY 1
                   UNTIL WS-ROUTE-NO > RT-COUNT
                      OR WS-ROUTE-FOUND
               SET RT-IDX TO WS-ROUTE-NO
               PERFORM 2100-MATCH-PATH
               IF WS-PATH-MATCHES
                   SET WS-PATH-WAS-SEEN TO TRUE
      * STARLETTE ADDS HEAD TO EVERY GET ROUTE. THE SERVER OMITS THE
      * BODY FOR HEAD, SO WE ONLY HAVE TO MATCH THE ROUTE.
                   IF REQ-METHOD = RT-METHOD(RT-IDX)
                   OR (REQ-IS-HEAD AND RT-METHOD(RT-IDX) = "GET")
                       SET WS-ROUTE-FOUND TO TRUE
                       MOVE WS-ROUTE-NO TO WS-FOUND-NO
                   END-IF
               END-IF
           END-PERFORM
           IF WS-ROUTE-FOUND
               SET RT-IDX TO WS-FOUND-NO
           END-IF.

      * ONE ROUTE TEMPLATE AGAINST THE REQUEST PATH, SEGMENT BY
      * SEGMENT. CAPTURES INTO PP- AS IT GOES. IF THE ROUTE DOES NOT
      * MATCH, THE CAPTURES ARE THROWN AWAY BY SETTING PP-COUNT TO
      * ZERO, WHICH IS THE COBOL EQUIVALENT OF UNSAYING IT.
       2100-MATCH-PATH.
           MOVE RT-PATH(RT-IDX) TO WS-SPLIT-TEXT
           PERFORM 2900-SPLIT-PATH-INTO-SEGMENTS
           MOVE 0 TO PP-COUNT
           SET WS-PATH-MATCHES TO TRUE
           IF WS-REQ-IS-TOO-LONG
               SET WS-PATH-DIFFERS TO TRUE
           END-IF
           IF WS-SEG-COUNT NOT = WS-REQ-SEG-COUNT
               SET WS-PATH-DIFFERS TO TRUE
           END-IF
           PERFORM VARYING WS-SEG-IDX FROM 1 BY 1
                   UNTIL WS-SEG-IDX > WS-SEG-COUNT
                      OR WS-PATH-DIFFERS
               PERFORM 2200-MATCH-SEGMENT
           END-PERFORM
           IF WS-PATH-DIFFERS
               MOVE 0 TO PP-COUNT
           END-IF.

       2200-MATCH-SEGMENT.
           PERFORM 2300-CLASSIFY-TEMPLATE-SEGMENT
           EVALUATE TRUE
               WHEN WS-SEG-IS-PARAM
                   IF WS-REQ-SEG(WS-SEG-IDX) = SPACES
                       SET WS-PATH-DIFFERS TO TRUE
                   ELSE
                       PERFORM 2400-CAPTURE-PATH-PARAM
                   END-IF
               WHEN WS-SEG(WS-SEG-IDX) = WS-REQ-SEG(WS-SEG-IDX)
                   CONTINUE
               WHEN OTHER
                   SET WS-PATH-DIFFERS TO TRUE
           END-EVALUATE.

      * A TEMPLATE SEGMENT IS A PARAMETER IF IT LOOKS LIKE {NAME}.
      * ANYTHING ELSE IS A LITERAL AND MUST MATCH EXACTLY, WHICH IS
      * ALSO HOW MOST OF OUR CODE REVIEWS GO.
       2300-CLASSIFY-TEMPLATE-SEGMENT.
           SET WS-SEG-IS-LITERAL TO TRUE
           IF WS-SEG(WS-SEG-IDX)(1:1) = "{"
               COMPUTE WS-NAME-LEN = FUNCTION LENGTH(
                   FUNCTION TRIM(WS-SEG(WS-SEG-IDX) TRAILING))
               IF WS-NAME-LEN > 2
                   IF WS-SEG(WS-SEG-IDX)(WS-NAME-LEN:1) = "}"
                       SET WS-SEG-IS-PARAM TO TRUE
                   END-IF
               END-IF
           END-IF.

       2400-CAPTURE-PATH-PARAM.
           IF PP-COUNT < 10
               ADD 1 TO PP-COUNT
               SET PP-IDX TO PP-COUNT
               COMPUTE WS-NAME-SPAN = WS-NAME-LEN - 2
               MOVE WS-SEG(WS-SEG-IDX)(2:WS-NAME-SPAN)
                   TO PP-NAME(PP-IDX)
               MOVE WS-REQ-SEG(WS-SEG-IDX) TO PP-VALUE(PP-IDX)
           END-IF.

      *----------------------------------------------------------------*
      * 2900  SLASH SPLIT. ONE LEADING SLASH IS SKIPPED, ONE TRAILING  *
      * SLASH IS STRIPPED (FASTAPI DOES THIS, SO WE DO IT TOO).        *
      * THE ROOT PATH "/" YIELDS ZERO SEGMENTS. THIS IS NOT A BUG.     *
      *----------------------------------------------------------------*
       2900-SPLIT-PATH-INTO-SEGMENTS.
           SET WS-SPLIT-FITS TO TRUE
           MOVE 0 TO WS-SEG-COUNT
           MOVE 0 TO WS-SPLIT-LEN
           IF WS-SPLIT-TEXT NOT = SPACES
               COMPUTE WS-SPLIT-LEN = FUNCTION LENGTH(
                   FUNCTION TRIM(WS-SPLIT-TEXT TRAILING))
           END-IF
           IF WS-SPLIT-LEN > 1
               IF WS-SPLIT-TEXT(WS-SPLIT-LEN:1) = "/"
                   SUBTRACT 1 FROM WS-SPLIT-LEN
               END-IF
           END-IF
           MOVE 2 TO WS-SPLIT-PTR
           PERFORM UNTIL WS-SPLIT-PTR > WS-SPLIT-LEN
                      OR WS-SEG-COUNT = 32
               ADD 1 TO WS-SEG-COUNT
               UNSTRING WS-SPLIT-TEXT(1:WS-SPLIT-LEN)
                   DELIMITED BY "/"
                   INTO WS-SEG(WS-SEG-COUNT)
                   WITH POINTER WS-SPLIT-PTR
               END-UNSTRING
           END-PERFORM
           IF WS-SPLIT-PTR NOT > WS-SPLIT-LEN
               SET WS-SPLIT-OVERFLOW TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * 3000  A ROUTE WAS FOUND. PARSE THE QUERY, CHECK THE DECLARED   *
      * PARAMETERS, CHECK THE BODY, THEN EITHER REPORT 422 OR CALL     *
      * THE USER'S HANDLER AND HOPE FOR THE BEST.                      *
      *----------------------------------------------------------------*
       3000-PROCESS-ROUTE.
           CALL "QUERY-PARSE" USING HTTP-REQUEST REQUEST-PARAMS
           END-CALL
           PERFORM 3100-VALIDATE-DECLARED-PARAMS
           IF RT-BODY-SCHEMA(RT-IDX) NOT = SPACES
               PERFORM 4000-VALIDATE-BODY
           END-IF
           EVALUATE TRUE
               WHEN VE-COUNT > ZERO
                   PERFORM 4100-SEND-VALIDATION-ERROR
               WHEN OTHER
                   PERFORM 5000-DISPATCH-HANDLER
           END-EVALUATE.

       3100-VALIDATE-DECLARED-PARAMS.
           PERFORM VARYING RT-PRM-IDX FROM 1 BY 1
                   UNTIL RT-PRM-IDX > RT-PARAM-COUNT(RT-IDX)
               PERFORM 3110-VALIDATE-ONE-PARAM
           END-PERFORM.

      * EVERY DECLARED PARAMETER IS CHECKED, AND ALL THE ERRORS ARE
      * COLLECTED. FASTAPI DOES THE SAME, SO THE CLIENT GETS TO
      * DISCOVER ALL ITS MISTAKES AT ONCE, LIKE A TAX AUDIT.
       3110-VALIDATE-ONE-PARAM.
           MOVE RT-PRM-NAME(RT-IDX, RT-PRM-IDX) TO WS-CHK-NAME
           EVALUATE TRUE
               WHEN RT-PRM-IN-PATH(RT-IDX, RT-PRM-IDX)
                   PERFORM 3200-FIND-PATH-VALUE
                   IF WS-PARAM-PRESENT
                       MOVE "path" TO WS-CHK-LOC
                       MOVE PP-VALUE(PP-IDX) TO WS-CHK-VALUE
                       PERFORM 3300-CHECK-PARAM-TYPE
                   END-IF
               WHEN RT-PRM-IN-QUERY(RT-IDX, RT-PRM-IDX)
                   PERFORM 3400-FIND-QUERY-VALUE
                   EVALUATE TRUE
                       WHEN WS-PARAM-PRESENT
                           MOVE "query" TO WS-CHK-LOC
                           MOVE QP-VALUE(QP-IDX) TO WS-CHK-VALUE
                           PERFORM 3300-CHECK-PARAM-TYPE
                       WHEN RT-PRM-IS-REQUIRED(RT-IDX, RT-PRM-IDX)
                           PERFORM 3500-ADD-MISSING-ERROR
                       WHEN RT-PRM-DEFAULT(RT-IDX, RT-PRM-IDX)
                                NOT = SPACES
                           PERFORM 3600-INJECT-DEFAULT
                       WHEN OTHER
                           CONTINUE
                   END-EVALUATE
               WHEN OTHER
                   CONTINUE
           END-EVALUATE.

      * LOOK UP A PATH PARAMETER CAPTURED BY 2400. THE PP-COUNT TEST
      * IGNORES ENTRIES LEFT OVER FROM ROUTES THAT DID NOT MATCH.
       3200-FIND-PATH-VALUE.
           SET WS-PARAM-ABSENT TO TRUE
           SET PP-IDX TO 1
           SEARCH PP-ENTRY
               AT END
                   CONTINUE
               WHEN PP-IDX NOT > PP-COUNT
                AND PP-NAME(PP-IDX) = RT-PRM-NAME(RT-IDX, RT-PRM-IDX)
                   SET WS-PARAM-PRESENT TO TRUE
           END-SEARCH.

       3300-CHECK-PARAM-TYPE.
           EVALUATE TRUE
               WHEN RT-PRM-IS-INTEGER(RT-IDX, RT-PRM-IDX)
                   PERFORM 3310-CHECK-INTEGER-VALUE
                   IF WS-VALUE-BAD
                       MOVE "int_parsing" TO WS-ERR-TYPE
                       MOVE WS-MSG-INT-PARSE TO WS-ERR-MSG
                       PERFORM 3700-ADD-STRING-ERROR
                   END-IF
               WHEN RT-PRM-IS-NUMBER(RT-IDX, RT-PRM-IDX)
                   PERFORM 3320-CHECK-NUMBER-VALUE
                   IF WS-VALUE-BAD
                       MOVE "float_parsing" TO WS-ERR-TYPE
                       MOVE WS-MSG-FLOAT-PARSE TO WS-ERR-MSG
                       PERFORM 3700-ADD-STRING-ERROR
                   END-IF
               WHEN OTHER
                   CONTINUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * OPTIONAL MINUS, THEN DIGITS, AND NOTHING ELSE. PYTHON WOULD    *
      * ACCEPT " 42 " AND SO WOULD A PUNCHED CARD READER, BUT WE DO    *
      * NOT NEED TO BE THAT GENEROUS.                                  *
      *----------------------------------------------------------------*
       3310-CHECK-INTEGER-VALUE.
           SET WS-VALUE-BAD TO TRUE
           IF WS-CHK-VALUE NOT = SPACES
               PERFORM 3350-MEASURE-VALUE
               SET WS-VALUE-OK TO TRUE
               IF WS-CHK-START > WS-CHK-LEN
                   SET WS-VALUE-BAD TO TRUE
               END-IF
               PERFORM VARYING WS-CHK-POS FROM WS-CHK-START BY 1
                       UNTIL WS-CHK-POS > WS-CHK-LEN
                          OR WS-VALUE-BAD
                   IF WS-CHK-VALUE(WS-CHK-POS:1) IS NOT NUMERIC
                       SET WS-VALUE-BAD TO TRUE
                   END-IF
               END-PERFORM
           END-IF.

      * SAME AS THE INTEGER CHECK, PLUS ONE DECIMAL POINT AND AT LEAST
      * ONE DIGIT. NO EXPONENTS. IF YOU WANT 1E9 YOU CAN TYPE IT IN
      * FULL LIKE EVERYBODY ELSE.
       3320-CHECK-NUMBER-VALUE.
           SET WS-VALUE-BAD TO TRUE
           IF WS-CHK-VALUE NOT = SPACES
               PERFORM 3350-MEASURE-VALUE
               SET WS-VALUE-OK TO TRUE
               SET WS-DOT-NOT-SEEN TO TRUE
               MOVE 0 TO WS-DIGIT-COUNT
               PERFORM VARYING WS-CHK-POS FROM WS-CHK-START BY 1
                       UNTIL WS-CHK-POS > WS-CHK-LEN
                          OR WS-VALUE-BAD
                   EVALUATE TRUE
                       WHEN WS-CHK-VALUE(WS-CHK-POS:1) IS NUMERIC
                           ADD 1 TO WS-DIGIT-COUNT
                       WHEN WS-CHK-VALUE(WS-CHK-POS:1) = "."
                                AND WS-DOT-NOT-SEEN
                           SET WS-DOT-SEEN TO TRUE
                       WHEN OTHER
                           SET WS-VALUE-BAD TO TRUE
                   END-EVALUATE
               END-PERFORM
               IF WS-DIGIT-COUNT = ZERO
                   SET WS-VALUE-BAD TO TRUE
               END-IF
           END-IF.

       3350-MEASURE-VALUE.
           COMPUTE WS-CHK-LEN = FUNCTION LENGTH(
               FUNCTION TRIM(WS-CHK-VALUE TRAILING))
           MOVE 1 TO WS-CHK-START
           IF WS-CHK-VALUE(1:1) = "-"
               MOVE 2 TO WS-CHK-START
           END-IF.

      * LOOK UP A QUERY PARAMETER PARSED BY QUERY-PARSE. ENTRIES PAST
      * QP-COUNT ARE SPACES SINCE THE 1000 PARAGRAPH INITIALIZED THEM,
      * SO A PLAIN NAME COMPARE IS SAFE.
       3400-FIND-QUERY-VALUE.
           SET WS-PARAM-ABSENT TO TRUE
           SET QP-IDX TO 1
           SEARCH QP-ENTRY
               AT END
                   CONTINUE
               WHEN QP-NAME(QP-IDX) = RT-PRM-NAME(RT-IDX, RT-PRM-IDX)
                   SET WS-PARAM-PRESENT TO TRUE
           END-SEARCH.

       3500-ADD-MISSING-ERROR.
           MOVE "missing" TO WS-ERR-TYPE
           MOVE WS-MSG-FIELD-REQUIRED TO WS-ERR-MSG
           MOVE "query" TO WS-CHK-LOC
           MOVE SPACES TO WS-CHK-VALUE
           SET WS-ERR-INPUT-NULL TO TRUE
           PERFORM 3800-APPEND-VE-ENTRY.

      * A DEFAULT IS INJECTED AS IF THE CLIENT HAD TYPED IT. THE
      * HANDLER CANNOT TELL THE DIFFERENCE, WHICH IS THE WHOLE POINT
      * OF A DEFAULT.
       3600-INJECT-DEFAULT.
           IF QP-COUNT < 16
               ADD 1 TO QP-COUNT
               SET QP-IDX TO QP-COUNT
               MOVE RT-PRM-NAME(RT-IDX, RT-PRM-IDX) TO QP-NAME(QP-IDX)
               MOVE RT-PRM-DEFAULT(RT-IDX, RT-PRM-IDX)
                   TO QP-VALUE(QP-IDX)
           END-IF.

       3700-ADD-STRING-ERROR.
           SET WS-ERR-INPUT-STRING TO TRUE
           PERFORM 3800-APPEND-VE-ENTRY.

      * ADD ONE ENTRY TO THE 422 LEDGER. THE LEDGER HOLDS SIXTEEN
      * ENTRIES. A SEVENTEENTH MISTAKE IS SILENTLY DROPPED, WHICH IS
      * HOW THE ACCOUNTING DEPARTMENT ALSO HANDLES IT.
       3800-APPEND-VE-ENTRY.
           IF VE-COUNT < 16
               ADD 1 TO VE-COUNT
               SET VE-IDX TO VE-COUNT
               MOVE WS-ERR-TYPE TO VE-TYPE(VE-IDX)
               MOVE WS-CHK-LOC TO VE-LOC-1(VE-IDX)
               MOVE WS-CHK-NAME TO VE-LOC-2(VE-IDX)
               MOVE WS-ERR-MSG TO VE-MSG(VE-IDX)
               MOVE WS-CHK-VALUE TO VE-INPUT(VE-IDX)
               MOVE WS-ERR-INPUT-KIND TO VE-INPUT-KIND(VE-IDX)
           END-IF.

      *----------------------------------------------------------------*
      * 4000  BODY VALIDATION IS DELEGATED. WE ONLY HAND OVER THE      *
      * SCHEMA NAME AND THE LEDGER. THE SCHEMA PEOPLE HAVE THE HARD    *
      * JOB; WE HAVE THE FILING CABINET.                               *
      *----------------------------------------------------------------*
       4000-VALIDATE-BODY.
           CALL "BODY-VALIDATE" USING HTTP-REQUEST REQUEST-PARAMS
               SCHEMA-TABLE RT-BODY-SCHEMA(RT-IDX) VALIDATION-ERRORS
           END-CALL.

       4100-SEND-VALIDATION-ERROR.
           CALL "VALIDATION-RESPONSE" USING VALIDATION-ERRORS
               HTTP-RESPONSE
           END-CALL.

      *----------------------------------------------------------------*
      * 4500  INTERNAL ROUTES (OPENAPI, DOCS) GET THE WHOLE APP AND    *
      * ARE ALLOWED TO SEE THE ROUTE TABLE, WHICH IS A PRIVILEGE THAT *
      * USER HANDLERS DO NOT HAVE. THEY ARE NOT ASKED TO VALIDATE.   *
      *----------------------------------------------------------------*
       4500-CALL-INTERNAL.
           MOVE RT-HANDLER(RT-IDX) TO WS-HANDLER-NAME
           CALL WS-HANDLER-NAME
               USING APP-CONFIG ROUTE-TABLE SCHEMA-TABLE HTTP-RESPONSE
               ON EXCEPTION
                   PERFORM 9100-INTERNAL-ERROR
           END-CALL.

      *----------------------------------------------------------------*
      * 5000  DISPATCH TO THE USER HANDLER. THE HANDLER NAME IS KEPT   *
      * IN A PIC X(30) ITEM BECAUSE DYNAMIC CALL WANTS A DATA ITEM,    *
      * NOT A SUBSCRIPTED EXPRESSION, AND WE DO NOT ARGUE WITH IT.    *
      * IF THE PROGRAM IS NOT IN THE EXECUTABLE, CONTROL FALLS INTO   *
      * THE ON EXCEPTION BRANCH AND THE CLIENT GETS A 500.             *
      *----------------------------------------------------------------*
       5000-DISPATCH-HANDLER.
           IF RT-SUCCESS-STATUS(RT-IDX) = ZERO
               MOVE 200 TO RESP-STATUS
           ELSE
               MOVE RT-SUCCESS-STATUS(RT-IDX) TO RESP-STATUS
           END-IF
           MOVE RT-HANDLER(RT-IDX) TO WS-HANDLER-NAME
           CALL WS-HANDLER-NAME
               USING HTTP-REQUEST REQUEST-PARAMS HTTP-RESPONSE
               ON EXCEPTION
                   PERFORM 9100-INTERNAL-ERROR
           END-CALL.

      *----------------------------------------------------------------*
      * 6000  NO ROUTE. IF THE PATH WAS SEEN WITH ANOTHER METHOD IT IS *
      * A 405, OTHERWISE A 404. THE DISTINCTION IS LOST ON NOBODY BUT  *
      * THE CLIENT, WHO IS USUALLY ALSO LOST.                          *
      *----------------------------------------------------------------*
       6000-REJECT-NO-ROUTE.
           IF WS-PATH-WAS-SEEN
               MOVE 405 TO WS-EXC-STATUS
               MOVE "Method Not Allowed" TO WS-EXC-DETAIL
           ELSE
               MOVE 404 TO WS-EXC-STATUS
               MOVE "Not Found" TO WS-EXC-DETAIL
           END-IF
           PERFORM 9200-RAISE-HTTP-EXCEPTION.

      *----------------------------------------------------------------*
      * 9000  SHARED EXITS.                                            *
      *----------------------------------------------------------------*
       9100-INTERNAL-ERROR.
           MOVE 500 TO WS-EXC-STATUS
           MOVE "Internal Server Error" TO WS-EXC-DETAIL
           PERFORM 9200-RAISE-HTTP-EXCEPTION.

       9200-RAISE-HTTP-EXCEPTION.
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE
               WS-EXC-STATUS WS-EXC-DETAIL
           END-CALL.

       END PROGRAM ROUTER.

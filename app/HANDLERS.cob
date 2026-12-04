      *================================================================*
      * HANDLERS  -  THE PATH OPERATION FUNCTIONS OF THE INVENTORY API *
      * MIRRORS: @app.get / @app.post / @app.put / @app.delete in      *
      * main.py. Each PROGRAM-ID below is one decorator. Helpers at    *
      * the top (ITEM-KEY-FROM-PATH, ITEM-FROM-BODY, ITEM-TO-JSON)     *
      * are the "dependencies" and "response_model" of the tutorial,   *
      * written out by hand because nobody shipped Pydantic for COBOL. *
      * Handlers are reached through CALL RT-HANDLER, after ROUTER has *
      * already validated the parameters and the body.                 *
      *================================================================*

      *----------------------------------------------------------------*
      * ITEM-KEY-FROM-PATH  -  item_id PATH PARAMETER -> REPO-ITEM-ID  *
      * ROUTER HAS ALREADY CHECKED THE DIGITS. ANYTHING OUT OF RANGE   *
      * (NEGATIVE, ZERO, OR TOO BIG FOR PIC 9(9)) BECOMES 0, WHICH IS  *
      * NEVER A VALID KEY, SO THE LOOKUP FALLS THROUGH TO 404 HONESTLY.*
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. ITEM-KEY-FROM-PATH.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-CANDIDATE                PIC S9(18).
       LINKAGE SECTION.
       COPY REQPARAM.
       COPY REPOREQ.
       PROCEDURE DIVISION USING REQUEST-PARAMS REPO-REQUEST.
       0000-MAIN.
           MOVE ZERO TO REPO-ITEM-ID
           SET PP-IDX TO 1
           SEARCH PP-ENTRY
               AT END CONTINUE
               WHEN PP-NAME(PP-IDX) = "item_id"
                   PERFORM 1000-CONVERT-ID
           END-SEARCH
           GOBACK.

       1000-CONVERT-ID.
           COMPUTE WS-CANDIDATE = FUNCTION NUMVAL(PP-VALUE(PP-IDX))
               ON SIZE ERROR
                   MOVE ZERO TO WS-CANDIDATE
           END-COMPUTE
           IF WS-CANDIDATE >= 1 AND WS-CANDIDATE <= 999999999
               MOVE WS-CANDIDATE TO REPO-ITEM-ID
           END-IF.

       END PROGRAM ITEM-KEY-FROM-PATH.

      *----------------------------------------------------------------*
      * ITEM-FROM-BODY  -  VALIDATED BF-ENTRY LIST -> ITEM-RECORD      *
      * BODY-VALIDATE HAS ALREADY ENFORCED THE SCHEMA (REQUIRED NAME   *
      * AND PRICE, TYPES, MAXLENGTH). THIS PROGRAM ONLY TRANSLATES.    *
      * ABSENT OPTIONAL FIELDS STAY FLAGGED AS NULL, LIKE PYDANTIC'S   *
      * None.                                                          *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. ITEM-FROM-BODY.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       LINKAGE SECTION.
       COPY REQPARAM.
       COPY ITEMREC REPLACING LEADING ==ITEM-== BY ==LS-ITEM-==.
       PROCEDURE DIVISION USING REQUEST-PARAMS LS-ITEM-RECORD.
       0000-MAIN.
           INITIALIZE LS-ITEM-RECORD
           SET LS-ITEM-DESC-IS-NULL TO TRUE
           SET LS-ITEM-TAX-IS-NULL TO TRUE
           PERFORM 1000-TAKE-ONE-FIELD
               VARYING BF-IDX FROM 1 BY 1
               UNTIL BF-IDX > BF-COUNT
           GOBACK.

       1000-TAKE-ONE-FIELD.
           EVALUATE BF-NAME(BF-IDX)
               WHEN "name"
                   MOVE BF-VALUE(BF-IDX) TO LS-ITEM-NAME
               WHEN "description"
                   IF BF-IS-NULL(BF-IDX)
                       SET LS-ITEM-DESC-IS-NULL TO TRUE
                   ELSE
                       SET LS-ITEM-DESC-IS-SET TO TRUE
                       MOVE BF-VALUE(BF-IDX) TO LS-ITEM-DESC
                   END-IF
               WHEN "price"
                   COMPUTE LS-ITEM-PRICE =
                       FUNCTION NUMVAL(BF-VALUE(BF-IDX))
               WHEN "tax"
                   IF BF-IS-NULL(BF-IDX)
                       SET LS-ITEM-TAX-IS-NULL TO TRUE
                   ELSE
                       SET LS-ITEM-TAX-IS-SET TO TRUE
                       COMPUTE LS-ITEM-TAX =
                           FUNCTION NUMVAL(BF-VALUE(BF-IDX))
                   END-IF
               WHEN OTHER
                   CONTINUE
           END-EVALUATE.

       END PROGRAM ITEM-FROM-BODY.

      *----------------------------------------------------------------*
      * ITEM-TO-JSON  -  ITEM-RECORD -> JSON OBJECT MEMBERS            *
      * WRITES THE MEMBERS ONLY. THE CALLER OPENS AND CLOSES THE       *
      * OBJECT, SO THAT A HANDLER CAN ADD EXTRA KEYS (SEE READ-ITEM'S  *
      * "q"). MIRRORS THE JSON SHAPE OF THE TUTORIAL'S Item MODEL PLUS *
      * THE item_id ASSIGNED BY THE FILE.                              *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. ITEM-TO-JSON.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       LINKAGE SECTION.
       COPY ITEMREC REPLACING LEADING ==ITEM-== BY ==LS-ITEM-==.
       COPY JSONBUF.
       PROCEDURE DIVISION USING LS-ITEM-RECORD JSON-BUFFER.
       0000-MAIN.
           PERFORM 1000-WRITE-ITEM-ID
           PERFORM 2000-WRITE-NAME
           PERFORM 3000-WRITE-DESCRIPTION
           PERFORM 4000-WRITE-PRICE
           PERFORM 5000-WRITE-TAX
           GOBACK.

       1000-WRITE-ITEM-ID.
           MOVE "item_id" TO JB-KEY
           MOVE LS-ITEM-ID TO JB-NUM
           SET JB-OP-INTEGER TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER.

       2000-WRITE-NAME.
           MOVE "name" TO JB-KEY
           MOVE LS-ITEM-NAME TO JB-VAL
           MOVE ZERO TO JB-VAL-LEN
           SET JB-OP-STRING TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER.

       3000-WRITE-DESCRIPTION.
           MOVE "description" TO JB-KEY
           IF LS-ITEM-DESC-IS-NULL
               SET JB-OP-NULL TO TRUE
           ELSE
               MOVE LS-ITEM-DESC TO JB-VAL
               MOVE ZERO TO JB-VAL-LEN
               SET JB-OP-STRING TO TRUE
           END-IF
           CALL "JSON-WRITER" USING JSON-BUFFER.

       4000-WRITE-PRICE.
           MOVE "price" TO JB-KEY
           MOVE LS-ITEM-PRICE TO JB-NUM
           SET JB-OP-NUMBER TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER.

       5000-WRITE-TAX.
           MOVE "tax" TO JB-KEY
           IF LS-ITEM-TAX-IS-NULL
               SET JB-OP-NULL TO TRUE
           ELSE
               MOVE LS-ITEM-TAX TO JB-NUM
               SET JB-OP-NUMBER TO TRUE
           END-IF
           CALL "JSON-WRITER" USING JSON-BUFFER.

       END PROGRAM ITEM-TO-JSON.

      *----------------------------------------------------------------*
      * READ-ROOT  -  @app.get("/")                                    *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. READ-ROOT.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY JSONBUF.
       LINKAGE SECTION.
       COPY HTTPREQ.
       COPY REQPARAM.
       COPY HTTPRESP.
       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS
                                 HTTP-RESPONSE.
       0000-MAIN.
           SET JB-OP-RESET TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-BEGIN TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE "message" TO JB-KEY
           MOVE "Hello World" TO JB-VAL
           MOVE ZERO TO JB-VAL-LEN
           SET JB-OP-STRING TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-END TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE
           GOBACK.

       END PROGRAM READ-ROOT.

      *----------------------------------------------------------------*
      * HEALTH-CHECK  -  @app.get("/health")                           *
      * THE TIMESTAMP COMES FROM FUNCTION CURRENT-DATE, WHICH RETURNS  *
      * YYYYMMDDHHMMSShh+HHMM. WE REFORMAT IT AS ISO 8601 BECAUSE THE  *
      * PYTHON SIDE WOULD HAVE DONE THE SAME.                          *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. HEALTH-CHECK.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY JSONBUF.
       01  WS-NOW                      PIC X(21).
       01  WS-TIMESTAMP                PIC X(32).
       LINKAGE SECTION.
       COPY HTTPREQ.
       COPY REQPARAM.
       COPY HTTPRESP.
       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS
                                 HTTP-RESPONSE.
       0000-MAIN.
           PERFORM 1000-BUILD-TIMESTAMP
           SET JB-OP-RESET TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-BEGIN TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE "status" TO JB-KEY
           MOVE "ok" TO JB-VAL
           MOVE ZERO TO JB-VAL-LEN
           SET JB-OP-STRING TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE "runtime" TO JB-KEY
           MOVE "GnuCOBOL" TO JB-VAL
           MOVE ZERO TO JB-VAL-LEN
           SET JB-OP-STRING TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE "mainframe" TO JB-KEY
           MOVE "operational" TO JB-VAL
           MOVE ZERO TO JB-VAL-LEN
           SET JB-OP-STRING TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE "checked_at" TO JB-KEY
           MOVE WS-TIMESTAMP TO JB-VAL
           MOVE ZERO TO JB-VAL-LEN
           SET JB-OP-STRING TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-END TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE
           GOBACK.

       1000-BUILD-TIMESTAMP.
           MOVE FUNCTION CURRENT-DATE TO WS-NOW
           MOVE SPACES TO WS-TIMESTAMP
           STRING WS-NOW(1:4) "-" WS-NOW(5:2) "-" WS-NOW(7:2)
                  "T" WS-NOW(9:2) ":" WS-NOW(11:2) ":" WS-NOW(13:2)
                  WS-NOW(17:1) WS-NOW(18:2) ":" WS-NOW(20:2)
                  DELIMITED BY SIZE
                  INTO WS-TIMESTAMP
           END-STRING.

       END PROGRAM HEALTH-CHECK.

      *----------------------------------------------------------------*
      * LIST-ITEMS  -  @app.get("/items/")                             *
      * QUERY PARAMETERS skip AND limit (DEFAULTS 0 AND 10, FILLED IN  *
      * BY ROUTER). LIMIT IS CAPPED AT 100 BECAUSE THE TABLE SAYS SO.  *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. LIST-ITEMS.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY JSONBUF.
       COPY ITEMREC.
       COPY REPOREQ.
       COPY REPOLIST.
       01  WS-SKIP                     PIC 9(9).
       01  WS-LIMIT                    PIC 9(3).
       01  WS-WORK                     PIC S9(9).
       01  WS-EXC-STATUS               PIC 9(3).
       01  WS-EXC-DETAIL               PIC X(256).
       LINKAGE SECTION.
       COPY HTTPREQ.
       COPY REQPARAM.
       COPY HTTPRESP.
       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS
                                 HTTP-RESPONSE.
       0000-MAIN.
           MOVE ZERO TO WS-SKIP
           MOVE 10 TO WS-LIMIT
           PERFORM 1000-FIND-SKIP
           PERFORM 1100-FIND-LIMIT
           MOVE WS-SKIP TO REPO-SKIP
           MOVE WS-LIMIT TO REPO-LIMIT
           SET REPO-OP-LIST TO TRUE
           CALL "ITEM-REPOSITORY" USING REPO-REQUEST ITEM-RECORD
                                        REPO-LIST
           EVALUATE TRUE
               WHEN REPO-OK
                   PERFORM 2000-RENDER-LIST
               WHEN OTHER
                   PERFORM 8100-SERVER-ERROR
           END-EVALUATE
           GOBACK.

       1000-FIND-SKIP.
           SET QP-IDX TO 1
           SEARCH QP-ENTRY
               AT END CONTINUE
               WHEN QP-NAME(QP-IDX) = "skip"
                   COMPUTE WS-WORK = FUNCTION NUMVAL(QP-VALUE(QP-IDX))
                   IF WS-WORK >= 0
                       MOVE WS-WORK TO WS-SKIP
                   END-IF
           END-SEARCH.

       1100-FIND-LIMIT.
           SET QP-IDX TO 1
           SEARCH QP-ENTRY
               AT END CONTINUE
               WHEN QP-NAME(QP-IDX) = "limit"
                   COMPUTE WS-WORK = FUNCTION NUMVAL(QP-VALUE(QP-IDX))
                   IF WS-WORK >= 0 AND WS-WORK <= 100
                       MOVE WS-WORK TO WS-LIMIT
                   END-IF
                   IF WS-WORK > 100
                       MOVE 100 TO WS-LIMIT
                   END-IF
           END-SEARCH.

       2000-RENDER-LIST.
           SET JB-OP-RESET TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-ARR-BEGIN TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           PERFORM 2100-RENDER-ONE-ITEM
               VARYING RL-IDX FROM 1 BY 1
               UNTIL RL-IDX > RL-COUNT
           MOVE SPACES TO JB-KEY
           SET JB-OP-ARR-END TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE.

       2100-RENDER-ONE-ITEM.
           MOVE RL-ENTRY(RL-IDX) TO ITEM-RECORD
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-BEGIN TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "ITEM-TO-JSON" USING ITEM-RECORD JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-END TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER.

       8100-SERVER-ERROR.
           MOVE 500 TO WS-EXC-STATUS
           MOVE "Internal Server Error" TO WS-EXC-DETAIL
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE WS-EXC-STATUS
               WS-EXC-DETAIL.

       END PROGRAM LIST-ITEMS.

      *----------------------------------------------------------------*
      * READ-ITEM  -  @app.get("/items/{item_id}")                     *
      * OPTIONAL QUERY q IS ECHOED BACK ONLY WHEN THE CLIENT SENT IT,  *
      * EXACTLY AS THE TUTORIAL DOES.                                  *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. READ-ITEM.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY JSONBUF.
       COPY ITEMREC.
       COPY REPOREQ.
       COPY REPOLIST.
       01  WS-Q-FLAG                   PIC X.
           88  WS-Q-IS-PRESENT             VALUE "Y".
           88  WS-Q-IS-ABSENT              VALUE "N".
       01  WS-Q-VALUE                  PIC X(256).
       01  WS-EXC-STATUS               PIC 9(3).
       01  WS-EXC-DETAIL               PIC X(256).
       LINKAGE SECTION.
       COPY HTTPREQ.
       COPY REQPARAM.
       COPY HTTPRESP.
       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS
                                 HTTP-RESPONSE.
       0000-MAIN.
           SET WS-Q-IS-ABSENT TO TRUE
           PERFORM 1000-FIND-QUERY-Q
           CALL "ITEM-KEY-FROM-PATH" USING REQUEST-PARAMS REPO-REQUEST
           SET REPO-OP-READ TO TRUE
           CALL "ITEM-REPOSITORY" USING REPO-REQUEST ITEM-RECORD
                                        REPO-LIST
           EVALUATE TRUE
               WHEN REPO-OK
                   PERFORM 2000-RENDER-ITEM
               WHEN REPO-NOT-FOUND
                   PERFORM 8000-ITEM-NOT-FOUND
               WHEN OTHER
                   PERFORM 8100-SERVER-ERROR
           END-EVALUATE
           GOBACK.

       1000-FIND-QUERY-Q.
           SET QP-IDX TO 1
           SEARCH QP-ENTRY
               AT END CONTINUE
               WHEN QP-NAME(QP-IDX) = "q"
                   SET WS-Q-IS-PRESENT TO TRUE
                   MOVE QP-VALUE(QP-IDX) TO WS-Q-VALUE
           END-SEARCH.

       2000-RENDER-ITEM.
           SET JB-OP-RESET TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-BEGIN TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "ITEM-TO-JSON" USING ITEM-RECORD JSON-BUFFER
           IF WS-Q-IS-PRESENT
               MOVE "q" TO JB-KEY
               MOVE WS-Q-VALUE TO JB-VAL
               MOVE ZERO TO JB-VAL-LEN
               SET JB-OP-STRING TO TRUE
               CALL "JSON-WRITER" USING JSON-BUFFER
           END-IF
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-END TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE.

       8000-ITEM-NOT-FOUND.
           MOVE 404 TO WS-EXC-STATUS
           MOVE "Item not found" TO WS-EXC-DETAIL
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE WS-EXC-STATUS
               WS-EXC-DETAIL.

       8100-SERVER-ERROR.
           MOVE 500 TO WS-EXC-STATUS
           MOVE "Internal Server Error" TO WS-EXC-DETAIL
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE WS-EXC-STATUS
               WS-EXC-DETAIL.

       END PROGRAM READ-ITEM.

      *----------------------------------------------------------------*
      * CREATE-ITEM  -  @app.post("/items/", status_code=201)          *
      * THE ID IS ASSIGNED BY ITEM-REPOSITORY (MAX + 1). THE 201 IS    *
      * ALREADY IN RESP-STATUS, PUT THERE BY ROUTER.                   *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CREATE-ITEM.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY JSONBUF.
       COPY ITEMREC.
       COPY REPOREQ.
       COPY REPOLIST.
       01  WS-EXC-STATUS               PIC 9(3).
       01  WS-EXC-DETAIL               PIC X(256).
       LINKAGE SECTION.
       COPY HTTPREQ.
       COPY REQPARAM.
       COPY HTTPRESP.
       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS
                                 HTTP-RESPONSE.
       0000-MAIN.
           CALL "ITEM-FROM-BODY" USING REQUEST-PARAMS ITEM-RECORD
           SET REPO-OP-CREATE TO TRUE
           CALL "ITEM-REPOSITORY" USING REPO-REQUEST ITEM-RECORD
                                        REPO-LIST
           EVALUATE TRUE
               WHEN REPO-OK
                   PERFORM 2000-RENDER-ITEM
               WHEN OTHER
                   PERFORM 8100-SERVER-ERROR
           END-EVALUATE
           GOBACK.

       2000-RENDER-ITEM.
           SET JB-OP-RESET TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-BEGIN TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "ITEM-TO-JSON" USING ITEM-RECORD JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-END TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE.

       8100-SERVER-ERROR.
           MOVE 500 TO WS-EXC-STATUS
           MOVE "Internal Server Error" TO WS-EXC-DETAIL
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE WS-EXC-STATUS
               WS-EXC-DETAIL.

       END PROGRAM CREATE-ITEM.

      *----------------------------------------------------------------*
      * UPDATE-ITEM  -  @app.put("/items/{item_id}")                   *
      * FULL REPLACEMENT, NOT A PATCH. OMITTED OPTIONAL FIELDS BECOME  *
      * NULL, AS IN PYDANTIC WITHOUT exclude_unset.                    *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. UPDATE-ITEM.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY JSONBUF.
       COPY ITEMREC.
       COPY REPOREQ.
       COPY REPOLIST.
       01  WS-EXC-STATUS               PIC 9(3).
       01  WS-EXC-DETAIL               PIC X(256).
       LINKAGE SECTION.
       COPY HTTPREQ.
       COPY REQPARAM.
       COPY HTTPRESP.
       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS
                                 HTTP-RESPONSE.
       0000-MAIN.
           CALL "ITEM-KEY-FROM-PATH" USING REQUEST-PARAMS REPO-REQUEST
           CALL "ITEM-FROM-BODY" USING REQUEST-PARAMS ITEM-RECORD
           SET REPO-OP-UPDATE TO TRUE
           CALL "ITEM-REPOSITORY" USING REPO-REQUEST ITEM-RECORD
                                        REPO-LIST
           EVALUATE TRUE
               WHEN REPO-OK
                   PERFORM 2000-RENDER-ITEM
               WHEN REPO-NOT-FOUND
                   PERFORM 8000-ITEM-NOT-FOUND
               WHEN OTHER
                   PERFORM 8100-SERVER-ERROR
           END-EVALUATE
           GOBACK.

       2000-RENDER-ITEM.
           SET JB-OP-RESET TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-BEGIN TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "ITEM-TO-JSON" USING ITEM-RECORD JSON-BUFFER
           MOVE SPACES TO JB-KEY
           SET JB-OP-OBJ-END TO TRUE
           CALL "JSON-WRITER" USING JSON-BUFFER
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE.

       8000-ITEM-NOT-FOUND.
           MOVE 404 TO WS-EXC-STATUS
           MOVE "Item not found" TO WS-EXC-DETAIL
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE WS-EXC-STATUS
               WS-EXC-DETAIL.

       8100-SERVER-ERROR.
           MOVE 500 TO WS-EXC-STATUS
           MOVE "Internal Server Error" TO WS-EXC-DETAIL
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE WS-EXC-STATUS
               WS-EXC-DETAIL.

       END PROGRAM UPDATE-ITEM.

      *----------------------------------------------------------------*
      * DELETE-ITEM  -  @app.delete("/items/{item_id}", status=204)   *
      * NO BODY. THE 204 IS ALREADY IN RESP-STATUS. THE SERVER OMITS   *
      * THE BODY ON 204, BUT WE ZERO THE LENGTH TOO, FOR GOOD MEASURE. *
      *----------------------------------------------------------------*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. DELETE-ITEM.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY ITEMREC.
       COPY REPOREQ.
       COPY REPOLIST.
       01  WS-EXC-STATUS               PIC 9(3).
       01  WS-EXC-DETAIL               PIC X(256).
       LINKAGE SECTION.
       COPY HTTPREQ.
       COPY REQPARAM.
       COPY HTTPRESP.
       PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS
                                 HTTP-RESPONSE.
       0000-MAIN.
           CALL "ITEM-KEY-FROM-PATH" USING REQUEST-PARAMS REPO-REQUEST
           SET REPO-OP-DELETE TO TRUE
           CALL "ITEM-REPOSITORY" USING REPO-REQUEST ITEM-RECORD
                                        REPO-LIST
           EVALUATE TRUE
               WHEN REPO-OK
                   MOVE ZERO TO RESP-BODY-LEN
               WHEN REPO-NOT-FOUND
                   PERFORM 8000-ITEM-NOT-FOUND
               WHEN OTHER
                   PERFORM 8100-SERVER-ERROR
           END-EVALUATE
           GOBACK.

       8000-ITEM-NOT-FOUND.
           MOVE 404 TO WS-EXC-STATUS
           MOVE "Item not found" TO WS-EXC-DETAIL
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE WS-EXC-STATUS
               WS-EXC-DETAIL.

       8100-SERVER-ERROR.
           MOVE 500 TO WS-EXC-STATUS
           MOVE "Internal Server Error" TO WS-EXC-DETAIL
           CALL "HTTP-EXCEPTION" USING HTTP-RESPONSE WS-EXC-STATUS
               WS-EXC-DETAIL.

       END PROGRAM DELETE-ITEM.

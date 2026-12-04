      *================================================================*
      * ITEM-REPOSITORY  -  DATA ACCESS OBJECT FOR THE ITEMS FILE      *
      * MIRRORS: the SQLAlchemy session and the items table of a      *
      * FastAPI app. The table is an ORGANIZATION IS INDEXED file      *
      * keyed on ITEM-ID. It replaces the Postgres you would have      *
      * set up in a sensible shop. Opened I-O and closed on every      *
      * call, the way a batch job never learned the word "pool".       *
      * FASTCOBOL_DB OVERRIDES THE FILE NAME (DEFAULT items.dat).      *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. ITEM-REPOSITORY.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT ITEM-FILE ASSIGN TO DYNAMIC WS-DB-PATH
               ORGANIZATION IS INDEXED
               ACCESS MODE IS DYNAMIC
               RECORD KEY IS ITEM-ID
               FILE STATUS IS WS-FILE-STATUS.
       DATA DIVISION.
       FILE SECTION.
       FD  ITEM-FILE.
       COPY ITEMREC.
       WORKING-STORAGE SECTION.
       01  WS-DB-PATH                  PIC X(256).
       01  WS-ENV-VALUE                PIC X(256).
       01  WS-FILE-STATUS              PIC XX.
           88  FS-OK                       VALUES "00" "02" "05".
           88  FS-NOT-FOUND                VALUE "35".
           88  FS-NO-RECORD                VALUE "23".
           88  FS-AT-END                   VALUE "10".
       01  WS-DB-STATE                 PIC X.
           88  WS-DB-OPENED                VALUE "Y".
           88  WS-DB-CLOSED                VALUE "N".
       01  WS-ROW-EOF                  PIC X.
           88  WS-ROWS-EXHAUSTED           VALUE "Y".
           88  WS-ROWS-REMAIN              VALUE "N".
       01  WS-SEEN                     PIC 9(9) COMP.
       01  WS-MAX-ID                   PIC 9(9) COMP.
       01  WS-NEXT-ID                  PIC 9(9).
       LINKAGE SECTION.
       COPY REPOREQ.
       COPY ITEMREC REPLACING LEADING ==ITEM-== BY ==LS-ITEM-==.
       COPY REPOLIST.
       PROCEDURE DIVISION USING REPO-REQUEST LS-ITEM-RECORD REPO-LIST.
      *----------------------------------------------------------------*
      * 0000  MAIN LINE. PESSIMISTIC: THE RESULT IS "E" UNTIL PROVEN   *
      * OTHERWISE, LIKE EVERY AUDITOR SINCE 1962.                      *
      *----------------------------------------------------------------*
       0000-MAIN.
           SET REPO-IO-ERROR TO TRUE
           SET WS-DB-CLOSED TO TRUE
           MOVE ZERO TO RL-COUNT
           PERFORM 1000-OPEN-DATABASE
           IF WS-DB-OPENED
               PERFORM 2000-DISPATCH
               PERFORM 9000-CLOSE-DATABASE
           END-IF
           GOBACK.

      *----------------------------------------------------------------*
      * 1000  OPEN THE FILE. A MISSING FILE (STATUS 35) IS CREATED     *
      * EMPTY, BECAUSE NOBODY IN OPERATIONS EVER RUNS A DDL SCRIPT.    *
      *----------------------------------------------------------------*
       1000-OPEN-DATABASE.
           PERFORM 1100-RESOLVE-DB-PATH
           OPEN I-O ITEM-FILE
           IF FS-NOT-FOUND
               PERFORM 1200-CREATE-DATABASE
           END-IF
           IF FS-OK
               SET WS-DB-OPENED TO TRUE
           END-IF.

       1100-RESOLVE-DB-PATH.
           MOVE SPACES TO WS-ENV-VALUE
           ACCEPT WS-ENV-VALUE FROM ENVIRONMENT "FASTCOBOL_DB"
           IF WS-ENV-VALUE = SPACES
               MOVE "items.dat" TO WS-DB-PATH
           ELSE
               MOVE WS-ENV-VALUE TO WS-DB-PATH
           END-IF.

       1200-CREATE-DATABASE.
           OPEN OUTPUT ITEM-FILE
           CLOSE ITEM-FILE
           OPEN I-O ITEM-FILE.

      *----------------------------------------------------------------*
      * 2000  ONE OPERATION PER CALL, SELECTED BY THE 88-LEVEL CODE.   *
      *----------------------------------------------------------------*
       2000-DISPATCH.
           EVALUATE TRUE
               WHEN REPO-OP-READ
                   PERFORM 2100-READ-ITEM
               WHEN REPO-OP-CREATE
                   PERFORM 2200-CREATE-ITEM
               WHEN REPO-OP-UPDATE
                   PERFORM 2300-UPDATE-ITEM
               WHEN REPO-OP-DELETE
                   PERFORM 2400-DELETE-ITEM
               WHEN REPO-OP-LIST
                   PERFORM 2500-LIST-ITEMS
               WHEN OTHER
                   SET REPO-IO-ERROR TO TRUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2100  READ BY KEY. "SELECT ... WHERE id = ?" WITH MORE PAPER.  *
      *----------------------------------------------------------------*
       2100-READ-ITEM.
           MOVE REPO-ITEM-ID TO ITEM-ID
           READ ITEM-FILE
           EVALUATE TRUE
               WHEN FS-OK
                   MOVE ITEM-RECORD TO LS-ITEM-RECORD
                   SET REPO-OK TO TRUE
               WHEN FS-NO-RECORD
                   SET REPO-NOT-FOUND TO TRUE
               WHEN OTHER
                   SET REPO-IO-ERROR TO TRUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2200  CREATE. THE NEW KEY IS MAX(ITEM-ID) + 1, FOUND BY A FULL *
      * SEQUENTIAL SCAN. A SEQUENCE OBJECT WOULD BE MORE MODERN, BUT   *
      * THE SCAN IS MORE AUDITABLE.                                    *
      *----------------------------------------------------------------*
       2200-CREATE-ITEM.
           PERFORM 2210-FIND-NEXT-ID
           MOVE LS-ITEM-RECORD TO ITEM-RECORD
           MOVE WS-NEXT-ID TO ITEM-ID
           WRITE ITEM-RECORD
           PERFORM 2900-CHECK-WRITE-STATUS
           IF REPO-OK
               MOVE ITEM-RECORD TO LS-ITEM-RECORD
           END-IF.

       2210-FIND-NEXT-ID.
           MOVE ZERO TO WS-MAX-ID
           MOVE ZERO TO ITEM-ID
           START ITEM-FILE KEY IS NOT LESS THAN ITEM-ID
           SET WS-ROWS-REMAIN TO TRUE
           IF NOT FS-OK
               SET WS-ROWS-EXHAUSTED TO TRUE
           END-IF
           PERFORM 2220-SCAN-ONE-ROW
               UNTIL WS-ROWS-EXHAUSTED
           COMPUTE WS-NEXT-ID = WS-MAX-ID + 1.

       2220-SCAN-ONE-ROW.
           READ ITEM-FILE NEXT RECORD
           IF FS-OK
               IF ITEM-ID > WS-MAX-ID
                   MOVE ITEM-ID TO WS-MAX-ID
               END-IF
           ELSE
               SET WS-ROWS-EXHAUSTED TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * 2300  UPDATE = READ THEN REWRITE. THE REWRITE NEEDS THE RECORD *
      * THAT THE READ JUST POSITIONED, HENCE THE TWO STEPS.            *
      *----------------------------------------------------------------*
       2300-UPDATE-ITEM.
           MOVE REPO-ITEM-ID TO ITEM-ID
           READ ITEM-FILE
           EVALUATE TRUE
               WHEN FS-OK
                   MOVE LS-ITEM-RECORD TO ITEM-RECORD
                   MOVE REPO-ITEM-ID TO ITEM-ID
                   REWRITE ITEM-RECORD
                   PERFORM 2900-CHECK-WRITE-STATUS
                   IF REPO-OK
                       MOVE ITEM-RECORD TO LS-ITEM-RECORD
                   END-IF
               WHEN FS-NO-RECORD
                   SET REPO-NOT-FOUND TO TRUE
               WHEN OTHER
                   SET REPO-IO-ERROR TO TRUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2400  DELETE. THERE IS NO SOFT DELETE. THERE NEVER WAS.        *
      *----------------------------------------------------------------*
       2400-DELETE-ITEM.
           MOVE REPO-ITEM-ID TO ITEM-ID
           READ ITEM-FILE
           EVALUATE TRUE
               WHEN FS-OK
                   DELETE ITEM-FILE RECORD
                   PERFORM 2900-CHECK-WRITE-STATUS
               WHEN FS-NO-RECORD
                   SET REPO-NOT-FOUND TO TRUE
               WHEN OTHER
                   SET REPO-IO-ERROR TO TRUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2500  LIST = START AT THE LOW KEY, THEN READ NEXT, SKIPPING    *
      * REPO-SKIP ROWS AND STOPPING AT REPO-LIMIT (OR 100, THE TABLE   *
      * SIZE). THE SAME AS OFFSET/LIMIT, WITHOUT THE SQL.              *
      *----------------------------------------------------------------*
       2500-LIST-ITEMS.
           MOVE ZERO TO WS-SEEN
           MOVE ZERO TO ITEM-ID
           START ITEM-FILE KEY IS NOT LESS THAN ITEM-ID
           SET WS-ROWS-REMAIN TO TRUE
           IF NOT FS-OK
               SET WS-ROWS-EXHAUSTED TO TRUE
           END-IF
           PERFORM 2510-FETCH-ONE-ROW
               UNTIL WS-ROWS-EXHAUSTED
                  OR RL-COUNT >= REPO-LIMIT
                  OR RL-COUNT >= 100
           SET REPO-OK TO TRUE.

       2510-FETCH-ONE-ROW.
           READ ITEM-FILE NEXT RECORD
           IF FS-OK
               ADD 1 TO WS-SEEN
               IF WS-SEEN > REPO-SKIP
                   ADD 1 TO RL-COUNT
                   SET RL-IDX TO RL-COUNT
                   MOVE ITEM-RECORD TO RL-ENTRY(RL-IDX)
               END-IF
           ELSE
               SET WS-ROWS-EXHAUSTED TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * 2900  SHARED CHECK AFTER WRITE / REWRITE / DELETE.             *
      *----------------------------------------------------------------*
       2900-CHECK-WRITE-STATUS.
           IF FS-OK
               SET REPO-OK TO TRUE
           ELSE
               SET REPO-IO-ERROR TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * 9000  CLOSE. EVERY OPEN IS PAIRED WITH A CLOSE. ALWAYS.        *
      *----------------------------------------------------------------*
       9000-CLOSE-DATABASE.
           CLOSE ITEM-FILE
           SET WS-DB-CLOSED TO TRUE.

       END PROGRAM ITEM-REPOSITORY.

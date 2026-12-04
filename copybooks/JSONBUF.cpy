      *================================================================*
      * JSONBUF  -  JSON WRITER WORK AREA                              *
      * EQUIVALENT OF: fastapi.encoders.jsonable_encoder               *
      * USAGE:                                                         *
      *     SET JB-OP-RESET TO TRUE        CALL "JSON-WRITER" USING .. *
      *     MOVE SPACES TO JB-KEY                                      *
      *     SET JB-OP-OBJ-BEGIN TO TRUE    CALL "JSON-WRITER" USING .. *
      *     MOVE "name" TO JB-KEY  MOVE WS-NAME TO JB-VAL              *
      *     SET JB-OP-STRING TO TRUE       CALL "JSON-WRITER" USING .. *
      *     SET JB-OP-OBJ-END TO TRUE      CALL "JSON-WRITER" USING .. *
      * JB-KEY = SPACES MEANS "NO KEY" (ROOT VALUE OR ARRAY ELEMENT).  *
      * JB-VAL IS TRIMMED OF TRAILING SPACES UNLESS JB-VAL-LEN > 0.    *
      * STRING VALUES ARE JSON-ESCAPED BY THE WRITER. RAW IS VERBATIM. *
      * INTEGER WRITES THE INTEGER PART OF JB-NUM, NUMBER WRITES JB-NUM*
      * WITH NO LEADING ZEROS AND NO TRAILING DECIMAL ZEROS.           *
      * BOOLEAN WRITES true IF JB-TRUE ELSE false.                     *
      *================================================================*
       01  JSON-BUFFER.
           05  JB-OP                   PIC X(2).
               88  JB-OP-RESET             VALUE "RS".
               88  JB-OP-OBJ-BEGIN         VALUE "OB".
               88  JB-OP-OBJ-END           VALUE "OE".
               88  JB-OP-ARR-BEGIN         VALUE "AB".
               88  JB-OP-ARR-END           VALUE "AE".
               88  JB-OP-STRING            VALUE "ST".
               88  JB-OP-INTEGER           VALUE "IN".
               88  JB-OP-NUMBER            VALUE "NU".
               88  JB-OP-BOOLEAN           VALUE "BO".
               88  JB-OP-NULL              VALUE "NL".
               88  JB-OP-RAW               VALUE "RW".
           05  JB-KEY                  PIC X(64).
           05  JB-VAL                  PIC X(2048).
           05  JB-VAL-LEN              PIC 9(5) COMP.
           05  JB-NUM                  PIC S9(13)V9(4).
           05  JB-BOOL                 PIC X.
               88  JB-TRUE                 VALUE "Y".
               88  JB-FALSE                VALUE "N".
           05  JB-DEPTH                PIC 9(2) COMP.
           05  JB-NEED-COMMA           PIC X OCCURS 32 TIMES.
           05  JB-LEN                  PIC 9(5) COMP.
           05  JB-DATA                 PIC X(60000).

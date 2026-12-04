      *================================================================*
      * HTTPREQ  -  PARSED HTTP REQUEST RECORD                         *
      * EQUIVALENT OF: starlette.requests.Request                      *
      * HEADER NAMES ARE STORED IN LOWER CASE.                         *
      * REQ-PATH HOLDS THE PATH ONLY (NO QUERY STRING), URL-DECODED.   *
      * REQ-QUERY HOLDS THE RAW QUERY STRING WITHOUT THE LEADING "?".  *
      *================================================================*
       01  HTTP-REQUEST.
           05  REQ-METHOD              PIC X(8).
               88  REQ-IS-GET              VALUE "GET".
               88  REQ-IS-POST             VALUE "POST".
               88  REQ-IS-PUT              VALUE "PUT".
               88  REQ-IS-PATCH            VALUE "PATCH".
               88  REQ-IS-DELETE           VALUE "DELETE".
               88  REQ-IS-HEAD             VALUE "HEAD".
               88  REQ-IS-OPTIONS          VALUE "OPTIONS".
           05  REQ-VERSION             PIC X(8).
           05  REQ-PATH                PIC X(256).
           05  REQ-PATH-LEN            PIC 9(4) COMP.
           05  REQ-QUERY               PIC X(512).
           05  REQ-QUERY-LEN           PIC 9(4) COMP.
           05  REQ-CLIENT-ADDR         PIC X(15).
           05  REQ-HEADER-COUNT        PIC 9(2) COMP.
           05  REQ-HEADER OCCURS 32 TIMES
                          INDEXED BY REQ-HDR-IDX.
               10  REQ-HDR-NAME        PIC X(64).
               10  REQ-HDR-VALUE       PIC X(256).
           05  REQ-BODY-LEN            PIC 9(5) COMP.
           05  REQ-BODY                PIC X(8192).

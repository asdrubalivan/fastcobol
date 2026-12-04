      *================================================================*
      * ROUTES  -  ROUTE TABLE                                         *
      * EQUIVALENT OF: @app.get("/items/{item_id}") DECORATORS         *
      * RT-PATH USES FASTAPI TEMPLATE SYNTAX: /items/{item_id}         *
      * PATH PARAMETERS NOT DECLARED IN RT-PARAM ARE TYPE "string".    *
      * RT-IS-INTERNAL ROUTES (OPENAPI, DOCS) ARE CALLED WITH          *
      *   USING APP-CONFIG ROUTE-TABLE SCHEMA-TABLE HTTP-RESPONSE      *
      * AND ARE NOT INCLUDED IN THE OPENAPI DOCUMENT.                  *
      * ALL OTHER HANDLERS ARE CALLED WITH                             *
      *   USING HTTP-REQUEST REQUEST-PARAMS HTTP-RESPONSE              *
      *================================================================*
       01  ROUTE-TABLE.
           05  RT-COUNT                PIC 9(2) COMP.
           05  RT-ENTRY OCCURS 32 TIMES
                        INDEXED BY RT-IDX.
               10  RT-METHOD           PIC X(8).
               10  RT-PATH             PIC X(128).
               10  RT-HANDLER          PIC X(30).
               10  RT-SUMMARY          PIC X(64).
               10  RT-TAG              PIC X(32).
               10  RT-SUCCESS-STATUS   PIC 9(3).
               10  RT-BODY-SCHEMA      PIC X(32).
               10  RT-RESPONSE-SCHEMA  PIC X(32).
               10  RT-INTERNAL         PIC X.
                   88  RT-IS-INTERNAL      VALUE "Y".
               10  RT-PARAM-COUNT      PIC 9(2) COMP.
               10  RT-PARAM OCCURS 8 TIMES
                            INDEXED BY RT-PRM-IDX.
                   15  RT-PRM-NAME     PIC X(32).
                   15  RT-PRM-IN       PIC X(8).
                       88  RT-PRM-IN-PATH      VALUE "path".
                       88  RT-PRM-IN-QUERY     VALUE "query".
                   15  RT-PRM-TYPE     PIC X(8).
                       88  RT-PRM-IS-STRING    VALUE "string".
                       88  RT-PRM-IS-INTEGER   VALUE "integer".
                       88  RT-PRM-IS-NUMBER    VALUE "number".
                       88  RT-PRM-IS-BOOLEAN   VALUE "boolean".
                   15  RT-PRM-REQUIRED PIC X.
                       88  RT-PRM-IS-REQUIRED  VALUE "Y".
                   15  RT-PRM-DEFAULT  PIC X(32).

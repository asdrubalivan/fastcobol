      *================================================================*
      * REQPARAM  -  RESOLVED REQUEST PARAMETERS ("DEPENDENCIES")      *
      * EQUIVALENT OF: the kwargs FastAPI injects into a path function *
      * PP-  PATH PARAMETERS   (FILLED BY ROUTER)                      *
      * QP-  QUERY PARAMETERS  (FILLED BY QUERY-PARSE, DEFAULTS BY     *
      *                         ROUTER)                                *
      * BF-  BODY FIELDS       (FILLED BY BODY-VALIDATE)               *
      * LOOK VALUES UP WITH SEARCH ... WHEN XX-NAME(XX-IDX) = "name".  *
      * BF-VALUE OF A STRING IS ALREADY UNESCAPED; OF A NUMBER IT IS   *
      * THE NUMBER AS TEXT (USE FUNCTION NUMVAL); OF A BOOLEAN IT IS   *
      * "true" OR "false".                                             *
      *================================================================*
       01  REQUEST-PARAMS.
           05  PP-COUNT                PIC 9(2) COMP.
           05  PP-ENTRY OCCURS 10 TIMES
                        INDEXED BY PP-IDX.
               10  PP-NAME             PIC X(32).
               10  PP-VALUE            PIC X(128).
           05  QP-COUNT                PIC 9(2) COMP.
           05  QP-ENTRY OCCURS 16 TIMES
                        INDEXED BY QP-IDX.
               10  QP-NAME             PIC X(32).
               10  QP-VALUE            PIC X(256).
           05  BF-COUNT                PIC 9(2) COMP.
           05  BF-ENTRY OCCURS 16 TIMES
                        INDEXED BY BF-IDX.
               10  BF-NAME             PIC X(32).
               10  BF-VALUE            PIC X(512).
               10  BF-TYPE             PIC X(8).
                   88  BF-IS-STRING        VALUE "string".
                   88  BF-IS-NUMBER        VALUE "number".
                   88  BF-IS-BOOLEAN       VALUE "boolean".
                   88  BF-IS-NULL          VALUE "null".

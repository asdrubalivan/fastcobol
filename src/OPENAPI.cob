      *================================================================*
      * OPENAPI  -  OPENAPI 3.1 DOCUMENT BUILDER                       *
      * MIRRORS: fastapi/openapi/utils.py  (get_openapi,               *
      *          get_openapi_path, validation_error_definition)        *
      *          fastapi/utils.py          (generate_unique_id)        *
      * CALLED BY THE INTERNAL ROUTE BOUND TO APP-OPENAPI-URL.         *
      * THE WHOLE DOCUMENT IS BUILT IN JSON-BUFFER, ONE OPERATION AT   *
      * A TIME, THEN HANDED TO JSON-RESPOND. NO LINE OF JSON IS EVER   *
      * TYPED BY HAND, EXCEPT THE TWO VALIDATION SCHEMAS, WHICH ARE    *
      * PASTED IN VERBATIM, LIKE FASTAPI DOES.                         *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OPENAPI-HANDLER.
       AUTHOR. FASTCOBOL IMPLEMENTATION TEAM.
       DATE-WRITTEN. 2026-12-04.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
      * THE JSON WORK AREA. JSON-WRITER AND JSON-RESPOND SHARE IT.
       COPY JSONBUF.

      * TABLE SUBSCRIPTS. COBOL-74 PEOPLE USED TO CALL THESE "THE
      * LOOP COUNTERS" AND KEPT THEM IN A SINGLE GROUP ON PURPOSE.
       01  WS-SUBSCRIPTS.
           05  WS-I                    PIC 9(2) COMP.
           05  WS-K                    PIC 9(2) COMP.
           05  WS-R                    PIC 9(2) COMP.
           05  WS-Q                    PIC 9(2) COMP.
           05  WS-S                    PIC 9(2) COMP.
           05  WS-F                    PIC 9(2) COMP.
           05  WS-POS                  PIC 9(4) COMP.
           05  WS-CLOSE                PIC 9(4) COMP.
           05  WS-NAME-LEN             PIC S9(4) COMP.
           05  WS-PATH-LEN             PIC 9(4) COMP.
           05  WS-PARAM-TOTAL          PIC 9(3).
           05  WS-REQ-COUNT            PIC 9(2) COMP.
           05  WS-TI                   PIC 9(2) COMP.

       01  WS-SWITCHES.
           05  WS-PATH-SEEN-SW         PIC X VALUE "N".
               88  WS-PATH-IS-NEW          VALUE "N".
               88  WS-PATH-IS-OLD          VALUE "Y".
           05  WS-PARAM-REQ-SW         PIC X VALUE "N".
               88  WS-PARAM-IS-REQUIRED    VALUE "Y".

      * PATH TEXT WORK COPIES. WS-PATH-TEXT IS THE TEMPLATE AS WRITTEN
      * BY THE APP; WS-PATH-WORD IS THE SAME TEMPLATE WITH EVERY
      * NON-WORD CHARACTER TURNED INTO "_", AS PYTHON'S re.sub DOES.
       01  WS-PATH-TEXT                PIC X(128).
       01  WS-PATH-WORD                PIC X(128).
       01  WS-CH                       PIC X.
           88  WS-CH-IS-WORD
                   VALUE "a" THRU "z" "A" THRU "Z"
                         "0" THRU "9" "_".

       01  WS-OP-NAME                  PIC X(64).
       01  WS-OP-ID                    PIC X(128).
       01  WS-METHOD-LC                PIC X(8).
       01  WS-REF-NAME                 PIC X(32).

      * 200 WITH A BODY, EXCEPT 1XX, 204 AND 304. SAME RULE AS
      * FASTAPI'S is_body_allowed_for_status_code.
       01  WS-STATUS-NUM               PIC 9(3).
           88  WS-STATUS-HAS-BODY
                   VALUE 200 THRU 203 205 THRU 303 305 THRU 999.

       01  WS-TITLE-IN                 PIC X(32).
       01  WS-TITLE-OUT                PIC X(32).

      * ONE PARAMETER AT A TIME. PATH AND QUERY PARAMETERS BOTH PASS
      * THROUGH HERE SO THE SCHEMA RULES LIVE IN ONE PLACE.
       01  WS-PARAM-CURRENT.
           05  WS-P-NAME               PIC X(32).
           05  WS-P-LOC                PIC X(8).
           05  WS-P-TYPE               PIC X(8).
               88  WS-P-IS-INTEGER         VALUE "integer".
               88  WS-P-IS-NUMBER          VALUE "number".
               88  WS-P-IS-BOOLEAN         VALUE "boolean".
           05  WS-P-DFLT               PIC X(32).

       LINKAGE SECTION.
       COPY APPCFG.
       COPY ROUTES.
       COPY SCHEMAS.
       COPY HTTPRESP.

       PROCEDURE DIVISION USING APP-CONFIG ROUTE-TABLE SCHEMA-TABLE
                                HTTP-RESPONSE.

       0000-MAIN.
           PERFORM 1000-INITIALIZE
           PERFORM 2000-BUILD-DOCUMENT
           PERFORM 9000-FINISH
           GOBACK.

      *----------------------------------------------------------------*
      * 1000  -  A BLANK SHEET OF PAPER, AND A 200 ON THE COVER.       *
      *----------------------------------------------------------------*
       1000-INITIALIZE.
           SET JB-OP-RESET TO TRUE
           PERFORM 8000-CALL-WRITER
           MOVE 200 TO RESP-STATUS.

      *----------------------------------------------------------------*
      * 2000  -  THE DOCUMENT. OPENAPI, INFO, PATHS, COMPONENTS.       *
      *----------------------------------------------------------------*
       2000-BUILD-DOCUMENT.
           MOVE SPACES TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "openapi" TO JB-KEY
           MOVE "3.1.0" TO JB-VAL
           PERFORM 8050-PUT-STRING
           PERFORM 2100-EMIT-INFO
           MOVE "paths" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           PERFORM 2200-EMIT-PATHS
           PERFORM 8020-CLOSE-OBJ
           PERFORM 3000-EMIT-COMPONENTS
           PERFORM 8020-CLOSE-OBJ.

      *----------------------------------------------------------------*
      * 2100  -  INFO BLOCK. TITLE, DESCRIPTION IF ANYBODY WROTE ONE,  *
      *          THEN VERSION. FASTAPI'S ORDER, NOT OURS.              *
      *----------------------------------------------------------------*
       2100-EMIT-INFO.
           MOVE "info" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "title" TO JB-KEY
           MOVE FUNCTION TRIM(APP-TITLE) TO JB-VAL
           PERFORM 8050-PUT-STRING
           IF APP-DESCRIPTION NOT = SPACES
               MOVE "description" TO JB-KEY
               MOVE FUNCTION TRIM(APP-DESCRIPTION) TO JB-VAL
               PERFORM 8050-PUT-STRING
           END-IF
           MOVE "version" TO JB-KEY
           MOVE FUNCTION TRIM(APP-VERSION) TO JB-VAL
           PERFORM 8050-PUT-STRING
           PERFORM 8020-CLOSE-OBJ.

      *----------------------------------------------------------------*
      * 2200  -  PATHS. ONE PATH OBJECT PER DISTINCT RT-PATH, IN THE   *
      *          ORDER THE TABLE FIRST MENTIONS IT. INTERNAL ROUTES    *
      *          (OPENAPI, DOCS) ARE NOT DOCUMENTED, OBVIOUSLY.        *
      *----------------------------------------------------------------*
       2200-EMIT-PATHS.
           PERFORM 2210-EMIT-ONE-PATH
               VARYING WS-I FROM 1 BY 1
               UNTIL WS-I > RT-COUNT.

       2210-EMIT-ONE-PATH.
           IF NOT RT-IS-INTERNAL(WS-I)
               PERFORM 2220-CHECK-PATH-SEEN
               IF WS-PATH-IS-NEW
                   MOVE RT-PATH(WS-I) TO JB-KEY
                   PERFORM 8010-OPEN-OBJ
                   PERFORM 2230-EMIT-PATH-OPERATION
                       VARYING WS-R FROM 1 BY 1
                       UNTIL WS-R > RT-COUNT
                   PERFORM 8020-CLOSE-OBJ
               END-IF
           END-IF.

      * A PATH IS NEW IF NO EARLIER, DOCUMENTED ROUTE HAS THE SAME PATH.
       2220-CHECK-PATH-SEEN.
           SET WS-PATH-IS-NEW TO TRUE
           PERFORM 2221-COMPARE-EARLIER-ROUTE
               VARYING WS-K FROM 1 BY 1
               UNTIL WS-K >= WS-I OR WS-PATH-IS-OLD.

       2221-COMPARE-EARLIER-ROUTE.
           IF NOT RT-IS-INTERNAL(WS-K)
              AND RT-PATH(WS-K) = RT-PATH(WS-I)
               SET WS-PATH-IS-OLD TO TRUE
           END-IF.

       2230-EMIT-PATH-OPERATION.
           IF NOT RT-IS-INTERNAL(WS-R)
              AND RT-PATH(WS-R) = RT-PATH(WS-I)
               PERFORM 2300-EMIT-OPERATION
           END-IF.

      *----------------------------------------------------------------*
      * 2300  -  ONE OPERATION OBJECT. ORDER FOLLOWS FASTAPI:          *
      *          tags, summary, operationId, parameters, requestBody,  *
      *          responses.                                            *
      *----------------------------------------------------------------*
       2300-EMIT-OPERATION.
           MOVE FUNCTION LOWER-CASE(FUNCTION TRIM(RT-METHOD(WS-R)))
               TO WS-METHOD-LC
           MOVE WS-METHOD-LC TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           PERFORM 2310-EMIT-TAGS
           PERFORM 2320-EMIT-SUMMARY
           PERFORM 2330-EMIT-OPERATION-ID
           PERFORM 2400-EMIT-PARAMETERS
           PERFORM 2500-EMIT-REQUEST-BODY
           PERFORM 2600-EMIT-RESPONSES
           PERFORM 8020-CLOSE-OBJ.

       2310-EMIT-TAGS.
           IF RT-TAG(WS-R) NOT = SPACES
               MOVE "tags" TO JB-KEY
               PERFORM 8030-OPEN-ARR
               MOVE SPACES TO JB-KEY
               MOVE FUNCTION TRIM(RT-TAG(WS-R)) TO JB-VAL
               PERFORM 8050-PUT-STRING
               PERFORM 8040-CLOSE-ARR
           END-IF.

      * RT-SUMMARY WINS. OTHERWISE WE GUESS ONE FROM THE HANDLER NAME,
      * "READ-ITEM" BECOMES "Read Item". NOBODY READS SUMMARIES ANYWAY.
       2320-EMIT-SUMMARY.
           MOVE "summary" TO JB-KEY
           IF RT-SUMMARY(WS-R) NOT = SPACES
               MOVE FUNCTION TRIM(RT-SUMMARY(WS-R)) TO JB-VAL
           ELSE
               MOVE RT-HANDLER(WS-R) TO WS-TITLE-IN
               INSPECT WS-TITLE-IN REPLACING ALL "-" BY " "
               PERFORM 7000-MAKE-TITLE
               MOVE WS-TITLE-OUT TO JB-VAL
           END-IF
           PERFORM 8050-PUT-STRING.

      * OPERATION ID = HANDLER NAME + TEMPLATE + "_" + METHOD, EVERY
      * NON-WORD CHARACTER BECOMING "_". READ-ITEM ON /items/{item_id}
      * GIVES read_item_items__item_id__get, SAME AS FASTAPI. UNIQUE
      * ENOUGH FOR ANY SANE TABLE, AND WE DO NOT CHECK FOR DUPLICATES.
       2330-EMIT-OPERATION-ID.
           MOVE RT-PATH(WS-R) TO WS-PATH-WORD
           COMPUTE WS-PATH-LEN =
               FUNCTION LENGTH(FUNCTION TRIM(RT-PATH(WS-R)))
           PERFORM 2331-WORDIFY-PATH-CHAR
               VARYING WS-POS FROM 1 BY 1
               UNTIL WS-POS > WS-PATH-LEN
           MOVE FUNCTION LOWER-CASE(FUNCTION TRIM(RT-HANDLER(WS-R)))
               TO WS-OP-NAME
           INSPECT WS-OP-NAME REPLACING ALL "-" BY "_"
           MOVE SPACES TO WS-OP-ID
           STRING WS-OP-NAME DELIMITED BY SPACE
                  WS-PATH-WORD(1:WS-PATH-LEN) DELIMITED BY SIZE
                  "_" DELIMITED BY SIZE
                  WS-METHOD-LC DELIMITED BY SPACE
                  INTO WS-OP-ID
           END-STRING
           MOVE "operationId" TO JB-KEY
           MOVE WS-OP-ID TO JB-VAL
           PERFORM 8050-PUT-STRING.

       2331-WORDIFY-PATH-CHAR.
           MOVE WS-PATH-WORD(WS-POS:1) TO WS-CH
           IF NOT WS-CH-IS-WORD
               MOVE "_" TO WS-PATH-WORD(WS-POS:1)
           END-IF.

      *----------------------------------------------------------------*
      * 2400  -  PARAMETERS. PATH FIRST (FROM THE TEMPLATE BRACES),    *
      *          THEN QUERY (FROM THE ROUTE TABLE). NO ARRAY AT ALL IF *
      *          THERE ARE NONE, JUST LIKE FASTAPI.                    *
      *----------------------------------------------------------------*
       2400-EMIT-PARAMETERS.
           MOVE RT-PATH(WS-R) TO WS-PATH-TEXT
           COMPUTE WS-PATH-LEN =
               FUNCTION LENGTH(FUNCTION TRIM(RT-PATH(WS-R)))
           MOVE ZERO TO WS-PARAM-TOTAL
           INSPECT WS-PATH-TEXT TALLYING WS-PARAM-TOTAL
               FOR ALL "{"
           PERFORM 2401-COUNT-QUERY-PARAM
               VARYING WS-Q FROM 1 BY 1
               UNTIL WS-Q > RT-PARAM-COUNT(WS-R)
           IF WS-PARAM-TOTAL > ZERO
               MOVE "parameters" TO JB-KEY
               PERFORM 8030-OPEN-ARR
               PERFORM 2410-EMIT-PATH-PARAMS
               PERFORM 2420-EMIT-QUERY-PARAMS
               PERFORM 8040-CLOSE-ARR
           END-IF.

       2401-COUNT-QUERY-PARAM.
           IF RT-PRM-IN-QUERY(WS-R, WS-Q)
               ADD 1 TO WS-PARAM-TOTAL
           END-IF.

      * WALK THE TEMPLATE ONE CHARACTER AT A TIME. EVERY "{name}" IS
      * A PATH PARAMETER, DECLARED OR NOT.
       2410-EMIT-PATH-PARAMS.
           MOVE 1 TO WS-POS
           PERFORM 2411-SCAN-PATH-CHAR
               UNTIL WS-POS > WS-PATH-LEN.

       2411-SCAN-PATH-CHAR.
           IF WS-PATH-TEXT(WS-POS:1) = "{"
               PERFORM 2412-READ-PATH-PARAM
           ELSE
               ADD 1 TO WS-POS
           END-IF.

       2412-READ-PATH-PARAM.
           MOVE WS-POS TO WS-CLOSE
           PERFORM UNTIL WS-CLOSE >= WS-PATH-LEN
                      OR WS-PATH-TEXT(WS-CLOSE:1) = "}"
               ADD 1 TO WS-CLOSE
           END-PERFORM
           COMPUTE WS-NAME-LEN = WS-CLOSE - WS-POS - 1
           IF WS-NAME-LEN > ZERO
               MOVE SPACES TO WS-P-NAME
               MOVE WS-PATH-TEXT(WS-POS + 1:WS-NAME-LEN) TO WS-P-NAME
               PERFORM 2415-FIND-PATH-PARAM-TYPE
               PERFORM 2430-EMIT-PARAM-OBJECT
           END-IF
           COMPUTE WS-POS = WS-CLOSE + 1.

      * UNDECLARED PATH PARAMETERS ARE "string", SAME AS THE ROUTE TABLE
      * CONTRACT SAYS. ALWAYS REQUIRED, NEVER A DEFAULT.
       2415-FIND-PATH-PARAM-TYPE.
           MOVE "string" TO WS-P-TYPE
           MOVE "path" TO WS-P-LOC
           MOVE SPACES TO WS-P-DFLT
           SET WS-PARAM-IS-REQUIRED TO TRUE
           PERFORM 2416-MATCH-PATH-PARAM
               VARYING WS-Q FROM 1 BY 1
               UNTIL WS-Q > RT-PARAM-COUNT(WS-R).

       2416-MATCH-PATH-PARAM.
           IF RT-PRM-IN-PATH(WS-R, WS-Q)
              AND RT-PRM-NAME(WS-R, WS-Q) = WS-P-NAME
               MOVE RT-PRM-TYPE(WS-R, WS-Q) TO WS-P-TYPE
           END-IF.

       2420-EMIT-QUERY-PARAMS.
           PERFORM 2425-EMIT-ONE-QUERY-PARAM
               VARYING WS-Q FROM 1 BY 1
               UNTIL WS-Q > RT-PARAM-COUNT(WS-R).

       2425-EMIT-ONE-QUERY-PARAM.
           IF RT-PRM-IN-QUERY(WS-R, WS-Q)
               MOVE RT-PRM-NAME(WS-R, WS-Q) TO WS-P-NAME
               MOVE "query" TO WS-P-LOC
               MOVE RT-PRM-TYPE(WS-R, WS-Q) TO WS-P-TYPE
               MOVE RT-PRM-DEFAULT(WS-R, WS-Q) TO WS-P-DFLT
               MOVE RT-PRM-REQUIRED(WS-R, WS-Q) TO WS-PARAM-REQ-SW
               PERFORM 2430-EMIT-PARAM-OBJECT
           END-IF.

      * ONE PARAMETER OBJECT: name, in, required, schema. THE SCHEMA
      * PART IS WHERE PYDANTIC'S OPINIONS SHOW UP.
       2430-EMIT-PARAM-OBJECT.
           MOVE SPACES TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "name" TO JB-KEY
           MOVE WS-P-NAME TO JB-VAL
           PERFORM 8050-PUT-STRING
           MOVE "in" TO JB-KEY
           MOVE WS-P-LOC TO JB-VAL
           PERFORM 8050-PUT-STRING
           MOVE "required" TO JB-KEY
           IF WS-PARAM-IS-REQUIRED
               SET JB-TRUE TO TRUE
           ELSE
               SET JB-FALSE TO TRUE
           END-IF
           PERFORM 8080-PUT-BOOLEAN
           MOVE "schema" TO JB-KEY
           PERFORM 2440-EMIT-PARAM-SCHEMA
           PERFORM 8020-CLOSE-OBJ.

      * OPTIONAL WITHOUT A DEFAULT MEANS "X | None", WHICH IS PYDANTIC'S
      * anyOf [T, null]. OPTIONAL WITH A DEFAULT, OR REQUIRED, IS PLAIN
      * TYPE. THE DEFAULT, WHEN THERE IS ONE, GOES IN FIRST.
       2440-EMIT-PARAM-SCHEMA.
           PERFORM 8010-OPEN-OBJ
           IF NOT WS-PARAM-IS-REQUIRED AND WS-P-DFLT = SPACES
               PERFORM 2441-WRITE-ANYOF-NULL
           ELSE
               IF WS-P-DFLT NOT = SPACES
                   PERFORM 2450-WRITE-DEFAULT
               END-IF
               MOVE "type" TO JB-KEY
               MOVE WS-P-TYPE TO JB-VAL
               PERFORM 8050-PUT-STRING
           END-IF
           MOVE WS-P-NAME TO WS-TITLE-IN
           PERFORM 7100-WRITE-TITLE
           PERFORM 8020-CLOSE-OBJ.

       2441-WRITE-ANYOF-NULL.
           MOVE "anyOf" TO JB-KEY
           PERFORM 8030-OPEN-ARR
           MOVE SPACES TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "type" TO JB-KEY
           MOVE WS-P-TYPE TO JB-VAL
           PERFORM 8050-PUT-STRING
           PERFORM 8020-CLOSE-OBJ
           MOVE SPACES TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "type" TO JB-KEY
           MOVE "null" TO JB-VAL
           PERFORM 8050-PUT-STRING
           PERFORM 8020-CLOSE-OBJ
           PERFORM 8040-CLOSE-ARR.

      * DEFAULTS ARE TYPED. A NUMBER IS A NUMBER, NOT A STRING WITH
      * QUOTES AROUND IT. THE NUMVAL DOES THE HEAVY LIFTING.
       2450-WRITE-DEFAULT.
           MOVE "default" TO JB-KEY
           EVALUATE TRUE
               WHEN WS-P-IS-INTEGER
                   COMPUTE JB-NUM = FUNCTION NUMVAL(WS-P-DFLT)
                   PERFORM 8060-PUT-INTEGER
               WHEN WS-P-IS-NUMBER
                   COMPUTE JB-NUM = FUNCTION NUMVAL(WS-P-DFLT)
                   PERFORM 8070-PUT-NUMBER
               WHEN WS-P-IS-BOOLEAN
                   IF FUNCTION LOWER-CASE(FUNCTION TRIM(WS-P-DFLT))
                       = "true"
                       SET JB-TRUE TO TRUE
                   ELSE
                       SET JB-FALSE TO TRUE
                   END-IF
                   PERFORM 8080-PUT-BOOLEAN
               WHEN OTHER
                   MOVE FUNCTION TRIM(WS-P-DFLT) TO JB-VAL
                   PERFORM 8050-PUT-STRING
           END-EVALUATE.

      *----------------------------------------------------------------*
      * 2500  -  REQUEST BODY. ONLY WHEN THE ROUTE NAMED A BODY MODEL. *
      *----------------------------------------------------------------*
       2500-EMIT-REQUEST-BODY.
           IF RT-BODY-SCHEMA(WS-R) NOT = SPACES
               MOVE "requestBody" TO JB-KEY
               PERFORM 8010-OPEN-OBJ
               MOVE "required" TO JB-KEY
               SET JB-TRUE TO TRUE
               PERFORM 8080-PUT-BOOLEAN
               MOVE RT-BODY-SCHEMA(WS-R) TO WS-REF-NAME
               PERFORM 8200-OPEN-JSON-CONTENT
               PERFORM 8210-CLOSE-JSON-CONTENT
               PERFORM 8020-CLOSE-OBJ
           END-IF.

      *----------------------------------------------------------------*
      * 2600  -  RESPONSES. THE SUCCESS ONE ALWAYS, THE 422 ONLY WHEN  *
      *          THE ROUTE HAS SOMETHING THAT CAN BE WRONG (PARAMS OR  *
      *          A BODY). FASTAPI'S RULE, WORD FOR WORD.               *
      *----------------------------------------------------------------*
       2600-EMIT-RESPONSES.
           MOVE "responses" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           PERFORM 2610-EMIT-SUCCESS-RESPONSE
           IF WS-PARAM-TOTAL > ZERO
              OR RT-BODY-SCHEMA(WS-R) NOT = SPACES
               PERFORM 2620-EMIT-VALIDATION-RESPONSE
           END-IF
           PERFORM 8020-CLOSE-OBJ.

       2610-EMIT-SUCCESS-RESPONSE.
           IF RT-SUCCESS-STATUS(WS-R) = ZERO
               MOVE 200 TO WS-STATUS-NUM
           ELSE
               MOVE RT-SUCCESS-STATUS(WS-R) TO WS-STATUS-NUM
           END-IF
           MOVE WS-STATUS-NUM TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "description" TO JB-KEY
           MOVE "Successful Response" TO JB-VAL
           PERFORM 8050-PUT-STRING
           IF WS-STATUS-HAS-BODY
               MOVE RT-RESPONSE-SCHEMA(WS-R) TO WS-REF-NAME
               PERFORM 8200-OPEN-JSON-CONTENT
               PERFORM 8210-CLOSE-JSON-CONTENT
           END-IF
           PERFORM 8020-CLOSE-OBJ.

       2620-EMIT-VALIDATION-RESPONSE.
           MOVE "422" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "description" TO JB-KEY
           MOVE "Validation Error" TO JB-VAL
           PERFORM 8050-PUT-STRING
           MOVE "HTTPValidationError" TO WS-REF-NAME
           PERFORM 8200-OPEN-JSON-CONTENT
           PERFORM 8210-CLOSE-JSON-CONTENT
           PERFORM 8020-CLOSE-OBJ.

      *----------------------------------------------------------------*
      * 3000  -  COMPONENTS.SCHEMAS. ONE OBJECT PER SCHEMA-TABLE ENTRY *
      *          FOLLOWED BY THE TWO VALIDATION DEFINITIONS.           *
      *----------------------------------------------------------------*
       3000-EMIT-COMPONENTS.
           MOVE "components" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "schemas" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           PERFORM 3100-EMIT-ONE-SCHEMA
               VARYING WS-S FROM 1 BY 1
               UNTIL WS-S > SC-COUNT
           PERFORM 3300-EMIT-VALIDATION-SCHEMAS
           PERFORM 8020-CLOSE-OBJ
           PERFORM 8020-CLOSE-OBJ.

       3100-EMIT-ONE-SCHEMA.
           MOVE FUNCTION TRIM(SC-NAME(WS-S)) TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "properties" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           PERFORM 3200-EMIT-ONE-FIELD
               VARYING WS-F FROM 1 BY 1
               UNTIL WS-F > SC-FIELD-COUNT(WS-S)
           PERFORM 8020-CLOSE-OBJ
           PERFORM 3110-COUNT-REQUIRED
           IF WS-REQ-COUNT > ZERO
               MOVE "required" TO JB-KEY
               PERFORM 8030-OPEN-ARR
               PERFORM 3120-EMIT-REQUIRED-NAME
                   VARYING WS-F FROM 1 BY 1
                   UNTIL WS-F > SC-FIELD-COUNT(WS-S)
               PERFORM 8040-CLOSE-ARR
           END-IF
           MOVE "title" TO JB-KEY
           MOVE FUNCTION TRIM(SC-NAME(WS-S)) TO JB-VAL
           PERFORM 8050-PUT-STRING
           MOVE "type" TO JB-KEY
           MOVE "object" TO JB-VAL
           PERFORM 8050-PUT-STRING
           PERFORM 8020-CLOSE-OBJ.

       3110-COUNT-REQUIRED.
           MOVE ZERO TO WS-REQ-COUNT
           PERFORM 3111-COUNT-ONE-FIELD
               VARYING WS-F FROM 1 BY 1
               UNTIL WS-F > SC-FIELD-COUNT(WS-S).

       3111-COUNT-ONE-FIELD.
           IF SC-FLD-IS-REQUIRED(WS-S, WS-F)
               ADD 1 TO WS-REQ-COUNT
           END-IF.

       3120-EMIT-REQUIRED-NAME.
           IF SC-FLD-IS-REQUIRED(WS-S, WS-F)
               MOVE SPACES TO JB-KEY
               MOVE SC-FLD-NAME(WS-S, WS-F) TO JB-VAL
               PERFORM 8050-PUT-STRING
           END-IF.

      * A FIELD IS A PROPERTY. REQUIRED ONES ARE PLAIN, OPTIONAL ONES
      * ARE anyOf [T, null] WITH A "default": null THAT WE LEAVE OUT,
      * BECAUSE THIS PYDANTIC VERSION LEAVES IT OUT TOO.
       3200-EMIT-ONE-FIELD.
           MOVE SC-FLD-NAME(WS-S, WS-F) TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           IF SC-FLD-IS-REQUIRED(WS-S, WS-F)
               PERFORM 3210-WRITE-FIELD-TYPE
           ELSE
               PERFORM 3220-WRITE-OPTIONAL-FIELD
           END-IF
           MOVE SC-FLD-NAME(WS-S, WS-F) TO WS-TITLE-IN
           PERFORM 7100-WRITE-TITLE
           PERFORM 8020-CLOSE-OBJ.

       3210-WRITE-FIELD-TYPE.
           IF SC-FLD-IS-STRING(WS-S, WS-F)
              AND SC-FLD-MAX-LENGTH(WS-S, WS-F) > ZERO
               MOVE "maxLength" TO JB-KEY
               MOVE SC-FLD-MAX-LENGTH(WS-S, WS-F) TO JB-NUM
               PERFORM 8060-PUT-INTEGER
           END-IF
           MOVE "type" TO JB-KEY
           MOVE SC-FLD-TYPE(WS-S, WS-F) TO JB-VAL
           PERFORM 8050-PUT-STRING.

       3220-WRITE-OPTIONAL-FIELD.
           MOVE "anyOf" TO JB-KEY
           PERFORM 8030-OPEN-ARR
           MOVE SPACES TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           PERFORM 3210-WRITE-FIELD-TYPE
           PERFORM 8020-CLOSE-OBJ
           MOVE SPACES TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "type" TO JB-KEY
           MOVE "null" TO JB-VAL
           PERFORM 8050-PUT-STRING
           PERFORM 8020-CLOSE-OBJ
           PERFORM 8040-CLOSE-ARR.

      * THE VALIDATION DEFINITIONS ARE PASTED IN VERBATIM (RAW), EXACTLY
      * AS FASTAPI'S utils.py HAS THEM. IF PYDANTIC EVER RENAMES A KEY,
      * SO DO WE, BY HAND, IN A MAINTENANCE WINDOW.
       3300-EMIT-VALIDATION-SCHEMAS.
           MOVE SPACES TO JB-VAL
           STRING
               '{"title":"ValidationError","type":"object",'
                   DELIMITED BY SIZE
               '"properties":{"loc":{"title":"Location",'
                   DELIMITED BY SIZE
               '"type":"array","items":{"anyOf":[{"type":"string"},'
                   DELIMITED BY SIZE
               '{"type":"integer"}]}},"msg":{"title":"Message",'
                   DELIMITED BY SIZE
               '"type":"string"},"type":{"title":"Error Type",'
                   DELIMITED BY SIZE
               '"type":"string"},"input":{"title":"Input"},'
                   DELIMITED BY SIZE
               '"ctx":{"title":"Context","type":"object"}},'
                   DELIMITED BY SIZE
               '"required":["loc","msg","type"]}'
                   DELIMITED BY SIZE
               INTO JB-VAL
           END-STRING
           MOVE "ValidationError" TO JB-KEY
           SET JB-OP-RAW TO TRUE
           PERFORM 8000-CALL-WRITER
           MOVE SPACES TO JB-VAL
           STRING
               '{"title":"HTTPValidationError","type":"object",'
                   DELIMITED BY SIZE
               '"properties":{"detail":{"title":"Detail",'
                   DELIMITED BY SIZE
               '"type":"array","items":{"$ref":'
                   DELIMITED BY SIZE
               '"#/components/schemas/ValidationError"}}}}'
                   DELIMITED BY SIZE
               INTO JB-VAL
           END-STRING
           MOVE "HTTPValidationError" TO JB-KEY
           SET JB-OP-RAW TO TRUE
           PERFORM 8000-CALL-WRITER.

      *----------------------------------------------------------------*
      * 7000  -  TITLE CASE, THE PYDANTIC WAY: "_" BECOMES SPACE, THEN *
      *          EACH WORD GETS A CAPITAL. USED FOR SUMMARIES AND FOR  *
      *          EVERY "title" IN THE DOCUMENT.                        *
      *----------------------------------------------------------------*
       7000-MAKE-TITLE.
           INSPECT WS-TITLE-IN REPLACING ALL "_" BY " "
           MOVE FUNCTION LOWER-CASE(WS-TITLE-IN) TO WS-TITLE-OUT
           PERFORM 7010-CAPITALISE-WORD
               VARYING WS-TI FROM 1 BY 1
               UNTIL WS-TI > 32.

      * GNUCOBOL HAS NO FUNCTION PROPER IN THIS BUILD, SO WE CAPITALISE
      * BY HAND: FIRST LETTER, AND ANY LETTER AFTER A SPACE.
       7010-CAPITALISE-WORD.
           IF WS-TI = 1
               MOVE FUNCTION UPPER-CASE(WS-TITLE-OUT(1:1))
                   TO WS-TITLE-OUT(1:1)
           ELSE
               IF WS-TITLE-OUT(WS-TI - 1:1) = SPACE
                   MOVE FUNCTION UPPER-CASE(WS-TITLE-OUT(WS-TI:1))
                       TO WS-TITLE-OUT(WS-TI:1)
               END-IF
           END-IF.

       7100-WRITE-TITLE.
           PERFORM 7000-MAKE-TITLE
           MOVE "title" TO JB-KEY
           MOVE WS-TITLE-OUT TO JB-VAL
           PERFORM 8050-PUT-STRING.

      *----------------------------------------------------------------*
      * 8000  -  THE JSON-WRITER CALLING CONVENTIONS, IN ONE PLACE.    *
      *          CALLERS SET JB-KEY AND JB-VAL (OR JB-NUM, JB-BOOL)    *
      *          THEN PERFORM THE PARAGRAPH FOR THE OP THEY WANT.      *
      *----------------------------------------------------------------*
       8000-CALL-WRITER.
           MOVE ZERO TO JB-VAL-LEN
           CALL "JSON-WRITER" USING JSON-BUFFER
           END-CALL.

       8010-OPEN-OBJ.
           SET JB-OP-OBJ-BEGIN TO TRUE
           PERFORM 8000-CALL-WRITER.

       8020-CLOSE-OBJ.
           SET JB-OP-OBJ-END TO TRUE
           PERFORM 8000-CALL-WRITER.

       8030-OPEN-ARR.
           SET JB-OP-ARR-BEGIN TO TRUE
           PERFORM 8000-CALL-WRITER.

       8040-CLOSE-ARR.
           SET JB-OP-ARR-END TO TRUE
           PERFORM 8000-CALL-WRITER.

       8050-PUT-STRING.
           SET JB-OP-STRING TO TRUE
           PERFORM 8000-CALL-WRITER.

       8060-PUT-INTEGER.
           SET JB-OP-INTEGER TO TRUE
           PERFORM 8000-CALL-WRITER.

       8070-PUT-NUMBER.
           SET JB-OP-NUMBER TO TRUE
           PERFORM 8000-CALL-WRITER.

       8080-PUT-BOOLEAN.
           SET JB-OP-BOOLEAN TO TRUE
           PERFORM 8000-CALL-WRITER.

      * "$ref" VALUE FROM WS-REF-NAME. CALLER SETS JB-KEY TO "$ref".
       8100-PUT-SCHEMA-REF.
           MOVE SPACES TO JB-VAL
           STRING "#/components/schemas/" DELIMITED BY SIZE
                  WS-REF-NAME DELIMITED BY SPACE
                  INTO JB-VAL
           END-STRING
           PERFORM 8050-PUT-STRING.

      * {"content":{"application/json":{"schema":{"$ref":...}}}}
      * WS-REF-NAME BLANK MEANS AN EMPTY SCHEMA, "schema":{}. THE CALLER
      * HAS ALREADY SET WHATEVER KEY IT NEEDS FOR THE ENCLOSING OBJECT.
       8200-OPEN-JSON-CONTENT.
           MOVE "content" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "application/json" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           MOVE "schema" TO JB-KEY
           PERFORM 8010-OPEN-OBJ
           IF WS-REF-NAME NOT = SPACES
               MOVE "$ref" TO JB-KEY
               PERFORM 8100-PUT-SCHEMA-REF
           END-IF.

       8210-CLOSE-JSON-CONTENT.
           PERFORM 8020-CLOSE-OBJ
           PERFORM 8020-CLOSE-OBJ
           PERFORM 8020-CLOSE-OBJ.

      *----------------------------------------------------------------*
      * 9000  -  HAND THE FINISHED DOCUMENT TO THE HTTP LAYER. THE     *
      *          STATUS WAS SET IN 1000, JSON-RESPOND LEAVES IT ALONE. *
      *          ALONE. WE DO NOT CHECK IT, BECAUSE IT IS 200.         *
      *----------------------------------------------------------------*
       9000-FINISH.
           CALL "JSON-RESPOND" USING JSON-BUFFER HTTP-RESPONSE
           END-CALL.

       END PROGRAM OPENAPI-HANDLER.

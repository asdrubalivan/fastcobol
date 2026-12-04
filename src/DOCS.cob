      *================================================================*
      * SWAGGER-UI-HANDLER  -  THE INTERACTIVE API DOCS PAGE           *
      * MIRRORS: fastapi/openapi/docs.py  (get_swagger_ui_html)        *
      * LOADS SWAGGER UI FROM A CDN AND POINTS IT AT APP-OPENAPI-URL.  *
      * NOTHING IS STORED ON THIS SIDE. NOTHING IS EVER CHECKED.       *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SWAGGER-UI-HANDLER.
       AUTHOR. FASTCOBOL IMPLEMENTATION TEAM.
       DATE-WRITTEN. 2026-12-04.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-PTR                  PIC 9(5) COMP.
      * ONE LINE FEED, BECAUSE THE BROWSER DOES NOT CARE, BUT
      * THE VIEW-SOURCE PEOPLE DO.
       01  WS-NEWLINE              PIC X VALUE X"0A".

       LINKAGE SECTION.
       COPY APPCFG.
       COPY ROUTES.
       COPY SCHEMAS.
       COPY HTTPRESP.

       PROCEDURE DIVISION USING APP-CONFIG ROUTE-TABLE
                                SCHEMA-TABLE HTTP-RESPONSE.

       0000-MAIN.
           PERFORM 1000-INITIALIZE
           PERFORM 2100-WRITE-SWAGGER-HEAD
           PERFORM 2200-WRITE-SWAGGER-BODY
           PERFORM 9000-FINISH
           GOBACK.

      * A FRESH PAGE, A 200, AND THE HTML CONTENT TYPE. FASTAPI
      * CALLS THIS HTMLResponse. WE CALL IT A WRITE TO A RECORD.
       1000-INITIALIZE.
           MOVE 1 TO WS-PTR
           MOVE 200 TO RESP-STATUS
           MOVE "text/html; charset=utf-8" TO RESP-CONTENT-TYPE.

      * THE HEAD: META, CSS, FAVICON, AND THE TITLE (APP-TITLE).
       2100-WRITE-SWAGGER-HEAD.
           STRING
               "<!DOCTYPE html>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<html>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<head>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<meta name=""viewport"" " DELIMITED BY SIZE
               "content=""width=device-width, " DELIMITED BY SIZE
               "initial-scale=1.0"">" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<link type=""text/css"" " DELIMITED BY SIZE
               "rel=""stylesheet"" " DELIMITED BY SIZE
               "href=""https://cdn.jsdelivr.net/npm/s" DELIMITED BY SIZE
               "wagger-ui-dist@5/swagger-ui.css"">" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<link rel=""shortcut icon"" " DELIMITED BY SIZE
               "href=""https://fastapi.tiangolo.com/i" DELIMITED BY SIZE
               "mg/favicon.png"">" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<title>" DELIMITED BY SIZE
               FUNCTION TRIM(APP-TITLE) DELIMITED BY SIZE
               " - Swagger UI</title>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</head>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               INTO RESP-BODY WITH POINTER WS-PTR
               ON OVERFLOW
                   MOVE 500 TO RESP-STATUS
           END-STRING.

      * THE BODY: THE SWAGGER BUNDLE, THE INIT SCRIPT, AND A REMARK.
       2200-WRITE-SWAGGER-BODY.
           STRING
               "<body>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<!-- Served by COBOL. Your " DELIMITED BY SIZE
               "grandparents' code is now your API. " DELIMITED BY SIZE
               "-->" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<div id=""swagger-ui"">" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</div>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<script " DELIMITED BY SIZE
               "src=""https://cdn.jsdelivr.net/npm/sw" DELIMITED BY SIZE
               "agger-ui-dist@5/swagger-ui-bundle.js" DELIMITED BY SIZE
               """></script>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<!-- `SwaggerUIBundle` is now " DELIMITED BY SIZE
               "available on the page -->" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<script>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "const ui = SwaggerUIBundle({" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "    url: '" DELIMITED BY SIZE
               FUNCTION TRIM(APP-OPENAPI-URL) DELIMITED BY SIZE
               "'," DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               """dom_id"": ""#swagger-ui""," DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               """layout"": ""BaseLayout""," DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               """deepLinking"": true," DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               """showExtensions"": true," DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               """showCommonExtensions"": true," DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "    presets: [" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "        " DELIMITED BY SIZE
               "SwaggerUIBundle.presets.apis," DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "        " DELIMITED BY SIZE
               "SwaggerUIBundle.SwaggerUIStandaloneP" DELIMITED BY SIZE
               "reset" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "        ]," DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "})" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</script>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</body>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</html>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               INTO RESP-BODY WITH POINTER WS-PTR
               ON OVERFLOW
                   MOVE 500 TO RESP-STATUS
           END-STRING.

      * THE POINTER IS ONE PAST THE LAST BYTE WRITTEN.
       9000-FINISH.
           COMPUTE RESP-BODY-LEN = WS-PTR - 1.

       END PROGRAM SWAGGER-UI-HANDLER.

      *================================================================*
      * REDOC-HANDLER  -  THE READ-ONLY API DOCS PAGE                  *
      * MIRRORS: fastapi/openapi/docs.py  (get_redoc_html)             *
      * SAME IDEA AS SWAGGER-UI-HANDLER, WITH FEWER BUTTONS. THE       *
      * DESIGNERS OF THE DOCUMENT CONSIDERED THAT A FEATURE.           *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. REDOC-HANDLER.
       AUTHOR. FASTCOBOL IMPLEMENTATION TEAM.
       DATE-WRITTEN. 2026-12-04.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-PTR                  PIC 9(5) COMP.
      * ONE LINE FEED, BECAUSE THE BROWSER DOES NOT CARE, BUT
      * THE VIEW-SOURCE PEOPLE DO.
       01  WS-NEWLINE              PIC X VALUE X"0A".

       LINKAGE SECTION.
       COPY APPCFG.
       COPY ROUTES.
       COPY SCHEMAS.
       COPY HTTPRESP.

       PROCEDURE DIVISION USING APP-CONFIG ROUTE-TABLE
                                SCHEMA-TABLE HTTP-RESPONSE.

       0000-MAIN.
           PERFORM 1000-INITIALIZE
           PERFORM 2100-WRITE-REDOC-HEAD
           PERFORM 2200-WRITE-REDOC-BODY
           PERFORM 9000-FINISH
           GOBACK.

      * A FRESH PAGE, A 200, AND THE HTML CONTENT TYPE. FASTAPI
      * CALLS THIS HTMLResponse. WE CALL IT A WRITE TO A RECORD.
       1000-INITIALIZE.
           MOVE 1 TO WS-PTR
           MOVE 200 TO RESP-STATUS
           MOVE "text/html; charset=utf-8" TO RESP-CONTENT-TYPE.

      * THE HEAD: TITLE, CHARSET, FONTS, FAVICON, THE ONE STYLE RULE.
       2100-WRITE-REDOC-HEAD.
           STRING
               "<!DOCTYPE html>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<html>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<head>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<title>" DELIMITED BY SIZE
               FUNCTION TRIM(APP-TITLE) DELIMITED BY SIZE
               " - ReDoc</title>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<!-- needed for adaptive design -->" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<meta charset=""utf-8""/>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<meta name=""viewport"" " DELIMITED BY SIZE
               "content=""width=device-width, " DELIMITED BY SIZE
               "initial-scale=1"">" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<link " DELIMITED BY SIZE
               "href=""https://fonts.googleapis.com/c" DELIMITED BY SIZE
               "ss?family=Montserrat:300,400,700|Rob" DELIMITED BY SIZE
               "oto:300,400,700"" " DELIMITED BY SIZE
               "rel=""stylesheet"">" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<link rel=""shortcut icon"" " DELIMITED BY SIZE
               "href=""https://fastapi.tiangolo.com/i" DELIMITED BY SIZE
               "mg/favicon.png"">" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<!--" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "ReDoc doesn't change outer page " DELIMITED BY SIZE
               "styles" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "-->" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<style>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "  body {" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "    margin: 0;" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "    padding: 0;" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "  }" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</style>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</head>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               INTO RESP-BODY WITH POINTER WS-PTR
               ON OVERFLOW
                   MOVE 500 TO RESP-STATUS
           END-STRING.

      * THE BODY: NOSCRIPT MESSAGE, THE REDOC ELEMENT, THE SCRIPT.
       2200-WRITE-REDOC-BODY.
           STRING
               "<body>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<!-- Served by COBOL. Your " DELIMITED BY SIZE
               "grandparents' code is now your API. " DELIMITED BY SIZE
               "-->" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<noscript>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "    ReDoc requires Javascript to " DELIMITED BY SIZE
               "function. Please enable it to " DELIMITED BY SIZE
               "browse the documentation." DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</noscript>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<redoc spec-url=""" DELIMITED BY SIZE
               FUNCTION TRIM(APP-OPENAPI-URL) DELIMITED BY SIZE
               """></redoc>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "<script " DELIMITED BY SIZE
               "src=""https://cdn.jsdelivr.net/npm/re" DELIMITED BY SIZE
               "doc@2/bundles/redoc.standalone.js""> " DELIMITED BY SIZE
               "</script>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</body>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               "</html>" DELIMITED BY SIZE
               WS-NEWLINE DELIMITED BY SIZE
               INTO RESP-BODY WITH POINTER WS-PTR
               ON OVERFLOW
                   MOVE 500 TO RESP-STATUS
           END-STRING.

      * THE POINTER IS ONE PAST THE LAST BYTE WRITTEN.
       9000-FINISH.
           COMPUTE RESP-BODY-LEN = WS-PTR - 1.

       END PROGRAM REDOC-HANDLER.

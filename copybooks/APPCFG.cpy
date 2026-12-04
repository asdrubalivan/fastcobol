      *================================================================*
      * APPCFG  -  APPLICATION CONFIGURATION RECORD                    *
      * EQUIVALENT OF: app = FastAPI(title=..., version=...)           *
      * OWNED BY THE MAIN PROGRAM (FASTCOBOL), FILLED BY APP-DEFINITION*
      *================================================================*
       01  APP-CONFIG.
           05  APP-TITLE               PIC X(64).
           05  APP-VERSION             PIC X(16).
           05  APP-DESCRIPTION         PIC X(256).
           05  APP-PORT                PIC 9(5).
           05  APP-OPENAPI-URL         PIC X(64).
           05  APP-DOCS-URL            PIC X(64).
           05  APP-REDOC-URL           PIC X(64).

      *================================================================*
      * HTTPRESP  -  HTTP RESPONSE RECORD                              *
      * EQUIVALENT OF: starlette.responses.Response                    *
      * ONLY RESP-BODY(1:RESP-BODY-LEN) IS SENT ON THE WIRE.           *
      *================================================================*
       01  HTTP-RESPONSE.
           05  RESP-STATUS             PIC 9(3).
           05  RESP-CONTENT-TYPE       PIC X(64).
           05  RESP-BODY-LEN           PIC 9(5) COMP.
           05  RESP-BODY               PIC X(60000).

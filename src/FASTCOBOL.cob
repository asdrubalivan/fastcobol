       IDENTIFICATION DIVISION.
       PROGRAM-ID. FASTCOBOL.
       AUTHOR. THE FASTCOBOL WORKING GROUP.
       DATE-WRITTEN. 2026-12-04.
      *================================================================*
      * FASTCOBOL  -  MAIN PROGRAM                                     *
      * EQUIVALENT OF: applications.py (FastAPI.__init__) + uvicorn.   *
      * OWNS THE SOCKET, THE REQUEST LOOP, THE RESPONSE SERIALIZER AND *
      * THE ACCESS LOG. ONE CONNECTION AT A TIME, IN ORDER, BECAUSE    *
      * CONCURRENCY WAS NOT IN THE ORIGINAL SPECIFICATION.             *
      *================================================================*
       DATA DIVISION.
       WORKING-STORAGE SECTION.
      *    THE FOUR RECORDS EVERY PROGRAM IN THE SHOP AGREES ON.
           COPY APPCFG.
           COPY ROUTES.
           COPY SCHEMAS.
           COPY HTTPREQ.
           COPY HTTPRESP.

       01  WS-CONSTANTS.
           05  WS-CRLF             PIC XX VALUE X"0D0A".
           05  WS-DQ               PIC X VALUE '"'.
           05  WS-HDR-TERM         PIC X(4) VALUE X"0D0A0D0A".
           05  WS-CL-KEY           PIC X(17) VALUE SPACES.
           05  WS-RAW-LIMIT        PIC 9(5) COMP VALUE 16384.

       01  WS-SERVER-STATE.
           05  WS-SERVER-FLAG      PIC X VALUE "R".
               88  SRV-RUNNING         VALUE "R".
               88  SRV-SHUTDOWN        VALUE "S".

       01  WS-SOCKET-DATA.
           05  WS-SOCK             BINARY-INT SIGNED.
           05  WS-CLIENT           BINARY-INT SIGNED.
           05  WS-RC               BINARY-INT SIGNED.
           05  WS-N                BINARY-LONG SIGNED.
           05  WS-ONE              BINARY-INT SIGNED VALUE 1.
           05  WS-PID              BINARY-INT SIGNED.

      *    SOCKADDR_IN, BUILT BY HAND. BSD LAYOUT FIRST, LINUX SECOND.
       01  WS-ADDR.
           05  WS-ADDR-FAM         PIC X(2).
           05  WS-ADDR-PORT        PIC X(2).
           05  WS-ADDR-IP          PIC X(4).
           05  WS-ADDR-ZERO        PIC X(8).

       01  WS-PORT-DATA.
           05  WS-ENV-PORT         PIC X(8).
           05  WS-PORT-NUM         PIC 9(5) COMP.
           05  WS-PORT-HI          PIC 9(3) COMP.
           05  WS-PORT-LO          PIC 9(3) COMP.
           05  WS-PORT-TEXT        PIC Z(4)9.
           05  WS-PID-TEXT         PIC Z(9)9.

       01  WS-NEW-ROUTE.
           05  WS-NEW-PATH         PIC X(128).
           05  WS-NEW-HANDLER      PIC X(30).
           05  WS-RT-SUB           PIC 9(2) COMP.

       01  WS-FATAL-MSG            PIC X(80).

      *    REQUEST BUFFER. THE CLERK READS UNTIL THE FORM IS FULL.
       01  WS-RAW-BUFFER           PIC X(16384).
       01  WS-RAW-LEN              PIC 9(5) COMP.

       01  WS-READ-STATE.
           05  WS-READ-FLAG        PIC X VALUE "M".
               88  RD-MORE             VALUE "M".
               88  RD-DONE             VALUE "D".

       01  WS-READ-WORK.
           05  WS-CHUNK            PIC 9(5) COMP.
           05  WS-NEED-LEN         PIC 9(9) COMP.
           05  WS-HDR-BYTES        PIC 9(5) COMP.
           05  WS-TALLY            PIC 9(5) COMP.
           05  WS-CL-VALUE         PIC 9(9) COMP.
           05  WS-CL-START         PIC 9(5) COMP.
           05  WS-CL-LEN           PIC 9(5) COMP.
           05  WS-CL-TEXT          PIC X(32).
           05  WS-UPPER-HDR        PIC X(16384).

      *    RESPONSE ASSEMBLY. HEADERS PLUS A 60000 BYTE BODY FIT HERE.
       01  WS-OUT-BUFFER           PIC X(62000).
       01  WS-OUT-LEN              PIC 9(5) COMP.
       01  WS-OUT-PTR              PIC 9(5) COMP.
       01  WS-SENT                 PIC 9(5) COMP.

       01  WS-WRITE-STATE.
           05  WS-WRITE-FLAG       PIC X VALUE "O".
               88  WR-OK               VALUE "O".
               88  WR-FAILED           VALUE "F".

       01  WS-BODY-STATE.
           05  WS-BODY-FLAG        PIC X VALUE "N".
               88  BODY-ON             VALUE "Y".
               88  BODY-OFF            VALUE "N".

       01  WS-REASON               PIC X(32).
       01  WS-LEN-TEXT             PIC Z(5)9.
       01  WS-VERSION-TEXT         PIC X(8).
       01  WS-LOG-LINE             PIC X(900).
       01  WS-LOG-PTR              PIC 9(4) COMP.

       PROCEDURE DIVISION.
      *----------------------------------------------------------------*
       0000-MAIN.
      *    THE WHOLE FRAMEWORK IN SIX PERFORMS. THE REST IS PAPERWORK.
           PERFORM 1000-INITIALIZE
           PERFORM 1100-LOAD-APP-DEFINITION
           PERFORM 1200-READ-ENVIRONMENT-PORT
           PERFORM 1300-ADD-INTERNAL-ROUTES
           PERFORM 1400-OPEN-LISTENER
           PERFORM 1500-PRINT-BANNER
           PERFORM 2000-SERVE-ONE-REQUEST UNTIL SRV-SHUTDOWN
           STOP RUN.

      *----------------------------------------------------------------*
       1000-INITIALIZE.
      *    EVERY RECORD IS CLEARED BEFORE ANYONE IS ALLOWED TO TOUCH IT.
           INITIALIZE APP-CONFIG
           INITIALIZE ROUTE-TABLE
           INITIALIZE SCHEMA-TABLE
           INITIALIZE HTTP-REQUEST
           INITIALIZE HTTP-RESPONSE
           MOVE 8000 TO APP-PORT
           MOVE "FastCOBOL" TO APP-TITLE
           MOVE "0.1.0" TO APP-VERSION
           MOVE "/openapi.json" TO APP-OPENAPI-URL
           MOVE "/docs" TO APP-DOCS-URL
           MOVE "/redoc" TO APP-REDOC-URL
           MOVE LOW-VALUES TO WS-ADDR
           MOVE WS-CRLF TO WS-CL-KEY(1:2)
           MOVE "CONTENT-LENGTH:" TO WS-CL-KEY(3:15)
      *    SIGPIPE WOULD KILL THE SERVER THE FIRST TIME A CLIENT HANGS
      *    UP. WE IGNORE IT AND CARRY ON, AS ANY SENSIBLE CLERK WOULD.
           CALL "signal" USING BY VALUE 13 BY VALUE 1
               RETURNING WS-RC
           END-CALL
           .

      *----------------------------------------------------------------*
       1100-LOAD-APP-DEFINITION.
      *    THE PROGRAMMER WRITES THEIR ROUTES IN APPDEF.COB. WE JUST
      *    ASK POLITELY AND ACCEPT WHATEVER THEY FILL IN.
           CALL "APP-DEFINITION" USING APP-CONFIG ROUTE-TABLE
               SCHEMA-TABLE
           END-CALL
           .

      *----------------------------------------------------------------*
       1200-READ-ENVIRONMENT-PORT.
      *    OPERATORS MAY OVERRIDE THE PORT WITH AN ENVIRONMENT VARIABLE,
      *    WHICH IS THE ONLY CONFIGURATION FILE THIS SHOP EVER NEEDED.
           MOVE SPACES TO WS-ENV-PORT
           ACCEPT WS-ENV-PORT FROM ENVIRONMENT "FASTCOBOL_PORT"
           END-ACCEPT
           IF WS-ENV-PORT NOT = SPACES
               IF FUNCTION TEST-NUMVAL(FUNCTION TRIM(WS-ENV-PORT))
                   = 0
                   COMPUTE APP-PORT =
                       FUNCTION NUMVAL(FUNCTION TRIM(WS-ENV-PORT))
               END-IF
           END-IF
           .

      *----------------------------------------------------------------*
       1300-ADD-INTERNAL-ROUTES.
      *    THE FRAMEWORK SNEAKS ITS OWN ROUTES INTO YOUR TABLE, LIKE A
      *    CUCKOO LAYING EGGS IN A NEST THAT WAS NOT ITS OWN.
           MOVE APP-OPENAPI-URL TO WS-NEW-PATH
           MOVE "OPENAPI-HANDLER" TO WS-NEW-HANDLER
           PERFORM 1310-ADD-INTERNAL-ROUTE
           MOVE APP-DOCS-URL TO WS-NEW-PATH
           MOVE "SWAGGER-UI-HANDLER" TO WS-NEW-HANDLER
           PERFORM 1310-ADD-INTERNAL-ROUTE
           MOVE APP-REDOC-URL TO WS-NEW-PATH
           MOVE "REDOC-HANDLER" TO WS-NEW-HANDLER
           PERFORM 1310-ADD-INTERNAL-ROUTE
           .

       1310-ADD-INTERNAL-ROUTE.
           IF WS-NEW-PATH NOT = SPACES AND RT-COUNT < 32
               ADD 1 TO RT-COUNT
               MOVE RT-COUNT TO WS-RT-SUB
               INITIALIZE RT-ENTRY(WS-RT-SUB)
               MOVE "GET" TO RT-METHOD(WS-RT-SUB)
               MOVE WS-NEW-PATH TO RT-PATH(WS-RT-SUB)
               MOVE WS-NEW-HANDLER TO RT-HANDLER(WS-RT-SUB)
               MOVE 200 TO RT-SUCCESS-STATUS(WS-RT-SUB)
               SET RT-IS-INTERNAL(WS-RT-SUB) TO TRUE
           END-IF
           .

      *----------------------------------------------------------------*
       1400-OPEN-LISTENER.
           IF APP-PORT < 1 OR APP-PORT > 65535
               MOVE "ERROR:    Port out of range for sockaddr_in"
                   TO WS-FATAL-MSG
               PERFORM 9000-FATAL
           END-IF
           CALL "socket" USING BY VALUE 2 1 0 RETURNING WS-SOCK
           END-CALL
           IF WS-SOCK < 0
               MOVE "ERROR:    socket() refused to open a listener"
                   TO WS-FATAL-MSG
               PERFORM 9000-FATAL
           END-IF
      *    SO_REUSEADDR. MACOS SPELLS IT 65535/4, LINUX SPELLS IT 1/2.
      *    WE TRY THE MAC SPELLING FIRST, THE LINUX ONE IF THAT FAILS.
      *    NEITHER FAILURE IS WORTH A LINE IN THE LOG.
           CALL "setsockopt" USING BY VALUE WS-SOCK 65535 4
               BY REFERENCE WS-ONE BY VALUE 4 RETURNING WS-RC
           END-CALL
           IF WS-RC NOT = 0
               CALL "setsockopt" USING BY VALUE WS-SOCK 1 2
                   BY REFERENCE WS-ONE BY VALUE 4 RETURNING WS-RC
               END-CALL
           END-IF
           PERFORM 1410-SET-PORT-BYTES
           MOVE X"1002" TO WS-ADDR-FAM
           PERFORM 1450-CALL-BIND
      *    IF THE BSD LAYOUT WAS REJECTED, TRY THE LINUX LAYOUT.
           IF WS-RC NOT = 0
               MOVE X"0200" TO WS-ADDR-FAM
               PERFORM 1450-CALL-BIND
           END-IF
           IF WS-RC NOT = 0
               MOVE "ERROR:    [Errno 98] Address already in use"
                   TO WS-FATAL-MSG
               PERFORM 9000-FATAL
           END-IF
           CALL "listen" USING BY VALUE WS-SOCK 16 RETURNING WS-RC
           END-CALL
           .

       1410-SET-PORT-BYTES.
      *    NETWORK BYTE ORDER: BIG-ENDIAN, WHICH IS HOW THE PORT NUMBER
      *    WAS ALWAYS WRITTEN ON THE COVER SHEET ANYWAY.
           MOVE APP-PORT TO WS-PORT-NUM
           DIVIDE WS-PORT-NUM BY 256 GIVING WS-PORT-HI
               REMAINDER WS-PORT-LO
           END-DIVIDE
           MOVE FUNCTION CHAR(WS-PORT-HI + 1) TO WS-ADDR-PORT(1:1)
           MOVE FUNCTION CHAR(WS-PORT-LO + 1) TO WS-ADDR-PORT(2:1)
           .

       1450-CALL-BIND.
           CALL "bind" USING BY VALUE WS-SOCK BY REFERENCE WS-ADDR
               BY VALUE 16 RETURNING WS-RC
           END-CALL
           .

      *----------------------------------------------------------------*
       1500-PRINT-BANNER.
      *    THE BANNER IS PRINTED IN THE EXACT FORM THE OPERATOR EXPECTS
      *    FROM UVICORN, BECAUSE THE OPERATOR HAS NEVER SEEN ANYTHING
      *    ELSE AND WOULD NOT KNOW WHAT TO MAKE OF IT.
           CALL "getpid" RETURNING WS-PID
           END-CALL
           MOVE WS-PID TO WS-PID-TEXT
           MOVE APP-PORT TO WS-PORT-TEXT
           DISPLAY "INFO:     Started server process ["
               FUNCTION TRIM(WS-PID-TEXT) "]"
           END-DISPLAY
           DISPLAY "INFO:     Waiting for application startup."
           END-DISPLAY
           DISPLAY "INFO:     Application startup complete."
           END-DISPLAY
           DISPLAY "INFO:     FastCOBOL running on http://0.0.0.0:"
               FUNCTION TRIM(WS-PORT-TEXT)
               " (Press CTRL+C to quit)"
           END-DISPLAY
           .

      *----------------------------------------------------------------*
       2000-SERVE-ONE-REQUEST.
      *    ACCEPT, READ, ROUTE, WRITE, FORGET. REPEAT UNTIL HEAT DEATH.
      *    NOTHING SETS SRV-SHUTDOWN. CTRL-C DOES, IN ITS OWN WAY.
           CALL "accept" USING BY VALUE WS-SOCK BY VALUE 0 0
               RETURNING WS-CLIENT
           END-CALL
           IF WS-CLIENT >= 0
               PERFORM 2100-HANDLE-CONNECTION
           END-IF
           .

       2100-HANDLE-CONNECTION.
           PERFORM 2200-READ-REQUEST
           IF WS-RAW-LEN > 0
               PERFORM 2300-DISPATCH-REQUEST
           END-IF
           CALL "close" USING BY VALUE WS-CLIENT
           END-CALL
           .

      *----------------------------------------------------------------*
       2200-READ-REQUEST.
      *    READ UNTIL THE HEADERS ARE COMPLETE AND THE BODY IS THERE,
      *    OR UNTIL THE FORM (16384 BYTES) IS FULL, WHICHEVER FIRST.
           MOVE 0 TO WS-RAW-LEN
           MOVE 0 TO WS-NEED-LEN
           SET RD-MORE TO TRUE
           PERFORM 2210-READ-ONE-CHUNK UNTIL RD-DONE
           .

       2210-READ-ONE-CHUNK.
           IF WS-NEED-LEN > 0 AND WS-RAW-LEN >= WS-NEED-LEN
               SET RD-DONE TO TRUE
           ELSE
               COMPUTE WS-CHUNK = WS-RAW-LIMIT - WS-RAW-LEN
               IF WS-CHUNK = 0
                   SET RD-DONE TO TRUE
               ELSE
                   PERFORM 2220-READ-FROM-SOCKET
               END-IF
           END-IF
           .

       2220-READ-FROM-SOCKET.
           CALL "read" USING BY VALUE WS-CLIENT
               BY REFERENCE WS-RAW-BUFFER(WS-RAW-LEN + 1:)
               BY VALUE WS-CHUNK
               RETURNING WS-N
           END-CALL
           IF WS-N > 0
               ADD WS-N TO WS-RAW-LEN
               IF WS-NEED-LEN = 0
                   PERFORM 2230-LOOK-FOR-HEADER-END
               END-IF
           ELSE
      *        CLIENT HUNG UP, OR THE FORM WAS NEVER FILLED IN.
               SET RD-DONE TO TRUE
           END-IF
           .

       2230-LOOK-FOR-HEADER-END.
           MOVE 0 TO WS-TALLY
           IF WS-RAW-LEN >= 4
               INSPECT WS-RAW-BUFFER(1:WS-RAW-LEN) TALLYING WS-TALLY
                   FOR CHARACTERS BEFORE INITIAL WS-HDR-TERM
               IF WS-TALLY + 4 <= WS-RAW-LEN
                   COMPUTE WS-HDR-BYTES = WS-TALLY + 4
                   PERFORM 2240-READ-CONTENT-LENGTH
               END-IF
           END-IF
           .

       2240-READ-CONTENT-LENGTH.
      *    THE CONTENT-LENGTH HEADER IS FOUND BY SHOUTING AT THE
      *    HEADERS IN UPPER CASE. THIS IS WHAT PASSES FOR CASE-BLIND
      *    COMPARISON IN THIS DIVISION.
           MOVE 0 TO WS-CL-VALUE
           MOVE FUNCTION UPPER-CASE(WS-RAW-BUFFER(1:WS-HDR-BYTES))
               TO WS-UPPER-HDR
           MOVE 0 TO WS-TALLY
           INSPECT WS-UPPER-HDR(1:WS-HDR-BYTES) TALLYING WS-TALLY
               FOR CHARACTERS BEFORE INITIAL WS-CL-KEY
           IF WS-TALLY + 17 <= WS-HDR-BYTES
               COMPUTE WS-CL-START = WS-TALLY + 18
               PERFORM 2250-PARSE-CL-VALUE
           END-IF
           COMPUTE WS-NEED-LEN = WS-HDR-BYTES + WS-CL-VALUE
           IF WS-NEED-LEN > WS-RAW-LIMIT
               MOVE WS-RAW-LIMIT TO WS-NEED-LEN
           END-IF
           .

       2250-PARSE-CL-VALUE.
           MOVE 0 TO WS-CL-LEN
           IF WS-CL-START <= WS-HDR-BYTES
               INSPECT WS-RAW-BUFFER(WS-CL-START:
                   WS-HDR-BYTES - WS-CL-START + 1)
                   TALLYING WS-CL-LEN
                   FOR CHARACTERS BEFORE INITIAL WS-CRLF
           END-IF
           IF WS-CL-LEN > 0 AND WS-CL-LEN <= 32
               MOVE WS-RAW-BUFFER(WS-CL-START:WS-CL-LEN) TO WS-CL-TEXT
               IF WS-CL-TEXT(1:1) IS NUMERIC
                   IF FUNCTION TEST-NUMVAL(FUNCTION TRIM(WS-CL-TEXT))
                       = 0
                       COMPUTE WS-CL-VALUE =
                           FUNCTION NUMVAL(FUNCTION TRIM(WS-CL-TEXT))
                   END-IF
               END-IF
           END-IF
           .

      *----------------------------------------------------------------*
       2300-DISPATCH-REQUEST.
      *    HTTP-PARSE FILLS THE FORM IN. ROUTER DECIDES WHO GETS IT.
           INITIALIZE HTTP-REQUEST
           CALL "HTTP-PARSE" USING WS-RAW-BUFFER WS-RAW-LEN
               HTTP-REQUEST
           END-CALL
      *    THE CLIENT ADDRESS IS ALWAYS LOOPBACK. WE SERVE ONE OFFICE
      *    AND THE OPERATOR IS ALWAYS IN THE NEXT ROOM.
           MOVE "127.0.0.1" TO REQ-CLIENT-ADDR
           INITIALIZE HTTP-RESPONSE
           CALL "ROUTER" USING APP-CONFIG ROUTE-TABLE SCHEMA-TABLE
               HTTP-REQUEST HTTP-RESPONSE
           END-CALL
           IF RESP-STATUS = 0
               PERFORM 2310-INTERNAL-ERROR
           END-IF
           PERFORM 2400-SERIALIZE-RESPONSE
           PERFORM 2500-WRITE-RESPONSE
           PERFORM 2600-LOG-ACCESS
           .

       2310-INTERNAL-ERROR.
      *    THE ROUTER RETURNED WITHOUT FILLING IN A STATUS. THIS IS
      *    THE SAME AS AN UNHANDLED EXCEPTION, AND IS TREATED AS SUCH.
           MOVE 500 TO RESP-STATUS
           MOVE "application/json" TO RESP-CONTENT-TYPE
           MOVE '{"detail":"Internal Server Error"}' TO RESP-BODY
           MOVE 34 TO RESP-BODY-LEN
           .

      *----------------------------------------------------------------*
       2400-SERIALIZE-RESPONSE.
      *    HEADERS ARE WRITTEN IN THE ORDER A 1985 VENDOR DOCUMENTED.
      *    NOBODY HAS EVER REQUESTED A DIFFERENT ORDER.
           PERFORM 2410-LOOKUP-REASON
           IF RESP-CONTENT-TYPE = SPACES
               MOVE "application/json" TO RESP-CONTENT-TYPE
           END-IF
           SET BODY-OFF TO TRUE
           IF RESP-STATUS NOT = 204 AND NOT REQ-IS-HEAD
               SET BODY-ON TO TRUE
           END-IF
           MOVE RESP-BODY-LEN TO WS-LEN-TEXT
           MOVE SPACES TO WS-OUT-BUFFER
           MOVE 1 TO WS-OUT-PTR
           STRING "HTTP/1.1 " DELIMITED BY SIZE
                  RESP-STATUS DELIMITED BY SIZE
                  " " DELIMITED BY SIZE
                  FUNCTION TRIM(WS-REASON) DELIMITED BY SIZE
                  WS-CRLF DELIMITED BY SIZE
                  INTO WS-OUT-BUFFER WITH POINTER WS-OUT-PTR
           END-STRING
           STRING "content-type: " DELIMITED BY SIZE
                  FUNCTION TRIM(RESP-CONTENT-TYPE) DELIMITED BY SIZE
                  WS-CRLF DELIMITED BY SIZE
                  INTO WS-OUT-BUFFER WITH POINTER WS-OUT-PTR
           END-STRING
      *    A 204 MUST NOT CARRY A CONTENT-LENGTH. RFC 9110 SAYS SO.
           IF RESP-STATUS NOT = 204
               STRING "content-length: " DELIMITED BY SIZE
                      FUNCTION TRIM(WS-LEN-TEXT) DELIMITED BY SIZE
                      WS-CRLF DELIMITED BY SIZE
                      INTO WS-OUT-BUFFER WITH POINTER WS-OUT-PTR
               END-STRING
           END-IF
           STRING "server: fastcobol" DELIMITED BY SIZE
                  WS-CRLF DELIMITED BY SIZE
                  "connection: close" DELIMITED BY SIZE
                  WS-CRLF DELIMITED BY SIZE
                  WS-CRLF DELIMITED BY SIZE
                  INTO WS-OUT-BUFFER WITH POINTER WS-OUT-PTR
           END-STRING
           IF BODY-ON AND RESP-BODY-LEN > 0
               STRING RESP-BODY(1:RESP-BODY-LEN) DELIMITED BY SIZE
                   INTO WS-OUT-BUFFER WITH POINTER WS-OUT-PTR
               END-STRING
           END-IF
           COMPUTE WS-OUT-LEN = WS-OUT-PTR - 1
           .

       2410-LOOKUP-REASON.
      *    THE REASON PHRASES ARE COPIED FROM THE RFC, WHICH IS
      *    THE ONLY BOOK WE ARE ALLOWED TO OPEN IN THIS SHOP.
           EVALUATE RESP-STATUS
               WHEN 200
                   MOVE "OK" TO WS-REASON
               WHEN 201
                   MOVE "Created" TO WS-REASON
               WHEN 204
                   MOVE "No Content" TO WS-REASON
               WHEN 301
                   MOVE "Moved Permanently" TO WS-REASON
               WHEN 302
                   MOVE "Found" TO WS-REASON
               WHEN 307
                   MOVE "Temporary Redirect" TO WS-REASON
               WHEN 400
                   MOVE "Bad Request" TO WS-REASON
               WHEN 401
                   MOVE "Unauthorized" TO WS-REASON
               WHEN 403
                   MOVE "Forbidden" TO WS-REASON
               WHEN 404
                   MOVE "Not Found" TO WS-REASON
               WHEN 405
                   MOVE "Method Not Allowed" TO WS-REASON
               WHEN 422
                   MOVE "Unprocessable Entity" TO WS-REASON
               WHEN 500
                   MOVE "Internal Server Error" TO WS-REASON
               WHEN OTHER
                   MOVE "Unknown" TO WS-REASON
           END-EVALUATE
           .

       2500-WRITE-RESPONSE.
      *    THE KERNEL MAY ACCEPT ONLY PART OF WHAT WE SEND. WE KEEP
      *    ASKING UNTIL EVERYTHING HAS GONE OUT THE DOOR.
           MOVE 0 TO WS-SENT
           SET WR-OK TO TRUE
           PERFORM 2510-WRITE-ONE-CHUNK
               UNTIL WS-SENT >= WS-OUT-LEN OR WR-FAILED
           .

       2510-WRITE-ONE-CHUNK.
           COMPUTE WS-CHUNK = WS-OUT-LEN - WS-SENT
           CALL "write" USING BY VALUE WS-CLIENT
               BY REFERENCE WS-OUT-BUFFER(WS-SENT + 1:)
               BY VALUE WS-CHUNK
               RETURNING WS-N
           END-CALL
           IF WS-N > 0
               ADD WS-N TO WS-SENT
           ELSE
               SET WR-FAILED TO TRUE
           END-IF
           .

      *----------------------------------------------------------------*
       2600-LOG-ACCESS.
      *    ONE LINE PER REQUEST, IN THE UVICORN FORMAT. THE LOG IS THE
      *    ONLY PART OF THE SYSTEM THAT THE OPERATOR READS ON PURPOSE.
           IF REQ-VERSION = SPACES
               MOVE "HTTP/1.1" TO WS-VERSION-TEXT
           ELSE
               MOVE REQ-VERSION TO WS-VERSION-TEXT
           END-IF
           MOVE SPACES TO WS-LOG-LINE
           MOVE 1 TO WS-LOG-PTR
           STRING "INFO:     127.0.0.1:0 - " DELIMITED BY SIZE
                  WS-DQ DELIMITED BY SIZE
                  FUNCTION TRIM(REQ-METHOD) DELIMITED BY SIZE
                  " " DELIMITED BY SIZE
                  FUNCTION TRIM(REQ-PATH) DELIMITED BY SIZE
                  INTO WS-LOG-LINE WITH POINTER WS-LOG-PTR
           END-STRING
           IF REQ-QUERY-LEN > 0
               STRING "?" DELIMITED BY SIZE
                      REQ-QUERY(1:REQ-QUERY-LEN) DELIMITED BY SIZE
                      INTO WS-LOG-LINE WITH POINTER WS-LOG-PTR
               END-STRING
           END-IF
           STRING " " DELIMITED BY SIZE
                  FUNCTION TRIM(WS-VERSION-TEXT) DELIMITED BY SIZE
                  WS-DQ DELIMITED BY SIZE
                  " " DELIMITED BY SIZE
                  RESP-STATUS DELIMITED BY SIZE
                  " " DELIMITED BY SIZE
                  FUNCTION TRIM(WS-REASON) DELIMITED BY SIZE
                  INTO WS-LOG-LINE WITH POINTER WS-LOG-PTR
           END-STRING
           DISPLAY FUNCTION TRIM(WS-LOG-LINE)
           END-DISPLAY
           .

      *----------------------------------------------------------------*
       9000-FATAL.
      *    THE JOB HAS FAILED. THE MESSAGE GOES TO THE OPERATOR'S
      *    CONSOLE (STDERR) AND THE PROGRAM STOPS WITH A NONZERO CODE,
      *    WHICH IS WHAT PASSED FOR GRACEFUL SHUTDOWN IN 1985.
           DISPLAY WS-FATAL-MSG UPON SYSERR
           END-DISPLAY
           MOVE 1 TO RETURN-CODE
           STOP RUN
           .

       END PROGRAM FASTCOBOL.

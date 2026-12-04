      *================================================================*
      * APP-DEFINITION  -  THE "DECORATORS" OF THE INVENTORY API       *
      * MIRRORS: the top of main.py:                                   *
      *     app = FastAPI(title=..., version=..., description=...)     *
      *     class Item(BaseModel): ...                                 *
      *     @app.get("/") ... @app.delete("/items/{item_id}") ...      *
      * CALLED ONCE BY FASTCOBOL AT STARTUP. NOTHING HERE TOUCHES THE  *
      * NETWORK OR THE FILE. IT ONLY FILLS THE TABLES.                 *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. APP-DEFINITION.
       AUTHOR. ASDRUBAL IVAN SUAREZ RIVERA.
       DATE-WRITTEN. 2026-12-04.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-PRM-NAME                 PIC X(32).
       01  WS-PRM-IN                   PIC X(8).
       01  WS-PRM-TYPE                 PIC X(8).
       01  WS-PRM-REQUIRED             PIC X.
       01  WS-PRM-DEFAULT              PIC X(32).
       01  WS-FLD-NAME                 PIC X(32).
       01  WS-FLD-TYPE                 PIC X(8).
       01  WS-FLD-REQUIRED             PIC X.
       01  WS-FLD-MAXLEN               PIC 9(4).
       LINKAGE SECTION.
       COPY APPCFG.
       COPY ROUTES.
       COPY SCHEMAS.
       PROCEDURE DIVISION USING APP-CONFIG ROUTE-TABLE SCHEMA-TABLE.
      *----------------------------------------------------------------*
      * 0000  MAIN. APP FIRST, THEN THE MODELS, THEN THE ROUTES.       *
      *----------------------------------------------------------------*
       0000-MAIN.
           PERFORM 1000-DEFINE-APP
           PERFORM 2000-DEFINE-SCHEMAS
           PERFORM 3000-DEFINE-ROUTES
           GOBACK.

      *----------------------------------------------------------------*
      * 1000  FastAPI(title=..., version=..., description=...). THE    *
      * DOC URLS ARE LEFT ALONE: FASTCOBOL SET THEM BEFORE CALLING US. *
      *----------------------------------------------------------------*
       1000-DEFINE-APP.
           MOVE "FastCOBOL Inventory API" TO APP-TITLE
           MOVE "1.0.0" TO APP-VERSION
           MOVE "The FastAPI tutorial, rewritten in COBOL. Every item
      -        " lives in an indexed file that replaces your Postgres.
      -        " Please do not ask about Y2K."
               TO APP-DESCRIPTION
           MOVE 8000 TO APP-PORT.

      *----------------------------------------------------------------*
      * 2000  class Item(BaseModel). FIELDS ARE ADDED IN DECLARATION   *
      * ORDER, THE WAY PYDANTIC WOULD HAVE LISTED THEM.                *
      *----------------------------------------------------------------*
       2000-DEFINE-SCHEMAS.
           MOVE ZERO TO SC-COUNT
           PERFORM 2100-DEFINE-ITEM-SCHEMA.

       2100-DEFINE-ITEM-SCHEMA.
           ADD 1 TO SC-COUNT
           SET SC-IDX TO SC-COUNT
           INITIALIZE SC-ENTRY(SC-IDX)
           MOVE "Item" TO SC-NAME(SC-IDX)
           MOVE "name" TO WS-FLD-NAME
           MOVE "string" TO WS-FLD-TYPE
           MOVE "Y" TO WS-FLD-REQUIRED
           MOVE 50 TO WS-FLD-MAXLEN
           PERFORM 2900-ADD-FIELD
           MOVE "description" TO WS-FLD-NAME
           MOVE "string" TO WS-FLD-TYPE
           MOVE "N" TO WS-FLD-REQUIRED
           MOVE ZERO TO WS-FLD-MAXLEN
           PERFORM 2900-ADD-FIELD
           MOVE "price" TO WS-FLD-NAME
           MOVE "number" TO WS-FLD-TYPE
           MOVE "Y" TO WS-FLD-REQUIRED
           MOVE ZERO TO WS-FLD-MAXLEN
           PERFORM 2900-ADD-FIELD
           MOVE "tax" TO WS-FLD-NAME
           MOVE "number" TO WS-FLD-TYPE
           MOVE "N" TO WS-FLD-REQUIRED
           MOVE ZERO TO WS-FLD-MAXLEN
           PERFORM 2900-ADD-FIELD.

       2900-ADD-FIELD.
           ADD 1 TO SC-FIELD-COUNT(SC-IDX)
           SET SC-FLD-IDX TO SC-FIELD-COUNT(SC-IDX)
           MOVE WS-FLD-NAME TO SC-FLD-NAME(SC-IDX, SC-FLD-IDX)
           MOVE WS-FLD-TYPE TO SC-FLD-TYPE(SC-IDX, SC-FLD-IDX)
           MOVE WS-FLD-REQUIRED TO SC-FLD-REQUIRED(SC-IDX, SC-FLD-IDX)
           MOVE WS-FLD-MAXLEN TO SC-FLD-MAX-LENGTH(SC-IDX, SC-FLD-IDX).

      *----------------------------------------------------------------*
      * 3000  THE ROUTE DECORATORS. ORDER MATTERS ONLY FOR READABILITY.*
      *----------------------------------------------------------------*
       3000-DEFINE-ROUTES.
           MOVE ZERO TO RT-COUNT
           PERFORM 3100-ROUTE-READ-ROOT
           PERFORM 3200-ROUTE-HEALTH-CHECK
           PERFORM 3300-ROUTE-LIST-ITEMS
           PERFORM 3400-ROUTE-CREATE-ITEM
           PERFORM 3500-ROUTE-READ-ITEM
           PERFORM 3600-ROUTE-UPDATE-ITEM
           PERFORM 3700-ROUTE-DELETE-ITEM.

      * @app.get("/")
       3100-ROUTE-READ-ROOT.
           PERFORM 3900-NEW-ROUTE
           MOVE "GET" TO RT-METHOD(RT-IDX)
           MOVE "/" TO RT-PATH(RT-IDX)
           MOVE "READ-ROOT" TO RT-HANDLER(RT-IDX)
           MOVE 200 TO RT-SUCCESS-STATUS(RT-IDX).

      * @app.get("/health")
       3200-ROUTE-HEALTH-CHECK.
           PERFORM 3900-NEW-ROUTE
           MOVE "GET" TO RT-METHOD(RT-IDX)
           MOVE "/health" TO RT-PATH(RT-IDX)
           MOVE "HEALTH-CHECK" TO RT-HANDLER(RT-IDX)
           MOVE 200 TO RT-SUCCESS-STATUS(RT-IDX).

      * @app.get("/items/") with skip and limit query parameters
       3300-ROUTE-LIST-ITEMS.
           PERFORM 3900-NEW-ROUTE
           MOVE "GET" TO RT-METHOD(RT-IDX)
           MOVE "/items/" TO RT-PATH(RT-IDX)
           MOVE "LIST-ITEMS" TO RT-HANDLER(RT-IDX)
           MOVE 200 TO RT-SUCCESS-STATUS(RT-IDX)
           MOVE "items" TO RT-TAG(RT-IDX)
           MOVE "skip" TO WS-PRM-NAME
           MOVE "query" TO WS-PRM-IN
           MOVE "integer" TO WS-PRM-TYPE
           MOVE "N" TO WS-PRM-REQUIRED
           MOVE "0" TO WS-PRM-DEFAULT
           PERFORM 3950-ADD-PARAM
           MOVE "limit" TO WS-PRM-NAME
           MOVE "10" TO WS-PRM-DEFAULT
           PERFORM 3950-ADD-PARAM.

      * @app.post("/items/", status_code=201) with body Item
       3400-ROUTE-CREATE-ITEM.
           PERFORM 3900-NEW-ROUTE
           MOVE "POST" TO RT-METHOD(RT-IDX)
           MOVE "/items/" TO RT-PATH(RT-IDX)
           MOVE "CREATE-ITEM" TO RT-HANDLER(RT-IDX)
           MOVE 201 TO RT-SUCCESS-STATUS(RT-IDX)
           MOVE "items" TO RT-TAG(RT-IDX)
           MOVE "Item" TO RT-BODY-SCHEMA(RT-IDX)
           MOVE "Item" TO RT-RESPONSE-SCHEMA(RT-IDX).

      * @app.get("/items/{item_id}") with q query parameter
       3500-ROUTE-READ-ITEM.
           PERFORM 3900-NEW-ROUTE
           MOVE "GET" TO RT-METHOD(RT-IDX)
           MOVE "/items/{item_id}" TO RT-PATH(RT-IDX)
           MOVE "READ-ITEM" TO RT-HANDLER(RT-IDX)
           MOVE 200 TO RT-SUCCESS-STATUS(RT-IDX)
           MOVE "items" TO RT-TAG(RT-IDX)
           MOVE "item_id" TO WS-PRM-NAME
           MOVE "path" TO WS-PRM-IN
           MOVE "integer" TO WS-PRM-TYPE
           MOVE "Y" TO WS-PRM-REQUIRED
           MOVE SPACES TO WS-PRM-DEFAULT
           PERFORM 3950-ADD-PARAM
           MOVE "q" TO WS-PRM-NAME
           MOVE "query" TO WS-PRM-IN
           MOVE "string" TO WS-PRM-TYPE
           MOVE "N" TO WS-PRM-REQUIRED
           PERFORM 3950-ADD-PARAM.

      * @app.put("/items/{item_id}") with body Item
       3600-ROUTE-UPDATE-ITEM.
           PERFORM 3900-NEW-ROUTE
           MOVE "PUT" TO RT-METHOD(RT-IDX)
           MOVE "/items/{item_id}" TO RT-PATH(RT-IDX)
           MOVE "UPDATE-ITEM" TO RT-HANDLER(RT-IDX)
           MOVE 200 TO RT-SUCCESS-STATUS(RT-IDX)
           MOVE "items" TO RT-TAG(RT-IDX)
           MOVE "Item" TO RT-BODY-SCHEMA(RT-IDX)
           MOVE "item_id" TO WS-PRM-NAME
           MOVE "path" TO WS-PRM-IN
           MOVE "integer" TO WS-PRM-TYPE
           MOVE "Y" TO WS-PRM-REQUIRED
           MOVE SPACES TO WS-PRM-DEFAULT
           PERFORM 3950-ADD-PARAM.

      * @app.delete("/items/{item_id}", status_code=204)
       3700-ROUTE-DELETE-ITEM.
           PERFORM 3900-NEW-ROUTE
           MOVE "DELETE" TO RT-METHOD(RT-IDX)
           MOVE "/items/{item_id}" TO RT-PATH(RT-IDX)
           MOVE "DELETE-ITEM" TO RT-HANDLER(RT-IDX)
           MOVE 204 TO RT-SUCCESS-STATUS(RT-IDX)
           MOVE "items" TO RT-TAG(RT-IDX)
           MOVE "item_id" TO WS-PRM-NAME
           MOVE "path" TO WS-PRM-IN
           MOVE "integer" TO WS-PRM-TYPE
           MOVE "Y" TO WS-PRM-REQUIRED
           MOVE SPACES TO WS-PRM-DEFAULT
           PERFORM 3950-ADD-PARAM.

      *----------------------------------------------------------------*
      * 3900  OPEN A NEW ROUTE SLOT. INITIALIZE CLEARS IT FIRST SO     *
      * NOTHING FROM A PREVIOUS RUN LEAKS INTO THE TABLE.              *
      *----------------------------------------------------------------*
       3900-NEW-ROUTE.
           ADD 1 TO RT-COUNT
           SET RT-IDX TO RT-COUNT
           INITIALIZE RT-ENTRY(RT-IDX).

      *----------------------------------------------------------------*
      * 3950  APPEND ONE PARAMETER (WS-PRM-*) TO THE CURRENT ROUTE.   *
      *----------------------------------------------------------------*
       3950-ADD-PARAM.
           ADD 1 TO RT-PARAM-COUNT(RT-IDX)
           SET RT-PRM-IDX TO RT-PARAM-COUNT(RT-IDX)
           MOVE WS-PRM-NAME TO RT-PRM-NAME(RT-IDX, RT-PRM-IDX)
           MOVE WS-PRM-IN TO RT-PRM-IN(RT-IDX, RT-PRM-IDX)
           MOVE WS-PRM-TYPE TO RT-PRM-TYPE(RT-IDX, RT-PRM-IDX)
           MOVE WS-PRM-REQUIRED TO RT-PRM-REQUIRED(RT-IDX, RT-PRM-IDX)
           MOVE WS-PRM-DEFAULT TO RT-PRM-DEFAULT(RT-IDX, RT-PRM-IDX).

       END PROGRAM APP-DEFINITION.

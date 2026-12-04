# FastCOBOL — Implementation Spec (contract for all implementers)

FastCOBOL is a satirical but **working** port of FastAPI to COBOL (GnuCOBOL 3.2,
`cobc` is installed at `/opt/homebrew/bin/cobc`). It serves real HTTP over libc
sockets, routes by a declarative route table, validates JSON bodies against
"Pydantic" schemas, returns FastAPI-shaped 422 errors and generates an OpenAPI
document with Swagger UI.

The reference Python implementation is FastAPI
(https://github.com/fastapi/fastapi), e.g. `fastapi/routing.py`,
`fastapi/openapi/utils.py`, `fastapi/openapi/docs.py`,
`fastapi/exception_handlers.py`. Match its
observable behaviour (status codes, JSON shapes) where this spec says so.

## Layout

```
fastcobol/
  copybooks/   SHARED CONTRACT - DO NOT EDIT (ask the orchestrator instead)
  src/         framework programs
  app/         example application (the "main.py" of a user)
  tests/       end-to-end tests (bash + curl)
  bin/         build output
  Makefile
```

Build (the orchestrator owns the Makefile):

```
cobc -x -Wall -I copybooks -o bin/fastcobol src/FASTCOBOL.cob src/*.cob app/*.cob
```

All programs are linked into ONE executable. `CALL identifier` (dynamic call by
name held in a data item) works and resolves to any PROGRAM-ID in the
executable — this is how route handlers are dispatched.

## Idiomatic COBOL rules (MANDATORY)

- **Fixed format.** Sequence area cols 1-6 blank, indicator col 7 (`*` for
  comments), Area A starts col 8, Area B col 12, nothing past col 72.
- Reserved words and data names in UPPER CASE. Literals may be any case.
- Four divisions in order: IDENTIFICATION, ENVIRONMENT (when needed), DATA,
  PROCEDURE. Every program has `AUTHOR.` and `DATE-WRITTEN.` paragraphs and
  ends with `END PROGRAM <name>.`
- One PROGRAM-ID per logical unit; several programs per source file are OK
  (one after another, each with END PROGRAM).
- Shared records come **only** from `COPY <name>.` of the copybooks.
- Data names prefixed by section: `WS-` working storage, `LS-` linkage,
  `LK-` is NOT used.
- Use level-88 condition names for flags and states; never test `= "Y"`
  directly when an 88 exists. Use `SET ... TO TRUE`.
- PROCEDURE DIVISION is organised in numbered paragraphs:
  `0000-MAIN`, `1000-INITIALIZE`, `2000-PROCESS-...`, `9000-...`,
  with `PERFORM ... THRU ...-EXIT` or plain `PERFORM`. Main paragraph ends
  with `GOBACK.` (subprograms) or `STOP RUN.` (main program only).
- **No GO TO** (except `GO TO xxxx-EXIT` inside a THRU range, sparingly).
- Prefer `EVALUATE TRUE` over nested IFs, `PERFORM VARYING` for loops,
  `SEARCH` for table lookups, `STRING ... WITH POINTER` / `UNSTRING` /
  `INSPECT` for text, `FUNCTION TRIM`, `FUNCTION UPPER-CASE`,
  `FUNCTION LOWER-CASE`, `FUNCTION NUMVAL`, reference modification `X(A:B)`.
- Explicit scope terminators always: END-IF, END-EVALUATE, END-PERFORM,
  END-CALL, END-STRING, END-SEARCH, END-COMPUTE...
- Comment banner at top of each program describing purpose and which FastAPI
  module it mirrors. Satirical comments welcome but keep them short.
- Must compile cleanly with `cobc -Wall` (warnings about unused data are OK).

## Call interfaces (PROGRAM-IDs and USING lists)

| PROGRAM-ID | Source | USING |
|---|---|---|
| `FASTCOBOL` (main) | src/FASTCOBOL.cob | — |
| `APP-DEFINITION` | app/APPDEF.cob | APP-CONFIG ROUTE-TABLE SCHEMA-TABLE |
| `HTTP-PARSE` | src/HTTPPARSE.cob | LS-RAW-BUFFER PIC X(16384), LS-RAW-LEN PIC 9(5) COMP, HTTP-REQUEST |
| `QUERY-PARSE` | src/HTTPPARSE.cob | HTTP-REQUEST REQUEST-PARAMS |
| `ROUTER` | src/ROUTER.cob | APP-CONFIG ROUTE-TABLE SCHEMA-TABLE HTTP-REQUEST HTTP-RESPONSE |
| `HTTP-EXCEPTION` | src/EXCHAND.cob | HTTP-RESPONSE, LS-STATUS PIC 9(3), LS-DETAIL PIC X(256) |
| `JSON-WRITER` | src/JSONWRT.cob | JSON-BUFFER |
| `JSON-RESPOND` | src/JSONWRT.cob | JSON-BUFFER HTTP-RESPONSE |
| `BODY-VALIDATE` | src/VALIDATE.cob | HTTP-REQUEST REQUEST-PARAMS SCHEMA-TABLE, LS-SCHEMA-NAME PIC X(32), VALIDATION-ERRORS |
| `VALIDATION-RESPONSE` | src/VALIDATE.cob | VALIDATION-ERRORS HTTP-RESPONSE |
| `OPENAPI-HANDLER` | src/OPENAPI.cob | APP-CONFIG ROUTE-TABLE SCHEMA-TABLE HTTP-RESPONSE |
| `SWAGGER-UI-HANDLER` | src/DOCS.cob | APP-CONFIG ROUTE-TABLE SCHEMA-TABLE HTTP-RESPONSE |
| `REDOC-HANDLER` | src/DOCS.cob | APP-CONFIG ROUTE-TABLE SCHEMA-TABLE HTTP-RESPONSE |
| user handlers | app/*.cob | HTTP-REQUEST REQUEST-PARAMS HTTP-RESPONSE |

## Behaviour

### FASTCOBOL (main) — mirrors `applications.py` + uvicorn
1. INITIALIZE all records. Defaults: port 8000, openapi `/openapi.json`,
   docs `/docs`, redoc `/redoc`, title "FastCOBOL", version "0.1.0".
2. `CALL "APP-DEFINITION" USING APP-CONFIG ROUTE-TABLE SCHEMA-TABLE`.
3. Environment variable `FASTCOBOL_PORT` overrides APP-PORT if set.
4. Append internal routes (RT-IS-INTERNAL, method GET) for non-blank
   APP-OPENAPI-URL → `OPENAPI-HANDLER`, APP-DOCS-URL → `SWAGGER-UI-HANDLER`,
   APP-REDOC-URL → `REDOC-HANDLER`.
5. socket/setsockopt(SO_REUSEADDR)/bind 0.0.0.0:port/listen via
   `CALL "socket" USING BY VALUE 2 1 0 RETURNING ...` etc. sockaddr_in:
   try BSD layout first (`X"1002"` + port big-endian + 4 zero bytes IP +
   8 zero bytes); if bind fails retry Linux layout (`X"0200"` + port...).
   macOS SOL_SOCKET=65535 SO_REUSEADDR=4; Linux SOL_SOCKET=1 SO_REUSEADDR=2
   (try both, ignore failure).
6. Print uvicorn-style banner:
   `INFO:     Started server process [<pid>]` (CALL "getpid"),
   `INFO:     Waiting for application startup.`,
   `INFO:     Application startup complete.`,
   `INFO:     FastCOBOL running on http://0.0.0.0:8000 (Press CTRL+C to quit)`.
7. Loop forever: accept → read until `\r\n\r\n` seen, then keep reading until
   Content-Length body bytes received (buffer 16384) → `HTTP-PARSE` →
   `ROUTER` → serialize response → write (loop until all bytes written) →
   close. Serialization: `HTTP/1.1 <status> <reason>\r\n`,
   `content-type: <RESP-CONTENT-TYPE>\r\n`, `content-length: <n>\r\n`,
   `server: fastcobol\r\n`, `connection: close\r\n\r\n`, body. For HEAD
   requests omit the body. Reasons for at least 200 201 204 307 400 404 405
   422 500. Status 204 sends no body.
8. Log each request uvicorn-style:
   `INFO:     127.0.0.1:0 - "GET /items/1 HTTP/1.1" 200 OK`
   (client address via getpeername is optional; `127.0.0.1` fallback is fine).

### HTTP-PARSE / QUERY-PARSE — mirrors starlette Request
- Request line → REQ-METHOD, REQ-PATH (split at `?`, percent-decoded,
  `+` stays `+` in the path), REQ-QUERY (raw), REQ-VERSION.
- Headers: name lower-cased, value with leading spaces trimmed, max 32.
- Body: bytes after `\r\n\r\n`, length = content-length (bounded by what was
  read and 8192).
- QUERY-PARSE: split REQ-QUERY on `&`, then `=`, percent-decode name and
  value, `+` → space. Append to QP-ENTRY (max 16). Does NOT touch PP- / BF-.

### ROUTER — mirrors `routing.py` + `exception_handlers.py`
1. INITIALIZE a local REQUEST-PARAMS and VALIDATION-ERRORS.
   Defaults on HTTP-RESPONSE: status 200, content-type `application/json`,
   body length 0.
2. Strip one trailing `/` from the request path when comparing, EXCEPT the
   root `/` (so `/items` and `/items/` both match template `/items/`).
3. For each route, match segment by segment; `{name}` segments capture into
   PP-ENTRY. If path matches but method differs, remember it.
   No match: 404 `{"detail":"Not Found"}`. Path matched, method didn't:
   405 `{"detail":"Method Not Allowed"}`.
4. Internal route: `CALL RT-HANDLER(RT-IDX) USING APP-CONFIG ROUTE-TABLE
   SCHEMA-TABLE HTTP-RESPONSE` and return.
5. `CALL "QUERY-PARSE"`. Then for each declared RT-PARAM:
   - path + integer: value must be an optional `-` followed by digits, else
     VE entry type `int_parsing`, loc `path`,name, msg
     `Input should be a valid integer, unable to parse string as an integer`,
     input the string value (S).
   - query: if absent and required → `missing`, loc `query`,name,
     msg `Field required`, input null (N). If absent and RT-PRM-DEFAULT is
     not spaces → append QP-ENTRY with the default. If present and integer
     type, validate like above (loc `query`). number → `float_parsing`,
     `Input should be a valid number, unable to parse string as a number`.
6. If RT-BODY-SCHEMA not spaces: `CALL "BODY-VALIDATE"`.
7. If VE-COUNT > 0: `CALL "VALIDATION-RESPONSE"` and return (422).
8. Set RESP-STATUS to RT-SUCCESS-STATUS (200 if zero), then
   `CALL RT-HANDLER(RT-IDX) USING HTTP-REQUEST REQUEST-PARAMS HTTP-RESPONSE
   ON EXCEPTION` → 500 `{"detail":"Internal Server Error"}`.

`HTTP-EXCEPTION` (EXCHAND.cob): sets RESP-STATUS, content-type
`application/json`, body `{"detail":"<escaped trimmed LS-DETAIL>"}` (use
JSON-WRITER + JSON-RESPOND). Mirrors `raise HTTPException(...)`.

### JSON-WRITER / JSON-RESPOND — mirrors `encoders.py`
See the comment block in `copybooks/JSONBUF.cpy`. Commas between members are
managed with JB-DEPTH and JB-NEED-COMMA(depth). Escape `"` `\` and control
characters (`\n`, `\r`, `\t`, others as `\u00XX`). No whitespace in output.
Numbers: `0`, `-3`, `10.5`, `0.25` (never `10.5000`, never `+0010`).
JSON-RESPOND moves JB-DATA(1:JB-LEN) to RESP-BODY, sets RESP-BODY-LEN and
content-type `application/json` (status untouched).

### BODY-VALIDATE / VALIDATION-RESPONSE — mirrors Pydantic + FastAPI 422
- Parse REQ-BODY(1:REQ-BODY-LEN) as a **flat** JSON object (values: strings
  with escapes incl. `\uXXXX` for ASCII, numbers, true/false/null; nested
  objects/arrays may be skipped/stored raw). Fill BF-ENTRY.
- Empty body or not an object / malformed: one VE entry type `json_invalid`,
  loc `body` + `0`... FastAPI actually emits
  `{"type":"json_invalid","loc":["body",<pos>],"msg":"JSON decode error",...}`;
  use VE-LOC-2 = the 0-based character position as text and msg
  `JSON decode error`, input `{}` raw (R). If the body is empty, use
  type `missing`, loc `body` with VE-LOC-2 spaces, msg `Field required`,
  input null.
- For each schema field: missing & required → `missing` loc body,field,
  msg `Field required`, input = the raw body (R, truncated to 512).
  Type checks (Pydantic lax mode):
  string field: JSON string OK; else `string_type`, `Input should be a valid
  string`. integer field: JSON integer number OK, numeric string of digits
  OK; else `int_parsing` (string) / `int_type` `Input should be a valid
  integer`. number field: number OK, numeric string OK; else `float_parsing`
  / `float_type` `Input should be a valid number`. boolean field: true/false
  OK, else `bool_parsing`, `Input should be a valid boolean, unable to
  interpret input`. Max length: `string_too_long`,
  `String should have at most <n> characters`.
  null for an optional field is OK.
- VALIDATION-RESPONSE: status 422, body
  `{"detail":[{"type":..,"loc":[..],"msg":..,"input":..}, ...]}`. If
  VE-LOC-2 is spaces, loc has one element. If VE-LOC-2 is all digits AND
  VE-LOC-1 is `body` AND type is `json_invalid`, render it as a JSON number.

### OPENAPI-HANDLER — mirrors `openapi/utils.py`
OpenAPI **3.1.0** JSON: `info` {title, version, description if non-blank},
`paths` grouped by RT-PATH (several methods per path object), each operation:
`tags` (if RT-TAG non-blank), `summary` (RT-SUMMARY, or generated from the
handler name like FastAPI: `READ-ITEM` → `Read Item`), `operationId`
(handler lower-cased, `-`→`_`, plus `_` + path with non-alnum → `_` +
`_` + method lower — e.g. `read_item_items__item_id__get`),
`parameters` (path params from template, typed via RT-PARAM if declared;
query params from RT-PARAM) with `{"name","in","required","schema":{"type","title"}}`,
`requestBody` with `$ref` to `#/components/schemas/<RT-BODY-SCHEMA>` and
`"required":true`, `responses` with the success status → `"Successful
Response"` (content application/json, schema `$ref` to RT-RESPONSE-SCHEMA or
`{}`), plus `"422"` "Validation Error" → `$ref`
`#/components/schemas/HTTPValidationError` when the route has params or a
body. `components.schemas`: one object per SCHEMA-TABLE entry
(`properties` with `type` + `title` (field name title-cased with `_`→space),
`maxLength` when set, `required` list, `"type":"object"`, `"title"`), plus
FastAPI's `HTTPValidationError` and `ValidationError` definitions. Skip
RT-IS-INTERNAL routes. Content-type `application/json`.

### SWAGGER-UI-HANDLER / REDOC-HANDLER — mirrors `openapi/docs.py`
Return `text/html; charset=utf-8` pages equivalent to
`get_swagger_ui_html` / `get_redoc_html` (CDN
`https://cdn.jsdelivr.net/npm/swagger-ui-dist@5/...`, redoc
`https://cdn.jsdelivr.net/npm/redoc@2/bundles/redoc.standalone.js`), title
`<APP-TITLE> - Swagger UI` / `- ReDoc`, pointing at APP-OPENAPI-URL.

### Example app (app/) — mirrors the FastAPI tutorial
Persistence via an **ORGANIZATION IS INDEXED** file `items.dat`
(RECORD KEY item id) — the mainframe way. See the app agent brief.

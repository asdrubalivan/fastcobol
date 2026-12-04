<p align="center">
  <a href="https://github.com/asdrubalivan/fastcobol"><img src="docs/img/logo.svg" alt="FastCOBOL" width="420"></a>
</p>
<p align="center">
  <em>FastAPI, but in COBOL. Yes, really. It compiles with GnuCOBOL.</em>
</p>

# FastCOBOL

> FastAPI framework, high performance*, easy to learn**, fast to code***, ready for production since 1959.
>
> <sub>\* single-threaded &nbsp; \*\* if you were born before 1965 &nbsp; \*\*\* measured in punch cards per hour</sub>

**FastCOBOL** is a satirical (but **actually working**) port of
[FastAPI](https://fastapi.tiangolo.com) to idiomatic COBOL (GnuCOBOL 3.2).
It speaks real HTTP by calling libc's `socket()`/`accept()`, routes requests
through a declarative table, validates JSON against "Pydantic models", returns
422 errors in exactly the same shape as FastAPI, generates OpenAPI 3.1
(checked against the real FastAPI output) and serves Swagger UI and ReDoc. The
database is an `ORGANIZATION IS INDEXED` file, as God and IBM intended.

```
$ make run
INFO:     Started server process [4242]
INFO:     Waiting for application startup.
INFO:     Application startup complete.
INFO:     FastCOBOL running on http://0.0.0.0:8000 (Press CTRL+C to quit)
INFO:     127.0.0.1:0 - "GET /items/1 HTTP/1.1" 200 OK
```

## Side by side

<table>
<tr><th>FastAPI (Python)</th><th>FastCOBOL</th></tr>
<tr><td>

```python
app = FastAPI(title="Inventory")

class Item(BaseModel):
    name: str = Field(max_length=50)
    price: float

@app.get("/items/{item_id}")
def read_item(item_id: int,
              q: str | None = None):
    ...
```

</td><td>

```cobol
       MOVE "Inventory" TO APP-TITLE
       ADD 1 TO SC-COUNT
       SET SC-IDX TO SC-COUNT
       MOVE "Item" TO SC-NAME(SC-IDX)
       ...
       ADD 1 TO RT-COUNT
       SET RT-IDX TO RT-COUNT
       MOVE "GET"  TO RT-METHOD(RT-IDX)
       MOVE "/items/{item_id}"
                   TO RT-PATH(RT-IDX)
       MOVE "READ-ITEM"
                   TO RT-HANDLER(RT-IDX)
       ...
```

</td></tr>
<tr><td>9 lines</td><td>~60 lines. Far more <i>enterprise</i>.</td></tr>
</table>

## Requirements and installation

```bash
brew install gnucobol        # or: apt install gnucobol4 / gnucobol
cd fastcobol
make build                   # compiles everything into a single executable
make run                     # http://localhost:8000/docs
make test                    # 42 end-to-end tests with curl
./demo.sh                    # guided curl tour of a running server
```

Environment variables: `FASTCOBOL_PORT` (default 8000) and `FASTCOBOL_DB`
(default `items.dat`).

## The example API (`app/`)

The equivalent of the FastAPI tutorial: an inventory.

| Method | Path | Handler | Notes |
|---|---|---|---|
| GET | `/` | `READ-ROOT` | `{"message":"Hello World"}` |
| GET | `/health` | `HEALTH-CHECK` | `"mainframe":"operational"` |
| GET | `/items/` | `LIST-ITEMS` | `skip`, `limit` (int, defaults 0/10) |
| GET | `/items/{item_id}` | `READ-ITEM` | `item_id: int`, optional `q`, 404 |
| POST | `/items/` | `CREATE-ITEM` | `Item` body, 201 |
| PUT | `/items/{item_id}` | `UPDATE-ITEM` | `Item` body, 404 |
| DELETE | `/items/{item_id}` | `DELETE-ITEM` | 204 |
| GET | `/openapi.json`, `/docs`, `/redoc` | internal | auto-generated |

```bash
$ curl -s -X POST localhost:8000/items/ -d '{"name":"Floppy disk","price":"oops"}'
{"detail":[{"type":"float_parsing","loc":["body","price"],
  "msg":"Input should be a valid number, unable to parse string as a number",
  "input":"oops"}]}
```

Identical to FastAPI, byte for byte (whitespace aside). Pydantic, but with
`PIC S9(13)V9(4)`.

## Architecture: FastAPI → FastCOBOL module map

| FastAPI / Starlette | FastCOBOL | PROGRAM-ID |
|---|---|---|
| `uvicorn` + `applications.py` | `src/FASTCOBOL.cob` | `FASTCOBOL` |
| `starlette.requests` | `src/HTTPPARSE.cob` | `HTTP-PARSE`, `QUERY-PARSE` |
| `routing.py` | `src/ROUTER.cob` | `ROUTER` |
| `HTTPException` | `src/EXCHAND.cob` | `HTTP-EXCEPTION` |
| `encoders.py` | `src/JSONWRT.cob` | `JSON-WRITER`, `JSON-RESPOND` |
| Pydantic + `RequestValidationError` | `src/VALIDATE.cob` | `BODY-VALIDATE`, `VALIDATION-RESPONSE` |
| `openapi/utils.py` | `src/OPENAPI.cob` | `OPENAPI-HANDLER` |
| `openapi/docs.py` | `src/DOCS.cob` | `SWAGGER-UI-HANDLER`, `REDOC-HANDLER` |
| `Request`, `Response`, injected kwargs | `copybooks/*.cpy` | — |

Decorators are rows in `ROUTE-TABLE`. Dependency injection is
`PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS HTTP-RESPONSE`. Dispatch
is a dynamic `CALL` on the name stored in `RT-HANDLER`.

## FAQ

**Is it async?** No. We have batch windows.

**Does it scale?** Vertically. Buy a bigger mainframe.

**Type hints?** Better: `PIC 9(9)`. The type *is* the size in bytes.

**Why is everything in uppercase?** So the code can be heard from the machine
room.

**Does it support strings with trailing spaces?** They get trimmed. That is
how `FUNCTION TRIM` wanted it.

## How it was made

The project was orchestrated from a Claude Opus thread, which defined the
contract (copybooks + `SPEC.md`). Five Claude Haiku implementer agents built it
in parallel: server/parser, router, JSON/validation, OpenAPI/docs and the
example app. Each one tested against stubs; then everything was integrated and
validated end to end. Something like a 1985 COBOL team, minus the vending
machine coffee. The logo was designed by a Claude Sonnet agent.

## Limitations (features, really)

- One request at a time. Always `connection: close`.
- Request bodies up to 8 KB, responses up to 60 KB, 32 routes, 8 models.
- Flat JSON input only (nested objects are accepted but stored uninterpreted).
- Non-ASCII `\uXXXX` escapes become `?`. EBCDIC is not supported (yet).

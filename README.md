<p align="center">
  <a href="https://github.com/asdrubalivan/fastcobol"><img src="docs/img/logo.svg" alt="FastCOBOL" width="420"></a>
</p>
<p align="center">
  <em>FastAPI, pero en COBOL. Sí, en serio. Compila con GnuCOBOL.</em>
</p>

# FastCOBOL

> FastAPI framework, high performance*, easy to learn**, fast to code***, ready for production since 1959.
>
> <sub>\* single-threaded &nbsp; \*\* if you were born before 1965 &nbsp; \*\*\* measured in punch cards per hour</sub>

**FastCOBOL** es un port satírico —pero que **funciona de verdad**— de
[FastAPI](https://fastapi.tiangolo.com) a COBOL idiomático (GnuCOBOL 3.2).
Habla HTTP real llamando a `socket()`/`accept()` de libc, enruta con una
tabla declarativa, valida JSON contra "modelos Pydantic", devuelve errores 422
con la misma forma exacta que FastAPI, genera OpenAPI 3.1 (validado contra la
salida real de FastAPI) y sirve Swagger UI y ReDoc. La base de datos es un
archivo `ORGANIZATION IS INDEXED`, como Dios y IBM mandan.

```
$ make run
INFO:     Started server process [4242]
INFO:     Waiting for application startup.
INFO:     Application startup complete.
INFO:     FastCOBOL running on http://0.0.0.0:8000 (Press CTRL+C to quit)
INFO:     127.0.0.1:0 - "GET /items/1 HTTP/1.1" 200 OK
```

## Comparación lado a lado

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
<tr><td>9 líneas</td><td>~60 líneas. Mucho más <i>enterprise</i>.</td></tr>
</table>

## Requisitos e instalación

```bash
brew install gnucobol        # o: apt install gnucobol4 / gnucobol
cd fastcobol
make build                   # compila todo en un solo ejecutable
make run                     # http://localhost:8000/docs
make test                    # 42 pruebas end-to-end con curl
```

Variables de entorno: `FASTCOBOL_PORT` (por defecto 8000) y `FASTCOBOL_DB`
(por defecto `items.dat`).

## La API de ejemplo (`app/`)

El equivalente del tutorial de FastAPI: un inventario.

| Método | Ruta | Handler | Notas |
|---|---|---|---|
| GET | `/` | `READ-ROOT` | `{"message":"Hello World"}` |
| GET | `/health` | `HEALTH-CHECK` | `"mainframe":"operational"` |
| GET | `/items/` | `LIST-ITEMS` | `skip`, `limit` (int, defaults 0/10) |
| GET | `/items/{item_id}` | `READ-ITEM` | `item_id: int`, `q` opcional, 404 |
| POST | `/items/` | `CREATE-ITEM` | body `Item`, 201 |
| PUT | `/items/{item_id}` | `UPDATE-ITEM` | body `Item`, 404 |
| DELETE | `/items/{item_id}` | `DELETE-ITEM` | 204 |
| GET | `/openapi.json`, `/docs`, `/redoc` | internos | autogenerados |

```bash
$ curl -s -X POST localhost:8000/items/ -d '{"name":"Disquete","price":"oops"}'
{"detail":[{"type":"float_parsing","loc":["body","price"],
  "msg":"Input should be a valid number, unable to parse string as a number",
  "input":"oops"}]}
```

Idéntico a FastAPI, byte por byte (salvo los espacios). Pydantic, pero con
`PIC S9(13)V9(4)`.

## Arquitectura: mapa de módulos FastAPI → FastCOBOL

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
| `Request`, `Response`, kwargs inyectados | `copybooks/*.cpy` | — |

Los decoradores son filas en `ROUTE-TABLE`. La inyección de dependencias es
`PROCEDURE DIVISION USING HTTP-REQUEST REQUEST-PARAMS HTTP-RESPONSE`. El
dispatch es un `CALL` dinámico sobre el nombre guardado en `RT-HANDLER`.

## Preguntas frecuentes

**¿Es async?** No. Tenemos ventanas batch.

**¿Escala?** Verticalmente. Compra un mainframe más grande.

**¿Type hints?** Mejor: `PIC 9(9)`. El tipo *es* el tamaño en bytes.

**¿Por qué todo en mayúsculas?** Para que el código se oiga desde la sala de
máquinas.

**¿Soporta strings con espacios al final?** Se recortan. Así lo quiso
`FUNCTION TRIM`.

## Cómo se hizo

El proyecto se orquestó desde un hilo de Claude Opus, que definió el contrato
(copybooks + `SPEC.md`). Cinco agentes implementadores Claude Haiku lo
implementaron en paralelo: servidor/parser, router, JSON/validación,
OpenAPI/docs y la app de ejemplo. Cada uno probó contra stubs y después se
integró y validó end-to-end. Algo así como un equipo de COBOL de 1985, pero sin
el café de máquina.

## Limitaciones (features, en realidad)

- Un request a la vez. `connection: close` siempre.
- Cuerpos de hasta 8 KB, respuestas de hasta 60 KB, 32 rutas, 8 modelos.
- JSON de entrada plano (los objetos anidados se aceptan pero se guardan sin
  interpretar).
- `\uXXXX` fuera de ASCII se convierte en `?`. EBCDIC no está soportado (todavía).

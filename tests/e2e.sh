#!/usr/bin/env bash
# ==================================================================
# e2e.sh  -  end-to-end checks for the FastCOBOL inventory API
# Builds the server, starts it on port 18000 against a throwaway
# indexed file, drives it with curl and prints PASS/FAIL per check.
# Exit status 1 if any check fails. Satire level: the test suite is
# itself a batch job that runs overnight and writes to SYSOUT.
# ==================================================================
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
PORT=18000
BASE="http://127.0.0.1:$PORT"
WORK="$(mktemp -d)"
BODY="$WORK/body"
DB="$WORK/items.dat"
LOG="$WORK/server.log"
SERVER_PID=""
PASS=0
FAIL=0

cleanup() {
    if [ -n "$SERVER_PID" ]; then
        kill "$SERVER_PID" 2>/dev/null
        wait "$SERVER_PID" 2>/dev/null
    fi
    rm -rf "$WORK"
}
trap cleanup EXIT

# check LABEL EXPECTED ACTUAL
check() {
    if [ "$2" = "$3" ]; then
        PASS=$((PASS + 1))
        echo "PASS $1"
    else
        FAIL=$((FAIL + 1))
        echo "FAIL $1 (expected: $2 | got: $3)"
    fi
}

# req METHOD PATH [JSON-BODY]  -> prints HTTP status, body in $BODY
req() {
    if [ $# -ge 3 ]; then
        curl -s -o "$BODY" -w '%{http_code}' -X "$1" \
            -H 'content-type: application/json' \
            --data-binary "$3" "$BASE$2"
    else
        curl -s -o "$BODY" -w '%{http_code}' -X "$1" "$BASE$2"
    fi
}

# jval PYTHON-EXPR -> value of expression over parsed body `d`
# strings print raw, everything else as compact JSON
jval() {
    python3 -c '
import json, sys
try:
    d = json.load(open(sys.argv[1]))
    r = eval(sys.argv[2])
    print(r if isinstance(r, str) else json.dumps(r, separators=(",", ":")))
except Exception as e:
    print("ERR " + type(e).__name__)
' "$BODY" "$1"
}

echo "== building"
if ! make -C "$ROOT" build; then
    echo "FAIL build (make build exited non-zero)"
    exit 1
fi

echo "== starting server on port $PORT"
FASTCOBOL_PORT=$PORT FASTCOBOL_DB="$DB" "$ROOT/bin/fastcobol" >"$LOG" 2>&1 &
SERVER_PID=$!

up=0
for _ in $(seq 1 50); do
    if curl -s -o /dev/null "$BASE/"; then
        up=1
        break
    fi
    sleep 0.2
done
if [ "$up" -ne 1 ]; then
    echo "FAIL server did not answer; log follows"
    cat "$LOG"
    exit 1
fi

echo "== root and health"
code=$(req GET /)
check "GET / status" 200 "$code"
check "GET / body" '{"message":"Hello World"}' "$(jval d)"

code=$(req GET /health)
check "GET /health status" 200 "$code"
check "GET /health status ok" ok "$(jval "d['status']")"

echo "== create and read"
code=$(req POST /items/ '{"name":"Foo","price":10.5}')
check "POST /items/ status" 201 "$code"
check "POST /items/ first id" 1 "$(jval "d['item_id']")"

code=$(req POST /items/ '{"name":"Bar","description":"second","price":3,"tax":1.25}')
check "POST /items/ second id" 2 "$(jval "d['item_id']")"

code=$(req GET /items/1)
check "GET /items/1 status" 200 "$code"
check "GET /items/1 name" Foo "$(jval "d['name']")"

code=$(req GET '/items/1?q=hola')
check "GET /items/1?q=hola has q" hola "$(jval "d['q']")"

code=$(req GET /items/999)
check "GET /items/999 status" 404 "$code"
check "GET /items/999 detail" '{"detail":"Item not found"}' "$(jval d)"

echo "== validation (422)"
code=$(req GET /items/abc)
check "GET /items/abc status" 422 "$code"
check "GET /items/abc type" int_parsing "$(jval "d['detail'][0]['type']")"
check "GET /items/abc loc" '["path","item_id"]' "$(jval "d['detail'][0]['loc']")"

code=$(req POST /items/ '{"price":1}')
check "POST missing name status" 422 "$code"
check "POST missing name type" missing "$(jval "d['detail'][0]['type']")"
check "POST missing name loc" '["body","name"]' "$(jval "d['detail'][0]['loc']")"

code=$(req POST /items/ '{"name":"X","price":"abc"}')
check "POST price abc status" 422 "$code"
check "POST price abc type" float_parsing "$(jval "d['detail'][0]['type']")"

code=$(req POST /items/ '{bad json')
check "POST invalid JSON status" 422 "$code"
check "POST invalid JSON type" json_invalid "$(jval "d['detail'][0]['type']")"

echo "== lists"
code=$(req GET '/items/?limit=1')
check "GET /items/?limit=1 status" 200 "$code"
check "GET /items/?limit=1 length" 1 "$(jval "len(d)")"

code=$(req GET '/items/?skip=1')
check "GET /items/?skip=1 first id" 2 "$(jval "d[0]['item_id']")"

echo "== update and delete"
code=$(req PUT /items/1 '{"name":"Foo2","price":11}')
check "PUT /items/1 status" 200 "$code"
check "PUT /items/1 name" Foo2 "$(jval "d['name']")"

code=$(req DELETE /items/2)
check "DELETE /items/2 status" 204 "$code"
check "DELETE /items/2 empty body" 0 "$(wc -c <"$BODY" | tr -d ' ')"

code=$(req GET /items/2)
check "GET /items/2 after delete" 404 "$code"

echo "== routing and errors"
code=$(req GET /nope)
check "GET /nope status" 404 "$code"
check "GET /nope detail" '{"detail":"Not Found"}' "$(jval d)"

code=$(req DELETE /)
check "DELETE / status" 405 "$code"

echo "== documentation"
code=$(req GET /openapi.json)
check "GET /openapi.json status" 200 "$code"
check "openapi version" 3.1.0 "$(jval "d['openapi']")"
check "openapi title" "FastCOBOL Inventory API" "$(jval "d['info']['title']")"
check "openapi has item path" true "$(jval "'/items/{item_id}' in d['paths']")"

code=$(req GET /docs)
check "GET /docs status" 200 "$code"
check "GET /docs swagger-ui" yes "$(grep -q swagger-ui "$BODY" && echo yes || echo no)"

code=$(req GET /redoc)
check "GET /redoc status" 200 "$code"
check "GET /redoc redoc" yes "$(grep -q redoc "$BODY" && echo yes || echo no)"

code=$(curl -s -I -o /dev/null -w '%{http_code}' "$BASE/")
check "HEAD / status" 200 "$code"

echo
echo "SUMMARY: $PASS passed, $FAIL failed"
if [ "$FAIL" -ne 0 ]; then
    exit 1
fi
exit 0

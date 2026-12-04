#!/usr/bin/env bash
# FastCOBOL demo: runs each curl command against a running server and shows
# the command before its output.
# Usage: ./demo.sh            (server on localhost:8000)
#        BASE=http://localhost:18000 ./demo.sh

BASE="${BASE:-http://localhost:${FASTCOBOL_PORT:-8000}}"

BOLD=$'\033[1m'; CYAN=$'\033[36m'; YELLOW=$'\033[33m'; RESET=$'\033[0m'

section() {
  printf '\n%s== %s ==%s\n' "$YELLOW" "$1" "$RESET"
}

# Prints the command, runs it and pretty-prints the output when it is JSON.
run() {
  printf '\n%s$ %s%s\n' "$CYAN$BOLD" "$*" "$RESET"
  local out
  out="$(eval "$@")"
  if printf '%s' "$out" | python3 -m json.tool >/dev/null 2>&1; then
    printf '%s' "$out" | python3 -m json.tool
  else
    printf '%s\n' "$out"
  fi
}

if ! curl -s -o /dev/null "$BASE/"; then
  echo "FastCOBOL is not answering on $BASE (start it with: make run)" >&2
  exit 1
fi

LONG_NAME="$(printf 'A%.0s' {1..51})"

section "Basics"
run "curl -s '$BASE/'"
run "curl -s '$BASE/health'"

section "Create items (201)"
run "curl -s -w '\nHTTP %{http_code}\n' -X POST '$BASE/items/' -H 'content-type: application/json' -d '{\"name\":\"Floppy disk\",\"description\":\"3.5 inch\",\"price\":9.99,\"tax\":1.5}'"
run "curl -s -w '\nHTTP %{http_code}\n' -X POST '$BASE/items/' -d '{\"name\":\"Punch card\",\"price\":\"0.05\"}'"

section "Read and list"
run "curl -s '$BASE/items/1'"
run "curl -s '$BASE/items/1?q=hola'"
run "curl -s '$BASE/items/'"
run "curl -s '$BASE/items/?skip=1&limit=1'"

section "Update and delete"
run "curl -s -X PUT '$BASE/items/1' -d '{\"name\":\"Floppy disk v2\",\"price\":12}'"
run "curl -s -o /dev/null -w 'HTTP %{http_code}\n' -X DELETE '$BASE/items/2'"

section "Errors 404 / 405"
run "curl -s '$BASE/items/999'"
run "curl -s '$BASE/nope'"
run "curl -s -X DELETE '$BASE/'"

section "Pydantic-style 422 validation"
run "curl -s '$BASE/items/abc'"
run "curl -s '$BASE/items/?limit=muchos'"
run "curl -s -X POST '$BASE/items/' -d '{\"price\":1}'"
run "curl -s -X POST '$BASE/items/' -d '{\"name\":\"x\",\"price\":\"oops\"}'"
run "curl -s -X POST '$BASE/items/' -d '{\"name\":123,\"price\":1}'"
run "curl -s -X POST '$BASE/items/' -d '{bad json'"
run "curl -s -X POST '$BASE/items/' -d '{\"name\":\"$LONG_NAME\",\"price\":1}'"

section "HEAD and docs"
run "curl -s -I '$BASE/'"
run "curl -s '$BASE/openapi.json' | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d[\"openapi\"], d[\"info\"][\"title\"]); print(\"\n\".join(d[\"paths\"]))'"
run "curl -s -o /dev/null -w 'HTTP %{http_code} %{content_type}\n' '$BASE/docs'"
run "curl -s -o /dev/null -w 'HTTP %{http_code} %{content_type}\n' '$BASE/redoc'"

printf '\n%sDone. Swagger UI: %s/docs%s\n' "$BOLD" "$BASE" "$RESET"

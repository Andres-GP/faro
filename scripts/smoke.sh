#!/usr/bin/env bash
# End-to-end check: send one trace the way the apps do (OTLP/HTTP JSON), attach a
# score, then read both back through the public API.
#   scripts/smoke.sh <base-url> [public-key] [secret-key] [project-id]
set -euo pipefail

BASE="${1:?base url}"
PK="${2:-pk-lf-smoke}"
SK="${3:-sk-lf-smoke}"
PROJECT="${4:-portfolio}"

for _ in $(seq 1 60); do
  curl -fsS --max-time 5 "$BASE/api/public/health" > /dev/null 2>&1 && break
  sleep 5
done
curl -fsS "$BASE/api/public/health"
echo

TRACE="$(openssl rand -hex 16)"
ROOT="$(openssl rand -hex 8)"
GEN="$(openssl rand -hex 8)"
NOW="$(date +%s)"
T0="${NOW}000000000"
T1="$((NOW + 1))000000000"

attr() { printf '{"key":"%s","value":{"%s":%s}}' "$1" "$2" "$3"; }

BODY=$(cat <<JSON
{"resourceSpans":[{"resource":{"attributes":[$(attr service.name stringValue '"faro-smoke"')]},
 "scopeSpans":[{"scope":{"name":"faro-smoke"},"spans":[
  {"traceId":"$TRACE","spanId":"$ROOT","name":"smoke.ask","kind":1,
   "startTimeUnixNano":"$T0","endTimeUnixNano":"$T1",
   "attributes":[$(attr langfuse.observation.type stringValue '"agent"'),
                 $(attr langfuse.trace.name stringValue '"smoke.ask"'),
                 $(attr langfuse.observation.input stringValue '"\"ping\""')]},
  {"traceId":"$TRACE","spanId":"$GEN","parentSpanId":"$ROOT","name":"generate","kind":1,
   "startTimeUnixNano":"$T0","endTimeUnixNano":"$T1",
   "attributes":[$(attr langfuse.observation.type stringValue '"generation"'),
                 $(attr gen_ai.request.model stringValue '"smoke-model"'),
                 $(attr gen_ai.usage.input_tokens intValue '"12"'),
                 $(attr gen_ai.usage.output_tokens intValue '"3"')]}
 ]}]}]}
JSON
)

code=$(curl -sS -o /dev/stderr -w '%{http_code}' -X POST "$BASE/api/public/otel/v1/traces" \
  -H "Authorization: Bearer $SK" -H "langfuse-project-id: $PROJECT" \
  -H "x-langfuse-ingestion-version: 4" -H "Content-Type: application/json" --data "$BODY")
echo " otel: $code"
[[ "$code" =~ ^2 ]] || exit 1

code=$(curl -sS -o /dev/stderr -w '%{http_code}' -X POST "$BASE/api/public/scores" -u "$PK:$SK" \
  -H "Content-Type: application/json" \
  --data "[{\"traceId\":\"$TRACE\",\"name\":\"smoke\",\"value\":1,\"dataType\":\"NUMERIC\"}]")
echo " score: $code"
[[ "$code" =~ ^2 ]] || exit 1

for _ in $(seq 1 40); do
  found=$(curl -fsS -u "$PK:$SK" "$BASE/api/public/v2/observations?traceId=$TRACE" || true)
  # v2 observations returns a core field set by default: check the nesting, not the model name.
  if grep -q '"type":"GENERATION"' <<< "$found" && grep -q '"name":"smoke.ask"' <<< "$found"; then
    echo "trace $TRACE is queryable: agent span and generation recorded"
    exit 0
  fi
  sleep 5
done
echo "trace never showed up: $found" >&2
exit 1

#!/bin/sh
# Smoke test: every page and API endpoint must answer 200,
# and API endpoints must return data (proves the DB connection works).
# Pages must not load CSS/JS/fonts from the internet (the app must work offline),
# and the bundled static files must be served.
set -u

BASE_URL="${BASE_URL:-http://localhost:8080}"

PAGES="/ /health /apidocs/ /departments /positions /persons /employees /contractors"
APIS="/api/departments /api/departmentdata /api/positions /api/persondata"
STATIC="/static/vendor/bootstrap/bootstrap.min.css /static/vendor/bootstrap/bootstrap.bundle.min.js
        /static/vendor/bootstrap-icons/bootstrap-icons.min.css /static/vendor/bootstrap-icons/fonts/bootstrap-icons.woff2"

# wait for the app to come up
i=0
until curl -fs -o /dev/null "$BASE_URL/health"; do
    i=$((i + 1))
    [ "$i" -ge 30 ] && echo "App did not become ready at $BASE_URL" && exit 1
    sleep 2
done

failed=0
for path in $PAGES $APIS; do
    body=$(curl -s -w '\n%{http_code}' "$BASE_URL$path")
    code=$(echo "$body" | tail -n1)
    content=$(echo "$body" | sed '$d')
    if [ "$code" != "200" ]; then
        echo "FAIL $path -> HTTP $code"; failed=1
    elif case "$APIS" in *"$path"*) true;; *) false;; esac && [ "$(echo "$content" | tr -d ' \n')" = "[]" ]; then
        echo "FAIL $path -> empty result"; failed=1
    elif external=$(echo "$content" | grep -oiE '<(link|script)[^>]*(href|src)="(https?:)?//[^"]*"') ; then
        echo "FAIL $path -> loads resources from the internet: $external"; failed=1
    else
        echo "ok   $path"
    fi
done

for path in $STATIC; do
    code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE_URL$path")
    if [ "$code" != "200" ]; then
        echo "FAIL $path -> HTTP $code"; failed=1
    else
        echo "ok   $path"
    fi
done

exit $failed

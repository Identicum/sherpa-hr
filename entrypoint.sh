#!/bin/sh

# If INITIALIZE_DATABASE=true, creates and loads the database (db/hr_0.sql and
# db/hr_data.sql) unless it already exists, then hands over to the parent
# image's entrypoint (update-ca-certificates + flask run).
#
# Database creation connects as the postgres superuser, taken from the same
# db.env used by the db container (POSTGRES_USER / POSTGRES_PASSWORD).

set -eu

if [ "${INITIALIZE_DATABASE:-false}" = "true" ]; then
    export PGHOST="${DB_HOST:-db}"
    export PGPORT="${DB_PORT:-5432}"
    export PGUSER="${POSTGRES_USER:-postgres}"
    export PGPASSWORD="${POSTGRES_PASSWORD:-identicum}"
    export PGDATABASE=postgres
    db_name="${DB_NAME:-hrdb}"

    echo "Waiting for ${PGHOST}:${PGPORT}..."
    i=0
    until pg_isready -q; do
        i=$((i + 1))
        [ "$i" -ge 60 ] && echo "Database at ${PGHOST}:${PGPORT} is not ready, giving up." && exit 1
        sleep 2
    done

    if [ "$(psql -tAc "SELECT 1 FROM pg_database WHERE datname = '${db_name}'")" = "1" ]; then
        echo "Database ${db_name} already exists, skipping initialization."
    else
        echo "Loading hr_0.sql and hr_data.sql into ${PGHOST}:${PGPORT} as ${PGUSER}..."
        psql -v ON_ERROR_STOP=1 -f /db/hr_0.sql
        psql -v ON_ERROR_STOP=1 -f /db/hr_data.sql
        echo "Database ${db_name} initialized."
    fi
fi

# Run the parent image's (ghcr.io/identicum/python-flask) entrypoint
exec /usr/local/bin/entrypoint.sh "$@"

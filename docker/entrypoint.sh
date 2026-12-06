#!/bin/sh
# Runs every time the container starts on the server.
set -e

# Cache config/routes/views using the environment variables passed to the container.
php artisan config:cache
php artisan route:cache
php artisan view:cache

# Apply database migrations on start-up (safe to run repeatedly).
if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
  php artisan migrate --force
fi

exec "$@"

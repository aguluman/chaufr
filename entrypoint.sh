#!/bin/sh
set -e

# Export Azure App Service environment variables to make them available in SSH sessions
# This creates a system-wide profile script that loads env vars for all shells
echo "Exporting environment variables for SSH access..."
printenv | sed -n "s/^\([^=]\+\)=\(.*\)$/export \1=\2/p" | sed 's/"/\\\"/g' | sed '/=/s//="/' | sed 's/$/"/' > /etc/profile.d/azure-env.sh
chmod +x /etc/profile.d/azure-env.sh

# Also export to /etc/profile for login shells (backward compatibility)
eval $(cat /etc/profile.d/azure-env.sh)

echo "Starting SSH ..."
service ssh start

# Run migrations if MIGRATE_ON_STARTUP is set
if [ "$MIGRATE_ON_STARTUP" = "true" ]; then
    echo "Running database migrations..."
    ./migrate up || echo "Migration failed, continuing anyway..."
fi

# Start the OCaml web application
echo "Starting Chaufr application..."
exec ./chaufr
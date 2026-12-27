#!/bin/bash
# Runs once, on an empty data volume. Creates MYSQL_EXTRA_DBS and a password-less app user.
# The user gets all privileges so frameworks can create test / shadow databases (Prisma, Laravel ...).
set -euo pipefail
user="${DEVSTACK_MYSQL_USER:-dev}"

IFS=',' read -ra DBS <<< "${MYSQL_EXTRA_DBS:-}"
for db in "${DBS[@]}"; do
  db="$(echo "$db" | xargs)"; [ -z "$db" ] && continue
  echo "devstack: creating database $db"
  mysql -uroot -e "CREATE DATABASE IF NOT EXISTS \`$db\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
done

echo "devstack: creating user '$user' (no password)"
mysql -uroot <<SQL
CREATE USER IF NOT EXISTS '$user'@'%' IDENTIFIED BY '';
GRANT ALL PRIVILEGES ON *.* TO '$user'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;
SQL

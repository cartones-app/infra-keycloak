#!/usr/bin/env bash
# Dump de la base de Keycloak (usuarios, roles, clientes). Uso: respaldo.sh [motivo] (diario por defecto).
set -euo pipefail
# shellcheck source=/dev/null
. "$BIN_DIR/lib/postgres.sh"

archivo="$(respaldo_postgres keycloak_db "${1:-diario}" "pg_dump -U \"\$POSTGRES_USER\" -d keycloak -Fc")"
conservar_ultimos diario.dump 14
conservar_ultimos predeploy.dump 5
echo "$archivo"

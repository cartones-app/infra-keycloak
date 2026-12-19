#!/usr/bin/env bash
# Pruebas del hook respaldo.sh con las utilidades del repositorio de infraestructura reemplazadas por otras de utilería.
set -uo pipefail

hook="$(cd "$(dirname "$0")/../hooks" && pwd)/respaldo.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin/lib" "$tmp/bk"
cat > "$tmp/bin/lib/postgres.sh" <<'FAKE'
respaldo_postgres() {
  echo "respaldo_postgres $1 $2 $3" >> "$LLAMADAS"
  [ "${FALLA_DUMP:-}" != 1 ] || return 1
  echo "$BACKUPS_DIR/2026-12-19T030000-$2.dump"
}
conservar_ultimos() { echo "conservar_ultimos $1 $2" >> "$LLAMADAS"; }
FAKE
export LLAMADAS="$tmp/llamadas" BIN_DIR="$tmp/bin" BACKUPS_DIR="$tmp/bk"
fallos=0
codigo=0

fallo() { echo "FALLA: $1"; fallos=$((fallos + 1)); }
correr() { : > "$LLAMADAS"; "$hook" "$@" > "$tmp/salida" 2> "$tmp/errores"; codigo=$?; }

correr
[ "$codigo" -eq 0 ] || fallo "respaldo diario (salió con $codigo)"
grep -qF "respaldo_postgres keycloak_db diario pg_dump -U \"\$POSTGRES_USER\" -d keycloak -Fc" "$LLAMADAS" || fallo "contenedor o comando incorrectos: $(cat "$LLAMADAS")"
[ "$(tail -n 1 "$tmp/salida")" = "$BACKUPS_DIR/2026-12-19T030000-diario.dump" ] || fallo "no informó el dump: $(cat "$tmp/salida")"
for r in "diario.dump 14" "predeploy.dump 5"; do grep -q "conservar_ultimos $r" "$LLAMADAS" || fallo "no conserva $r"; done

correr predeploy
[ "$codigo" -eq 0 ] || fallo "respaldo previo (salió con $codigo)"
grep -q 'respaldo_postgres keycloak_db predeploy' "$LLAMADAS" || fallo "el motivo predeploy no llegó"

FALLA_DUMP=1 correr
[ "$codigo" -ne 0 ] || fallo "si el dump falla el hook debe fallar"

[ "$fallos" -eq 0 ] && echo "hooks: todos los casos pasan"
exit "$fallos"

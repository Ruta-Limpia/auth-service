#!/usr/bin/env bash
# Prueba de carga simple para ver el efecto del escalado en Docker Swarm.
#
# Manda muchos logins correctos al mismo tiempo (el login es la operacion mas
# pesada del servicio porque compara la clave con BCrypt) y mide cuanto se demoran.
# Se prueban varios escenarios: carga baja, media y alta (cantidad de peticiones
# al mismo tiempo).
#
# Uso, en la EC2 manager:
#   bash auth-service/pruebas/carga.sh                 # 200 peticiones por escenario
#   bash auth-service/pruebas/carga.sh 300 "5 20 50"   # peticiones y escenarios a mano
#
# Para comparar: correrlo con 2 replicas, escalar con swarm/escalar.sh 4 y volver a correrlo.
# Por defecto le pega al puerto 8081 del nodo (routing mesh), sin pasar por el API Gateway.
# Con URL=https://...execute-api... se prueba el API Gateway, que limita a 20 req/s
# (las respuestas 429 son el API Gateway frenando la carga).

set -uo pipefail

PETICIONES="${1:-200}"
ESCENARIOS="${2:-5 20 50}"
SERVICIO="auth_auth-service"
EMAIL="carga@rutalimpia.cl"
CLAVE="Carga.Segura123"

if [ -z "${URL:-}" ]; then
    # en Docker 29 el routing mesh no responde en localhost, se usa la IP del nodo
    IP_NODO=$(docker info --format '{{.Swarm.NodeAddr}}' 2>/dev/null || true)
    URL="http://${IP_NODO:-localhost}:8081"
fi
URL="${URL%/}"

for cmd in curl awk sort xargs; do
    command -v "$cmd" > /dev/null || { echo "Falta el comando $cmd" >&2; exit 1; }
done
case "$PETICIONES" in
    ''|*[!0-9]*) echo "La cantidad de peticiones tiene que ser un numero" >&2; exit 1 ;;
esac

replicas() {
    local r
    r=$(docker service ls --filter "name=$SERVICIO" --format '{{.Replicas}}' 2>/dev/null | head -n 1 || true)
    echo "${r:-no se pudo leer (no estas en el manager del Swarm)}"
}

# usuario de prueba (si ya existe responde 409 y se usa el mismo)
codigo=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 -X POST "$URL/api/v1/auth/registro" \
    -H 'Content-Type: application/json' \
    -d "{\"nombre\":\"Prueba Carga\",\"email\":\"$EMAIL\",\"password\":\"$CLAVE\"}" || true)
if [ "$codigo" != "201" ] && [ "$codigo" != "409" ]; then
    echo "No se pudo preparar el usuario de prueba en $URL (respuesta $codigo)" >&2
    exit 1
fi

CUERPO="{\"email\":\"$EMAIL\",\"password\":\"$CLAVE\"}"
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT

echo "Prueba de carga contra $URL"
echo "Replicas de auth-service: $(replicas)"
echo "Peticiones por escenario: $PETICIONES (login correcto)"
echo
printf '%-12s %12s %10s %10s %10s %10s %8s\n' "simultaneas" "duracion(s)" "req/s" "prom(ms)" "p95(ms)" "max(ms)" "errores"

for simultaneas in $ESCENARIOS; do
    inicio=$(date +%s.%N)
    # cada linea del resultado: codigo_http tiempo_en_segundos
    seq "$PETICIONES" | xargs -P "$simultaneas" -I{} \
        curl -s -o /dev/null --max-time 30 -w '%{http_code} %{time_total}\n' \
            -X POST "$URL/api/v1/auth/login" -H 'Content-Type: application/json' -d "$CUERPO" \
        > "$TMP" || true
    fin=$(date +%s.%N)

    sort -k2 -n "$TMP" | awk -v ini="$inicio" -v fin="$fin" -v c="$simultaneas" '
        { t[NR] = $2 * 1000; suma += $2 * 1000; if ($1 != "200") err++ }
        END {
            n = NR; dur = fin - ini
            if (n == 0) { printf "%-12s sin respuestas\n", c; exit }
            i = int(n * 0.95); if (i < n * 0.95) i++; if (i < 1) i = 1
            printf "%-12s %12.1f %10.1f %10.0f %10.0f %10.0f %8d\n", c, dur, n / dur, suma / n, t[i], t[n], err
        }'

    # resumen de los codigos que no fueron 200 (ej: 429 = API Gateway limitando)
    awk '$1 != "200" { cuenta[$1]++ } END { for (c in cuenta) printf "             codigo %s: %d\n", c, cuenta[c] }' "$TMP"
done

echo
echo "Para comparar: bash auth-service/swarm/escalar.sh 4 y vuelve a correr esta prueba."

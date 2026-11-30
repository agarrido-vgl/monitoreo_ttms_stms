#!/bin/bash
# mon_remoto.sh - Corre ats_monitor.sh en uno o varios ATS desde el jumpbox y guarda un CSV por nodo AQUI.
# No instala nada en los nodos: envia el script por ssh (bash -s) y recibe el CSV por stdout.
#   ./mon_remoto.sh                       # usa los HOSTS por defecto
#   HOSTS="10.68.213.22 10.68.213.19" CANAL=chvhdchi INTERVALO=30 ./mon_remoto.sh
#   DURACION=3600 ./mon_remoto.sh         # se detiene solo a los 3600 s (sin DURACION: Ctrl+C)
# Requiere sshpass y ats_monitor.sh en el mismo directorio.
DIR="$(cd "$(dirname "$0")" && pwd)"
HOSTS="${HOSTS:-10.68.213.22}"          # por defecto inde-11; agrega los que quieras
CANAL="${CANAL-chvhdchi}"; INTERVALO="${INTERVALO:-30}"; DURACION="${DURACION:-}"
USUARIO="${USUARIO:-vgl}"; OUT="${OUT:-./monitor_$(date +%Y%m%d_%H%M)}"
mkdir -p "$OUT"
[ -z "$SSHPASS" ] && { read -rsp "Password de $USUARIO: " SSHPASS; echo; export SSHPASS; }
pids=()
for h in $HOSTS; do
  f="$OUT/$h.csv"
  cmd="CANAL='$CANAL' INTERVALO=$INTERVALO SALIDA=- bash -s"
  [ -n "$DURACION" ] && cmd="timeout $DURACION env $cmd"
  sshpass -e ssh -o StrictHostKeyChecking=no -o ServerAliveInterval=15 "$USUARIO@$h" "$cmd" < "$DIR/ats_monitor.sh" > "$f" 2> "$OUT/$h.err" &
  pids+=($!); echo "$h -> $f"
done
trap 'kill "${pids[@]}" 2>/dev/null; echo "Detenido. CSV en $OUT"; exit' INT TERM
wait "${pids[@]}"; echo "Terminado. CSV en $OUT"

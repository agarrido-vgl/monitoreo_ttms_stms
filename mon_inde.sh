#!/bin/bash
# mon_inde.sh - Monitoreo de ttms/stms en los 11 ATS de INDE desde el jumpbox (usa mon_remoto.sh + ats_monitor.sh).
#   ./mon_inde.sh                          # todos los canales, cada 30 s, hasta Ctrl+C
#   CANAL=chvhdchi INTERVALO=10 DURACION=7200 ./mon_inde.sh
# Al terminar (o en otra terminal):  ./mon_resumen.sh ./monitor_<fecha>
DIR="$(cd "$(dirname "$0")" && pwd)"
export HOSTS="10.68.213.2 10.68.213.10 10.68.213.11 10.68.213.3 10.68.213.13 10.68.213.4 10.68.213.18 10.68.213.19 10.68.213.20 10.68.213.21 10.68.213.22"
export CANAL="${CANAL-}"            # vacio = todos los canales
exec "$DIR/mon_remoto.sh"

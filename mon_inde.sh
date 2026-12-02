#!/bin/bash
# mon_inde.sh - Monitoreo de ttms/stms en los ATS de INDE y/o LCON desde el jumpbox (usa mon_remoto.sh + ats_monitor.sh).
#   ./mon_inde.sh                          # grupo INDE (11 nodos), todos los canales, cada 30 s, hasta Ctrl+C
#   GRUPO=lcon ./mon_inde.sh               # grupo LCON (6 nodos)
#   GRUPO=todos ./mon_inde.sh              # INDE + LCON (17 nodos)
#   CANAL=chvhdchi INTERVALO=10 DURACION=7200 ./mon_inde.sh
# Al terminar (o en otra terminal):  ./mon_resumen.sh ./monitor_<fecha>
DIR="$(cd "$(dirname "$0")" && pwd)"
source "$DIR/nodos.sh"
export HOSTS="${!N[*]}"
export CANAL="${CANAL-}"            # vacio = todos los canales
exec "$DIR/mon_remoto.sh"

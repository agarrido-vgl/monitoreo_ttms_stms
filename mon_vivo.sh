#!/bin/bash
# mon_vivo.sh - Tablero en vivo (terminal/WSL) de ttms/stms de los 11 ATS de INDE.
# Lanza la captura (mon_inde.sh) en segundo plano y redibuja una tabla cada REFRESCO s con la ultima ventana de cada nodo.
#   ./mon_vivo.sh                              # todos los canales, ventana de 10 s
#   CANAL=chvhdchi INTERVALO=10 ./mon_vivo.sh
#   DIR=./monitor_xxx ./mon_vivo.sh            # solo mirar una captura que ya esta corriendo (no lanza nada)
# Colores (p95 de ttms en segmentos/manifest): amarillo >= ADV ms, rojo >= CRIT ms. Los umbrales son referencia, ajustalos.
# Ctrl+C detiene el tablero y la captura.
D0="$(cd "$(dirname "$0")" && pwd)"
for a in mon_inde.sh mon_remoto.sh ats_monitor.sh; do [ -f "$D0/$a" ] || { echo "Falta $a en $D0 (necesitas: mon_inde.sh mon_remoto.sh ats_monitor.sh mon_vivo.sh)"; exit 1; }; done
INTERVALO="${INTERVALO:-10}"; REFRESCO="${REFRESCO:-$INTERVALO}"; ADV="${ADV:-2000}"; CRIT="${CRIT:-3000}"
if [ -z "$DIR" ]; then
  command -v sshpass >/dev/null || { echo "Falta sshpass (sudo apt install sshpass)"; exit 1; }
  DIR="./monitor_$(date +%Y%m%d_%H%M)"
  [ -z "$SSHPASS" ] && { read -rsp "Password de vgl: " SSHPASS; echo; }
  export SSHPASS OUT="$DIR" INTERVALO CANAL="${CANAL-}"
  mkdir -p "$DIR"
  bash "$D0/mon_inde.sh" > "$DIR/launcher.log" 2>&1 &
  CAP=$!
  trap 'kill $CAP 2>/dev/null; pkill -P $CAP 2>/dev/null; tput cnorm; echo; echo "Detenido. Datos en $DIR (resumen: ./mon_resumen.sh $DIR)"; exit' INT TERM
  sleep 3
else
  trap 'tput cnorm; echo; exit' INT TERM
fi
declare -A N=([10.68.213.2]=inde-1 [10.68.213.10]=inde-2 [10.68.213.11]=inde-3 [10.68.213.3]=inde-4 [10.68.213.13]=inde-5 [10.68.213.4]=inde-6 [10.68.213.18]=inde-7 [10.68.213.19]=inde-8 [10.68.213.20]=inde-9 [10.68.213.21]=inde-10 [10.68.213.22]=inde-11)
tput civis
while true; do
  clear
  echo "INDE - ttms/stms en vivo | canal: ${CANAL:-todos} | ventana ${INTERVALO}s | $(date '+%H:%M:%S') | rojo>=${CRIT}ms  amarillo>=${ADV}ms"
  printf "%-8s %-8s | %-22s | %-22s | %-22s\n" "" "" "MANIFEST (p95, ms)" "SEGMENTOS (p95, ms)" "SISTEMA"
  printf "%-8s %-8s | %6s %7s %7s | %6s %7s %7s | %6s %6s %7s\n" nodo hora n ttms stms n ttms stms "BW" "IOPS" "mem_MB"
  printf "%s\n" "------------------+------------------------+------------------------+----------------------"
  for ip in "${!N[@]}"; do echo "${N[$ip]} $ip"; done | sort -t- -k2 -n | while read nodo ip; do
    f="$DIR/$ip.csv"
    l=$(tail -n 1 "$f" 2>/dev/null); [ -z "$l" ] || [[ "$l" == ts,* ]] && { e=$(cat "$DIR/$ip.err" "$DIR/launcher.log" 2>/dev/null | tr "\n" " " | cut -c1-90); printf "%-8s (sin datos aun) \033[31m%s\033[0m\n" "$nodo" "$e"; continue; }
    echo "$nodo|$l" | awk -F'[,|]' -v adv="$ADV" -v crit="$CRIT" '
      function p(v,w){ return sprintf("%" w "s", (v==""?"-":v)) }
      function col(v,t){ if(v=="")return t; return (v+0>=crit)?"\033[31m" t "\033[0m":(v+0>=adv)?"\033[33m" t "\033[0m":"\033[32m" t "\033[0m" }
      { printf "%-8s %-8s | %s %s %s | %s %s %s | %s %s %s\n", $1, substr($2,12,8),
          p($4,6), col($6,p($6,7)), p($8,7), p($9,6), col($11,p($11,7)), p($13,7), p($15,6), p($16+$17,6), p($21,7) }'
  done
  sleep "$REFRESCO"
done

#!/bin/bash
# nodos.sh - Mapeo IP -> nombre de los ATS de INDE y LCON. Fuente comun para
# mon_inde.sh, mon_vivo.sh y mon_resumen.sh (sourced, no se ejecuta solo).
# Selecciona el grupo a monitorear con GRUPO=inde (default) | lcon | todos.
declare -A N_INDE=([10.68.213.2]=inde-1 [10.68.213.10]=inde-2 [10.68.213.11]=inde-3 [10.68.213.3]=inde-4 [10.68.213.13]=inde-5 [10.68.213.4]=inde-6 [10.68.213.18]=inde-7 [10.68.213.19]=inde-8 [10.68.213.20]=inde-9 [10.68.213.21]=inde-10 [10.68.213.22]=inde-11)
declare -A N_LCON=([10.68.213.178]=lcon-1 [10.68.213.179]=lcon-2 [10.68.213.180]=lcon-3 [10.68.213.181]=lcon-4 [10.68.213.182]=lcon-5 [10.68.213.183]=lcon-6)
declare -A N_TODOS=()
for ip in "${!N_INDE[@]}"; do N_TODOS[$ip]="${N_INDE[$ip]}"; done
for ip in "${!N_LCON[@]}"; do N_TODOS[$ip]="${N_LCON[$ip]}"; done

GRUPO="${GRUPO:-inde}"
declare -A N=()
case "$GRUPO" in
  inde)  for ip in "${!N_INDE[@]}";  do N[$ip]="${N_INDE[$ip]}";  done ;;
  lcon)  for ip in "${!N_LCON[@]}";  do N[$ip]="${N_LCON[$ip]}";  done ;;
  todos) for ip in "${!N_TODOS[@]}"; do N[$ip]="${N_TODOS[$ip]}"; done ;;
  *) echo "GRUPO invalido: '$GRUPO' (usa inde|lcon|todos)" >&2; return 1 2>/dev/null || exit 1 ;;
esac

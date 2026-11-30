#!/bin/bash
# mon_resumen.sh <directorio con los CSV> - Une los CSV por nodo y resume ttms/stms por ATS.
# Genera <dir>/consolidado.csv (con columna nodo) y muestra: por nodo, p95 maximo y promedio de manifest y segmentos
# (ttms y stms) y la hora del pico. Ventanas sin solicitudes se ignoran.
D="${1:?uso: $0 <directorio>}"
declare -A N=([10.68.213.2]=inde-1 [10.68.213.10]=inde-2 [10.68.213.11]=inde-3 [10.68.213.3]=inde-4 [10.68.213.13]=inde-5 [10.68.213.4]=inde-6 [10.68.213.18]=inde-7 [10.68.213.19]=inde-8 [10.68.213.20]=inde-9 [10.68.213.21]=inde-10 [10.68.213.22]=inde-11)
out="$D/consolidado.csv"; : > "$out"; first=1
for f in "$D"/*.csv; do
  [ "$(basename "$f")" = consolidado.csv ] && continue
  ip=$(basename "$f" .csv); nodo="${N[$ip]:-$ip}"
  if [ $first = 1 ]; then head -1 "$f" | sed 's/^/nodo,/' > "$out"; first=0; fi
  tail -n +2 "$f" | sed "s/^/$nodo,/" >> "$out"
done
echo "Consolidado: $out"; echo
awk -F, 'NR>1 {
  n=$1; if($4+0>0){ c[n]++; ms[n]+=$6; if($6+0>=mm[n]){mm[n]=$6+0; mt[n]=$2}; mstm[n]+=$8; if($8+0>mst[n])mst[n]=$8+0 }
  if($9+0>0){ cs[n]++; ss[n]+=$11; if($11+0>=sm[n]){sm[n]=$11+0; stt[n]=$2}; sstm[n]+=$13; if($13+0>sst[n])sst[n]=$13+0 }
  names[n]=1 }
 END{ printf "%-9s | %-26s | %-26s\n","nodo","MANIFEST ttms p95 (prom/max)  stms p95 max","SEGMENTOS ttms p95 (prom/max)  stms p95 max";
  for(n in names) printf "%-9s | %5.0f / %5.0f ms  stms %5.0f | %5.0f / %5.0f ms  stms %5.0f   pico %s\n", n, (c[n]?ms[n]/c[n]:0), mm[n], mst[n], (cs[n]?ss[n]/cs[n]:0), sm[n], sst[n], stt[n] }' "$out" | sort -t- -k2 -n

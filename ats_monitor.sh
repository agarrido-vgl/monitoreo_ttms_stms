#!/bin/bash
# ats_monitor.sh - Registra cada INTERVALO segundos, en un CSV, latencia (ttms/stms), IOPS, memoria y BW.
# Correr EN EL NODO ATS a monitorear (ej: ats-edge-inde-11), idealmente en screen/tmux o con nohup.
#   CANAL=chvhdchi INTERVALO=30 ./ats_monitor.sh            (Ctrl+C para detener)
#   SALIDA=-  escribe el CSV por stdout (lo usa mon_remoto.sh desde un jumpbox)
#   nohup env CANAL=chvhdchi ./ats_monitor.sh >/dev/null 2>&1 &
# Variables: CANAL (vacio = todos), INTERVALO=30, LOG=/var/log/trafficserver/custom_ats_ok.log,
#            BOND=bond1, SALIDA=/tmp/ats_monitor_<host>_<fecha>.csv, DISCOS regex de dispositivos.
# Manifest vs segmento: se clasifica por extension de la URL, cubre HLS y DASH del mismo canal:
#   manifest = .m3u8 (HLS) o .mpd (DASH); segmento = el resto (.ts de HLS, .m4s/.mp4 de DASH, etc).
CANAL="${CANAL:-}"; INTERVALO="${INTERVALO:-30}"
LOG="${LOG:-/var/log/trafficserver/custom_ats_ok.log}"
BOND="${BOND:-bond1}"
DISCOS="${DISCOS:-^(sd[a-z]+|nvme[0-9]+n[0-9]+|vd[a-z]+)$}"
SALIDA="${SALIDA:-/tmp/ats_monitor_$(hostname -s)_$(date +%Y%m%d_%H%M).csv}"


H="ts,canal,manifest_n,manifest_ttms_p50,manifest_ttms_p95,manifest_ttms_p99,manifest_stms_p95,seg_n,seg_ttms_p50,seg_ttms_p95,seg_ttms_p99,seg_stms_p95,http_no200,bw_tx_${BOND}_gbps,iops_r,iops_w,await_ms,util_max_pct,mem_total_mb,mem_avail_mb,mem_cached_mb,swap_used_mb,load1,tcp_retrans_s"
if [ "$SALIDA" = "-" ]; then echo "$H"; else echo "$H" > "$SALIDA"; echo "Registrando en $SALIDA cada ${INTERVALO}s (canal='${CANAL:-todos}'). Ctrl+C para detener." >&2; fi

disk_snap(){ awk -v re="$DISCOS" '$3 ~ re {print $3,$4,$8,$7,$10,$13}' /proc/diskstats; } # dev rd wr rd_ms wr_ms ticks
net_bytes(){ awk -v b="$BOND:" '$1==b {print $10}' /proc/net/dev; }
retrans(){ awk '/^Tcp:/ {if(!h){for(i=1;i<=NF;i++)if($i=="RetransSegs")c=i;h=1}else print $c}' /proc/net/snmp; }

off=$(stat -c %s "$LOG" 2>/dev/null || echo 0)   # arranca desde "ahora"
pd=$(disk_snap); pn=$(net_bytes); pr=$(retrans); pt=$(date +%s)

while true; do
  sleep "$INTERVALO"
  now=$(date +%s); dt=$((now-pt)); [ "$dt" -le 0 ] && dt=1
  # --- lineas nuevas del log (maneja rotacion) ---
  size=$(stat -c %s "$LOG" 2>/dev/null || echo 0)
  [ "$size" -lt "$off" ] && off=0
  tmp=$(mktemp)
  tail -c +$((off+1)) "$LOG" 2>/dev/null | head -c $((size-off)) | awk -v canal="$CANAL" '
    {
      n=split($0,f," "); u=""; tt=""; stv=""; rc=""
      for(i=1;i<=n;i++){ k=index(f[i],"="); if(k>0){ key=substr(f[i],1,k-1); v=substr(f[i],k+1)
        if(key=="url")u=v; else if(key=="ttms")tt=v; else if(key=="stms")stv=v; else if(key=="res_code")rc=v } }
      if(u=="") next
      split(u,p,"/"); if(canal!="" && p[4]!=canal) next
      print ((u ~ /\.m3u8|\.mpd/)?"m":"s"), tt+0, (stv==""?"-":stv+0), rc
    }' > "$tmp"
  pc(){ # $1 clase $2 columna(2=ttms,3=stms) -> p50,p95,p99
    awk -v c="$1" -v col="$2" '$1==c && $col!="-" {print $col}' "$tmp" | sort -n | awk '{a[NR]=$1} END{
      if(!NR){print ",,"; exit}
      i=int(NR*0.5+0.999999);if(i<1)i=1; p50=a[i]; i=int(NR*0.95+0.999999);if(i<1)i=1; p95=a[i]; i=int(NR*0.99+0.999999);if(i<1)i=1; p99=a[i]
      print p50","p95","p99 }'; }
  mn=$(awk '$1=="m"' "$tmp" | wc -l); sn=$(awk '$1=="s"' "$tmp" | wc -l)
  bad=$(awk '$4!="200" && $4!="206" && $4!="304"' "$tmp" | wc -l)
  mt=$(pc m 2); ms=$(pc m 3 | cut -d, -f2); st=$(pc s 2); ss=$(pc s 3 | cut -d, -f2)
  lat="${mn},${mt},${ms},${sn},${st},${ss},${bad}"
  rm -f "$tmp"
  off=$size
  # --- BW del bond ---
  cn=$(net_bytes); bw=$(awk -v a="${pn:-0}" -v b="${cn:-0}" -v dt="$dt" 'BEGIN{printf "%.2f",(b-a)*8/1e9/dt}')
  # --- disco ---
  cd=$(disk_snap)
  dk=$(printf "%s\n---\n%s\n" "$pd" "$cd" | awk -v dt="$dt" '
    /^---$/ {s=1; next}
    !s {pr[$1]=$2; pw[$1]=$3; prm[$1]=$4; pwm[$1]=$5; pt[$1]=$6; next}
    { dr+=$2-pr[$1]; dw+=$3-pw[$1]; ms+=($4-prm[$1])+($5-pwm[$1]); u=($6-pt[$1])/(dt*10); if(u>um)um=u }
    END{ io=dr+dw; printf "%.0f,%.0f,%.2f,%.1f", dr/dt, dw/dt, (io>0?ms/io:0), um }')
  # --- memoria / carga / retransmisiones ---
  mem=$(awk '/MemTotal/{t=$2}/MemAvailable/{a=$2}/^Cached/{c=$2}/SwapTotal/{st=$2}/SwapFree/{sf=$2}END{printf "%d,%d,%d,%d",t/1024,a/1024,c/1024,(st-sf)/1024}' /proc/meminfo)
  load=$(cut -d' ' -f1 /proc/loadavg)
  cr=$(retrans); rt=$(awk -v a="${pr:-0}" -v b="${cr:-0}" -v dt="$dt" 'BEGIN{printf "%.1f",(b-a)/dt}')

  fila="$(date '+%Y-%m-%d %H:%M:%S'),${CANAL:-todos},${lat},${bw},${dk},${mem},${load},${rt}"
  if [ "$SALIDA" = "-" ]; then echo "$fila"; else echo "$fila" >> "$SALIDA"; fi
  pd=$cd; pn=$cn; pr=$cr; pt=$now
done

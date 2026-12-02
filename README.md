# monitoreo_inde

Herramientas en bash para monitorear la latencia (`ttms`/`stms`), IOPS, memoria y ancho de
banda de los ATS (Apache Traffic Server) de INDE (11 nodos) y LCON (6 nodos), desde un
jumpbox, sin instalar nada en los nodos.

## Scripts

| Script | Donde corre | Para que sirve |
|---|---|---|
| [mon_vivo.sh](./mon_vivo.sh) | Jumpbox | Tablero en vivo: lanza la captura y redibuja una tabla cada N segundos con el estado de los nodos del grupo elegido (`GRUPO`). Es el punto de entrada mas comodo. |
| [mon_inde.sh](./mon_inde.sh) | Jumpbox | Arma la lista de hosts del grupo elegido (`GRUPO`, ver [nodos.sh](./nodos.sh)) y llama a `mon_remoto.sh`. |
| [nodos.sh](./nodos.sh) | Jumpbox | Mapeo IP -> nombre de los ATS de INDE y LCON; se sourcea desde `mon_inde.sh`, `mon_vivo.sh` y `mon_resumen.sh`. |
| [mon_remoto.sh](./mon_remoto.sh) | Jumpbox | Conecta por SSH a uno o varios ATS, ejecuta `ats_monitor.sh` remotamente (sin copiarlo al disco del nodo) y guarda un CSV por nodo. |
| [ats_monitor.sh](./ats_monitor.sh) | Nodo ATS (via SSH) | Cada `INTERVALO` segundos registra en un CSV: percentiles de `ttms`/`stms` de manifest (`.m3u8` HLS o `.mpd` DASH) y segmentos, codigos de error, BW del bond, IOPS/await de disco, memoria, swap, load y retransmisiones TCP. |
| [mon_resumen.sh](./mon_resumen.sh) | Jumpbox | Dado un directorio `monitor_*`, consolida los CSV de todos los nodos (INDE y/o LCON) y muestra el p95 promedio/maximo (y hora del pico) de manifest y segmentos por nodo. |

### Requisitos

- `bash`, `awk`, `ssh` en el jumpbox.
- [`sshpass`](https://linux.die.net/man/1/sshpass) (`sudo apt install sshpass`) para la autenticacion por password.
- Usuario con acceso SSH a los nodos ATS (por defecto `vgl`).
- En los nodos ATS: `/proc/diskstats`, `/proc/net/dev`, `/proc/net/snmp`, `/proc/meminfo` y el log
  `/var/log/trafficserver/custom_ats_ok.log` (o el que indiques con `LOG`).

## Uso rapido

Tablero en vivo con todos los canales, ventana de 10 s (pide la password de `vgl` una sola vez).
Por defecto monitorea el grupo INDE; selecciona el grupo con `GRUPO=inde` (default) `|lcon|todos`:

```bash
./mon_vivo.sh                 # INDE (11 nodos)
GRUPO=lcon ./mon_vivo.sh      # LCON (6 nodos)
GRUPO=todos ./mon_vivo.sh     # INDE + LCON (17 nodos)
```

Filtrando por canal y con otro intervalo:

```bash
CANAL=chvhdchi INTERVALO=10 ./mon_vivo.sh
```

Solo mirar una captura que ya esta corriendo (no lanza nada nuevo):

```bash
DIR=./monitor_xxx ./mon_vivo.sh
```

`Ctrl+C` detiene el tablero y la captura en segundo plano.

El tablero colorea el p95 de `ttms`: verde por debajo de `ADV`, amarillo `>= ADV` ms, rojo
`>= CRIT` ms (por defecto `ADV=2000`, `CRIT=3000`; son solo referencia, ajustalos a gusto).

### Solo capturar (sin tablero)

```bash
./mon_inde.sh                                   # grupo INDE (default), todos los canales, cada 30 s
GRUPO=lcon CANAL=chvhdchi INTERVALO=10 DURACION=7200 ./mon_inde.sh
```

Esto crea un directorio `monitor_<fecha_hora>/` con un `<ip>.csv` (datos) y `<ip>.err`
(stderr de la sesion SSH) por nodo.

### Resumen de una captura

```bash
./mon_resumen.sh ./monitor_20261130_1551
```

Genera `consolidado.csv` dentro del directorio y muestra en pantalla el p95
promedio/maximo de `ttms`/`stms` de manifest y segmentos por nodo, con la hora del pico.

### Correr el monitor en un solo nodo (manual, sin jumpbox)

```bash
CANAL=chvhdchi INTERVALO=30 ./ats_monitor.sh      # en el propio nodo ATS, Ctrl+C para detener
```

## Variables de entorno

| Variable | Default | Usada por |
|---|---|---|
| `CANAL` | vacio (todos) | todos |
| `INTERVALO` | `30` (`10` en `mon_vivo.sh`) | `ats_monitor.sh`, `mon_remoto.sh`, `mon_vivo.sh` |
| `REFRESCO` | `$INTERVALO` | `mon_vivo.sh` (frecuencia de redibujo del tablero) |
| `ADV` / `CRIT` | `2000` / `3000` (ms) | `mon_vivo.sh` (umbrales de color) |
| `GRUPO` | `inde` | `nodos.sh` (`inde`\|`lcon`\|`todos`; usado por `mon_inde.sh`, `mon_vivo.sh`) |
| `DIR` | - | `mon_vivo.sh` (solo observar una captura existente, no lanza nada) |
| `HOSTS` | IPs del `GRUPO` elegido | `mon_remoto.sh` (armado por `mon_inde.sh` desde `nodos.sh`) |
| `DURACION` | vacio (sin limite) | `mon_remoto.sh`, `mon_inde.sh` |
| `USUARIO` | `vgl` | `mon_remoto.sh` |
| `OUT` | `./monitor_<fecha_hora>` | `mon_remoto.sh` |
| `SSHPASS` | se pide por prompt si no esta seteada | `mon_remoto.sh`, `mon_vivo.sh` |
| `LOG` | `/var/log/trafficserver/custom_ats_ok.log` | `ats_monitor.sh` |
| `BOND` | `bond1` | `ats_monitor.sh` |
| `DISCOS` | `^(sd[a-z]+\|nvme[0-9]+n[0-9]+\|vd[a-z]+)$` | `ats_monitor.sh` |
| `SALIDA` | `/tmp/ats_monitor_<host>_<fecha>.csv` (`-` = stdout) | `ats_monitor.sh` |

## Salida (CSV por nodo)

Columnas generadas por `ats_monitor.sh`:

```
ts,canal,manifest_n,manifest_ttms_p50,manifest_ttms_p95,manifest_ttms_p99,manifest_stms_p95,
seg_n,seg_ttms_p50,seg_ttms_p95,seg_ttms_p99,seg_stms_p95,http_no200,
bw_tx_<bond>_gbps,iops_r,iops_w,await_ms,util_max_pct,
mem_total_mb,mem_avail_mb,mem_cached_mb,swap_used_mb,load1,tcp_retrans_s
```

El filtro por `CANAL` es por el nombre del canal en el path de la URL, no por protocolo: si un
canal sirve HLS y DASH, ambos quedan incluidos. La clasificacion `manifest`/`seg` es por
extension de la URL: `manifest` = `.m3u8` (HLS) o `.mpd` (DASH); `seg` = el resto (`.ts` de HLS,
`.m4s`/`.mp4` de DASH, etc). No hay columnas separadas por protocolo, asi que si el canal tiene
ambos a la vez, sus metricas de manifest/segmento quedan combinadas.

Cada fila es una ventana de `INTERVALO` segundos. `mon_resumen.sh` agrega la columna `nodo`
al unir los CSV de los ATS capturados (INDE y/o LCON) en `consolidado.csv`.

## Mapeo de nodos

Definido en [nodos.sh](./nodos.sh):

```
INDE                                                   LCON
10.68.213.2   -> inde-1     10.68.213.20 -> inde-9     10.68.213.178 -> lcon-1
10.68.213.10  -> inde-2     10.68.213.21 -> inde-10    10.68.213.179 -> lcon-2
10.68.213.11  -> inde-3     10.68.213.22 -> inde-11    10.68.213.180 -> lcon-3
10.68.213.3   -> inde-4                                10.68.213.181 -> lcon-4
10.68.213.13  -> inde-5                                10.68.213.182 -> lcon-5
10.68.213.4   -> inde-6                                10.68.213.183 -> lcon-6
10.68.213.18  -> inde-7
10.68.213.19  -> inde-8
```

### Capacidad teorica de los ATS (referencia)

| hostname | interfaces | capacidad_gbps |
|---|---|---|
| ats-edge-inde-1 | 4 up | 20 |
| ats-edge-inde-2 | 4 up | 20 |
| ats-edge-inde-3 | 4 up | 20 |
| ats-edge-inde-4 | 4 up | 20 |
| ats-edge-inde-5 | 4 up | 20 |
| ats-edge-inde-6 | 4 up | 20 |
| ats-edge-inde-7 | 8 up | 30 |
| ats-edge-inde-8 | 8 up | 60 |
| ats-edge-inde-9 | 8 up | 60 |
| ats-edge-inde-10 | 8 up | 60 |
| ats-edge-inde-11 | 8 up | 60 |
| ats-edge-lcon-1 | 6 up | 30 |
| ats-edge-lcon-2 | 6 up | 30 |
| ats-edge-lcon-3 | 8 up | 60 |
| ats-edge-lcon-4 | 8 up | 30 |
| ats-edge-lcon-5 | 8 up | 30 |
| ats-edge-lcon-6 | 8 up | 30 |

Esta tabla es solo referencia para comparar contra la columna `BW` (`bw_tx_<bond>_gbps`) del
tablero/CSV; los scripts no la usan para calcular porcentajes de uso.

## Notas

- Los directorios `monitor_*/` generados por cada corrida (CSV, `.err`, `launcher.log`) no se
  versionan (ver [.gitignore](./.gitignore)); son datos de capturas, no parte del codigo.
- `mon_remoto.sh` no copia `ats_monitor.sh` al nodo remoto: lo envia por SSH (`bash -s`) y
  recibe el CSV por stdout, asi que el nodo no queda con nada instalado.

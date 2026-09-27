#!/usr/bin/env bash
set -euo pipefail

SCRIPT_NAME="$(basename "$0")"
readonly SCRIPT_NAME

INTERVAL=5
URL="http://127.0.0.1:5000/health"
LOG_FILE="${LOG_FILE:-healthwatch.log}"

CHECKS=0
INCIDENTS=0
TOTAL_DOWN=0
CURRENT_STATUS="UP"
DOWN_START=0

usage() {
  cat <<USAGE
$SCRIPT_NAME - pemantau endpoint /health
Penggunaan: $SCRIPT_NAME [--interval N] [--url URL]
  --interval N   Jeda antar pemeriksaan dalam detik (default: 5)
  --url URL      URL yang diperiksa (default: http://127.0.0.1:5000/health)
Exit code: 0 = tidak ada insiden, 2 = ada insiden
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --interval) INTERVAL="${2:-}"; shift 2 ;;
    --url) URL="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Opsi tidak dikenal: $1" >&2; usage >&2; exit 1 ;;
  esac
done

if ! [[ "$INTERVAL" =~ ^[0-9]+$ ]] || (( INTERVAL <= 0 )); then
  echo "interval harus angka positif" >&2
  exit 1
fi
if ! [[ "$URL" =~ ^https?:// ]]; then
  echo "url tidak valid" >&2
  exit 1
fi

summary() {
  echo ""
  echo "=== Ringkasan Sesi ==="
  echo "Jumlah pemeriksaan : $CHECKS"
  echo "Jumlah insiden     : $INCIDENTS"
  echo "Total waktu padam  : ${TOTAL_DOWN}s"
  if (( CHECKS > 0 )); then
    total_time=$(( CHECKS * INTERVAL ))
    avail=$(awk -v d="$TOTAL_DOWN" -v t="$total_time" 'BEGIN { printf "%.1f", (1 - d/t) * 100 }')
    echo "Ketersediaan       : ${avail}%"
  fi
  if (( INCIDENTS > 0 )); then exit 2; else exit 0; fi
}

trap summary INT

echo "Healthwatch mulai. URL: $URL, interval: ${INTERVAL}s"
echo "Tekan Ctrl+C untuk berhenti dan lihat ringkasan."

while true; do
    start_ns=$(date +%s%N)
  if curl -sf -o /dev/null --max-time 3 "$URL"; then
    status="UP"
  else
    status="DOWN"
  fi
  end_ns=$(date +%s%N)
  latency=$(( (end_ns - start_ns) / 1000000 ))
  ts=$(date -Iseconds)

  echo "$ts $status ${latency}ms" | tee -a "$LOG_FILE"
  CHECKS=$(( CHECKS + 1 ))

  if [[ "$status" == "DOWN" && "$CURRENT_STATUS" == "UP" ]]; then
    CURRENT_STATUS="DOWN"
    DOWN_START=$(date +%s)
    INCIDENTS=$(( INCIDENTS + 1 ))
    echo "$ts INCIDENT_START" | tee -a "$LOG_FILE"
  elif [[ "$status" == "UP" && "$CURRENT_STATUS" == "DOWN" ]]; then
    CURRENT_STATUS="UP"
    down_duration=$(( $(date +%s) - DOWN_START ))
    TOTAL_DOWN=$(( TOTAL_DOWN + down_duration ))
    echo "$ts MTTR=${down_duration}s" | tee -a "$LOG_FILE"
  fi

  sleep "$INTERVAL"
done

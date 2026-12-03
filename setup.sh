#!/usr/bin/env bash
# setup.sh - Zero-Touch Verification (Challenge)
# Usage:
#   ./setup.sh          -> setup + run + health check
#   ./setup.sh --check  -> hanya validasi prasyarat, keluar exit 0/1
set -euo pipefail

# ---------- Konfigurasi ----------
APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="${APP_DIR}/.venv"
REQ_FILE="${APP_DIR}/requirements.txt"
APP_FILE="${APP_DIR}/src/app.py"
PID_FILE="${APP_DIR}/.app.pid"
# shellcheck source=lib/common.sh
# shellcheck disable=SC1091
source "${APP_DIR}/lib/common.sh"
DEFAULT_PORT="${PORT:-5000}"
HEALTH_PATH="/health"
MAX_RETRY=5
RETRY_DELAY=2
RESOLVED_PORT=""

# ---------- Warna ----------
if [ -t 1 ]; then
  C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_YELLOW=$'\033[0;33m'; C_RESET=$'\033[0m'
else
  C_RED=""; C_GREEN=""; C_YELLOW=""; C_RESET=""
fi

log_info()  { printf '%s[INFO]%s  %s\n' "${C_YELLOW}" "${C_RESET}" "$*"; }
log_ok()    { printf '%s[ OK ]%s  %s\n' "${C_GREEN}"  "${C_RESET}" "$*"; }
log_error() { printf '%s[FAIL]%s  %s\n' "${C_RED}"    "${C_RESET}" "$*" >&2; }

# ---------- Fungsi ----------

port_in_use() {
  local port="$1"
  (exec 3<>"/dev/tcp/127.0.0.1/${port}") 2>/dev/null
}

find_free_port() {
  local p="$1"
  while [ "$p" -le 65535 ]; do
    if ! port_in_use "$p"; then
      printf '%s' "$p"
      return 0
    fi
    p=$((p + 1))
  done
  return 1
}

check_prerequisites() {
  local ok=1

  if ! command -v python3 >/dev/null 2>&1; then
    log_error "python3 tidak ditemukan di PATH."
    ok=0
  else
    log_ok "python3: $(python3 --version 2>&1)"
  fi

  if command -v python3 >/dev/null 2>&1; then
    if ! python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)'; then
      log_error "Dibutuhkan Python 3.10 atau lebih baru."
      ok=0
    else
      log_ok "Versi Python memenuhi syarat (>= 3.10)."
    fi
  fi

  if ! python3 -m pip --version >/dev/null 2>&1; then
    log_error "pip tidak tersedia untuk python3."
    ok=0
  else
    log_ok "pip: $(python3 -m pip --version 2>&1 | head -n1)"
  fi

  if ! command -v curl >/dev/null 2>&1; then
    log_error "curl tidak ditemukan (dibutuhkan untuk health check)."
    ok=0
  else
    log_ok "curl: $(curl --version 2>&1 | head -n1)"
  fi

  if [ ! -f "$APP_FILE" ]; then
    log_error "File aplikasi tidak ditemukan: ${APP_FILE}"
    ok=0
  else
    log_ok "File aplikasi: ${APP_FILE}"
  fi

  if [ ! -f "$REQ_FILE" ]; then
    log_error "File requirements tidak ditemukan: ${REQ_FILE}"
    ok=0
  else
    log_ok "Requirements: ${REQ_FILE}"
  fi

  if port_in_use "$DEFAULT_PORT"; then
    local free_port
    if free_port="$(find_free_port "$DEFAULT_PORT")"; then
      log_info "Port ${DEFAULT_PORT} terpakai. Port bebas terdeteksi: ${free_port}"
      RESOLVED_PORT="$free_port"
    else
      log_error "Tidak ada port bebas yang tersedia."
      ok=0
    fi
  else
    log_ok "Port ${DEFAULT_PORT} tersedia."
    RESOLVED_PORT="$DEFAULT_PORT"
  fi

  if [ "$ok" -eq 1 ]; then return 0; else return 1; fi
}

# ---------- Mode --check ----------
if [ "${1:-}" = "--check" ]; then
  log_info "Mode --check: hanya memvalidasi prasyarat, tidak menjalankan aplikasi."
  if check_prerequisites; then
    log_ok "Semua prasyarat terpenuhi. Sistem siap."
    exit 0
  else
    log_error "Ada prasyarat yang belum terpenuhi."
    exit 1
  fi
fi

# ---------- Mode normal ----------
log_info "[1/5] Memeriksa prasyarat..."
if ! check_prerequisites; then
  log_error "Prasyarat tidak terpenuhi. Jalankan './setup.sh --check' untuk detail."
  exit 1
fi

PORT="$RESOLVED_PORT"

log_info "[2/5] Menyiapkan virtual environment..."
if [ ! -d "$VENV_DIR" ]; then
  python3 -m venv "$VENV_DIR"
fi
# shellcheck source=/dev/null
source "${VENV_DIR}/bin/activate"

log_info "[3/5] Memasang dependensi terkunci..."
pip install --quiet --upgrade pip
pip install --quiet -r "$REQ_FILE"

log_info "[4/5] Menjalankan aplikasi pada port ${PORT}..."
PORT="$PORT" python3 "$APP_FILE" &
APP_PID=$!
echo "$APP_PID" > "$PID_FILE"

cleanup() {
  if kill -0 "$APP_PID" 2>/dev/null; then
    log_info "Menghentikan aplikasi (PID ${APP_PID})..."
    kill "$APP_PID" 2>/dev/null || true
    wait "$APP_PID" 2>/dev/null || true
  fi
  rm -f -- "$PID_FILE"
}
trap cleanup EXIT INT TERM

log_info "[5/5] Health check (maks ${MAX_RETRY} percobaan, jeda ${RETRY_DELAY}s)..."
HEALTH_OK=0
for i in $(seq 1 "$MAX_RETRY"); do
  if curl -fsS "http://127.0.0.1:${PORT}${HEALTH_PATH}" >/dev/null 2>&1; then
    HEALTH_OK=1
    break
  fi
  log_info "  Percobaan ${i}/${MAX_RETRY} gagal. Menunggu ${RETRY_DELAY} detik..."
  sleep "$RETRY_DELAY"
done

if [ "$HEALTH_OK" -eq 1 ]; then
  log_ok "SUKSES: aplikasi berjalan dan lulus health check."
  log_ok "PID aplikasi: ${APP_PID}, port: ${PORT}"
else
  log_error "GAGAL: aplikasi tidak merespons health check setelah ${MAX_RETRY} percobaan."
  exit 1
fi

log_info "Tekan Ctrl+C untuk menghentikan aplikasi."
wait "$APP_PID"

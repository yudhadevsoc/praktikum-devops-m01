#!/usr/bin/env bash
# teardown.sh - Menghentikan aplikasi & membersihkan .venv dengan AMAN.
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="${APP_DIR}/.venv"
PID_FILE="${APP_DIR}/.app.pid"

log_info()  { printf '[INFO]  %s\n' "$*"; }
log_ok()    { printf '[ OK ]  %s\n' "$*"; }
log_error() { printf '[FAIL]  %s\n' "$*" >&2; }

safe_rm_venv() {
  local target="$1"

  if [ -z "$target" ]; then
    log_error "Path kosong. Batal."
    return 1
  fi

  case "$target" in
    /*) : ;;
    *) log_error "Path bukan absolute: ${target}. Batal."; return 1 ;;
  esac

  if [ "$(basename "$target")" != ".venv" ]; then
    log_error "Basename bukan .venv: ${target}. Batal."
    return 1
  fi

  case "$target" in
    "${APP_DIR}/"*) : ;;
    *) log_error "Path di luar APP_DIR: ${target}. Batal."; return 1 ;;
  esac

  if [ "$target" = "$APP_DIR" ]; then
    log_error "Target sama dengan APP_DIR. Batal."
    return 1
  fi

  if [ "${#target}" -lt 5 ]; then
    log_error "Path terlalu pendek: ${target}. Batal."
    return 1
  fi

  rm -rf -- "$target"
}

log_info "=== TEARDOWN MULAI ==="

# ---------- 1) Hentikan aplikasi ----------
if [ -f "$PID_FILE" ]; then
  pid="$(cat "$PID_FILE" 2>/dev/null || true)"
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    log_info "Menghentikan proses PID ${pid}..."
    kill "$pid" 2>/dev/null || true
    sleep 1
    if kill -0 "$pid" 2>/dev/null; then
      log_info "Proses masih hidup, kirim SIGKILL..."
      kill -9 "$pid" 2>/dev/null || true
    fi
    log_ok "Proses ${pid} dihentikan."
  else
    log_info "PID file ada tapi proses tidak berjalan."
  fi
  rm -f -- "$PID_FILE"
else
  log_info "Tidak ada PID file. Coba pkill berdasarkan path aplikasi..."
  pkill -f "${APP_DIR}/src/app.py" 2>/dev/null || true
fi

# ---------- 2) Bersihkan .venv ----------
if [ -d "$VENV_DIR" ]; then
  log_info "Menghapus virtual environment: ${VENV_DIR}"
  if safe_rm_venv "$VENV_DIR"; then
    log_ok "Virtual environment dihapus."
  else
    log_error "Gagal menghapus virtual environment. Cek manual."
    exit 1
  fi
else
  log_info "Tidak ada .venv, lewati."
fi

log_ok "=== TEARDOWN SELESAI ==="

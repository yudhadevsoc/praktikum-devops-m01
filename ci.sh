#!/usr/bin/env bash
set -euo pipefail

IMAGE="${IMAGE:-sentra}"
TAG="${TAG:-$(git rev-parse --short HEAD 2>/dev/null || echo dev)}"
PORT_UJI="${PORT_UJI:-18080}"
NAMA_UJI="sentra-ci-$$"

trap 'docker rm -f "$NAMA_UJI" >/dev/null 2>&1 || true' EXIT

RINGKASAN=()

laporan() {
  echo "RINGKASAN PIPELINE ($IMAGE:$TAG)"
  for baris in "${RINGKASAN[@]}"; do
    echo "  - $baris"
  done
}

lint_code() {
  shellcheck ./*.sh || return 1
  if [ -d hooks ]; then shellcheck hooks/* || return 1; fi
  python3 -m py_compile src/app.py || return 1
}

test_unit() {
  if [ ! -d .venv ]; then python3 -m venv .venv || return 1; fi
  .venv/bin/python -m pip install -q -r requirements.txt -r requirements-dev.txt || return 1
  .venv/bin/python -m pytest -q tests || return 1
}

build_image() {
  docker build -q -t "$IMAGE:$TAG" . || return 1
}

smoke_test() {
  docker run -d --name "$NAMA_UJI" -p "$PORT_UJI:5000" "$IMAGE:$TAG" || return 1
  local i=0
  while [ "$i" -lt 15 ]; do
    if curl -fsS "http://127.0.0.1:$PORT_UJI/health" >/dev/null 2>&1; then
      echo "smoke test: /health menjawab OK"
      return 0
    fi
    sleep 1 || return 1
    i=$((i + 1))
  done
  echo "smoke test gagal, 20 baris log terakhir:" >&2
  docker logs --tail 20 "$NAMA_UJI" >&2 || true
  return 1
}

stage() {
  local tampil="$1"
  local fn="$2"
  local mulai selesai durasi
  mulai=$(date +%s)
  echo "=== STAGE: $tampil ==="
  if "$fn"; then
    selesai=$(date +%s)
    durasi=$((selesai - mulai))
    echo "--- $tampil LULUS (${durasi} detik) ---"
    RINGKASAN+=("$tampil: LULUS (${durasi} detik)")
  else
    selesai=$(date +%s)
    durasi=$((selesai - mulai))
    echo "--- $tampil GAGAL (${durasi} detik) ---"
    RINGKASAN+=("$tampil: GAGAL (${durasi} detik)")
    laporan
    echo "Pipeline BERHENTI di stage $tampil"
    exit 1
  fi
}

main() {
  local daftar=()
  if [ "$#" -eq 0 ]; then
    daftar=(lint:lint_code test:test_unit build:build_image smoke:smoke_test)
  else
    for arg in "$@"; do
      case "$arg" in
        lint) daftar+=(lint:lint_code) ;;
        test) daftar+=(test:test_unit) ;;
        build) daftar+=(build:build_image) ;;
        smoke) daftar+=(smoke:smoke_test) ;;
        *) echo "stage tidak dikenal: $arg" >&2; exit 64 ;;
      esac
    done
  fi
  for item in "${daftar[@]}"; do
    stage "${item%%:*}" "${item##*:}"
  done
  laporan
}

main "$@"

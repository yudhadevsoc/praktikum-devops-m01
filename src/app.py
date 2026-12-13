import datetime
import os
import re

import redis
from flask import Flask, jsonify, request

app = Flask(__name__)
BUILD = os.getenv("BUILD_ID", "dev-local")
POLA_HALAMAN = re.compile(r"[a-z0-9-]{1,32}")


def kunci_kunjungan(halaman):
    """Nama key Redis untuk penghitung kunjungan sebuah halaman."""
    if not POLA_HALAMAN.fullmatch(halaman):
        raise ValueError(f"nama halaman tidak valid: {halaman!r}")
    return f"sentra:kunjungan:{halaman}"


def buat_klien():
    return redis.Redis(
        host=os.getenv("REDIS_HOST", "127.0.0.1"),
        port=int(os.getenv("REDIS_PORT", "6379")),
        db=int(os.getenv("REDIS_DB", "0")),
        socket_timeout=2,
        decode_responses=True,
    )


def klien():
    # Test dapat menyuntikkan klien lain melalui app.config["REDIS_KLIEN"].
    if app.config.get("REDIS_KLIEN") is None:
        app.config["REDIS_KLIEN"] = buat_klien()
    return app.config["REDIS_KLIEN"]


@app.route("/")
def index():
    return jsonify(
        service="sentra-digital-batam",
        status="running",
        build=BUILD,
        time=datetime.datetime.now().isoformat(timespec="seconds"),
    )


@app.route("/health")
def health():
    return jsonify(status="ok"), 200


@app.route("/kunjungan/<halaman>", methods=["GET", "POST"])
def kunjungan(halaman):
    try:
         kunci = kunci_kunjungan(halaman)
    except ValueError:
         return jsonify(error="nama halaman tidak valid"), 400
    try:
         if request.method == "POST":
             total = klien().incr(kunci)
         else:
             total = int(klien().get(kunci) or 0)
    except redis.exceptions.RedisError:
         return jsonify(error="penyimpanan tidak tersedia"), 503
    return jsonify(halaman=halaman, total=total)


if __name__ == "__main__":
    app.run(
        host=os.getenv("HOST", "127.0.0.1"),
        port=int(os.getenv("PORT", "5000")),
    )

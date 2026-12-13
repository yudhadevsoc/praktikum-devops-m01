from unittest import mock

import redis

from app import app


def test_redis_tidak_tersedia_503(client):
    rusak = mock.Mock()
    rusak.incr.side_effect = redis.exceptions.ConnectionError("ditolak")
    app.config["REDIS_KLIEN"] = rusak

    r = client.post("/kunjungan/beranda")

    assert r.status_code == 503
    assert r.get_json()["error"] == "penyimpanan tidak tersedia"
    rusak.incr.assert_called_once_with("sentra:kunjungan:beranda")

from concurrent.futures import ThreadPoolExecutor

import pytest

from app import app, buat_klien

pytestmark = pytest.mark.integration


def test_post_tersimpan_di_redis(client_nyata, redis_nyata):
    client_nyata.post("/kunjungan/beranda")
    client_nyata.post("/kunjungan/beranda")
    assert redis_nyata.get("sentra:kunjungan:beranda") == "2"


def test_get_membaca_nilai_dari_redis(client_nyata, redis_nyata):
    redis_nyata.set("sentra:kunjungan:produk", 41)
    assert client_nyata.get("/kunjungan/produk").get_json()["total"] == 41


def test_data_terbaca_oleh_koneksi_lain(client_nyata):
    client_nyata.post("/kunjungan/kontak")
    lain = buat_klien()           # koneksi baru ke server yang sama
    assert lain.get("sentra:kunjungan:kontak") == "1"
    lain.close()


def test_incr_atomik_pada_akses_bersamaan(redis_nyata):
    app.config["REDIS_KLIEN"] = redis_nyata

    def kunjungi(_):
        with app.test_client() as c:
            for _ in range(20):
                c.post("/kunjungan/promo")

    with ThreadPoolExecutor(max_workers=10) as ex:
        list(ex.map(kunjungi, range(10)))
    app.config["REDIS_KLIEN"] = None
    assert redis_nyata.get("sentra:kunjungan:promo") == "200"



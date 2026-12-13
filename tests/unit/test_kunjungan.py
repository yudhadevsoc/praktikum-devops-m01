import pytest

from app import kunci_kunjungan


@pytest.mark.parametrize("halaman", ["beranda", "produk-01", "a", "x" * 32])
def test_kunci_untuk_nama_valid(halaman):
    assert kunci_kunjungan(halaman) == f"sentra:kunjungan:{halaman}"


@pytest.mark.parametrize("halaman", [
    "",                   # kosong
    "Beranda",            # huruf kapital
    "a b",                # spasi
    "x" * 33,             # terlalu panjang
    "beranda;FLUSHALL",   # karakter di luar pola
])
def test_kunci_untuk_nama_tidak_valid_ditolak(halaman):
    with pytest.raises(ValueError):
        kunci_kunjungan(halaman)


def test_post_menambah_satu(client):
    assert client.post("/kunjungan/beranda").get_json()["total"] == 1
    assert client.post("/kunjungan/beranda").get_json()["total"] == 2


def test_get_halaman_baru_bernilai_nol(client):
    r = client.get("/kunjungan/produk")
    assert r.status_code == 200
    assert r.get_json() == {"halaman": "produk", "total": 0}


def test_nama_halaman_tidak_valid_400(client):
    assert client.post("/kunjungan/Beranda").status_code == 400

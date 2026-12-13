def test_health_mengembalikan_200(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.get_json()["status"] == "ok"


def test_index_punya_field_wajib(client):
    data = client.get("/").get_json()
    for field in ("service", "status", "build"):
        assert field in data


def test_endpoint_tidak_dikenal_404(client):
    assert client.get("/tidak-ada").status_code == 404

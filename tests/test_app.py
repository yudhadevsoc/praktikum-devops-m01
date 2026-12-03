import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

from app import app


def test_health_mengembalikan_200():
    client = app.test_client()
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json()["status"] == "ok"


def test_index_punya_field_wajib():
    client = app.test_client()
    data = client.get("/").get_json()
    assert "service" in data
    assert "status" in data
    assert "build" in data


def test_endpoint_tidak_dikenal_404():
    client = app.test_client()
    assert client.get("/tidak-ada").status_code == 404

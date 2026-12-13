import fakeredis
import pytest

from app import app


@pytest.fixture
def redis_palsu():
    # FakeServer() baru untuk setiap test: data tidak bocor antar-test.
    return fakeredis.FakeRedis(server=fakeredis.FakeServer(),
                               decode_responses=True)


@pytest.fixture
def client(redis_palsu):
    app.config["TESTING"] = True
    app.config["REDIS_KLIEN"] = redis_palsu
    yield app.test_client()
    app.config["REDIS_KLIEN"] = None

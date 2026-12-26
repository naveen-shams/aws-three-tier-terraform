"""Most tests need no database. The last one runs when DB_HOST is set, as in CI."""

import os
import uuid

import pytest

import app as backend


class FakeDatabase:
    """Stands in for a psycopg2 connection and its cursor."""

    def __init__(self, rows=(), error=None):
        self.rows, self.error, self.closed, self.sql = list(rows), error, False, []

    def cursor(self):
        return self

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False

    def execute(self, sql, params=None):
        self.sql.append(" ".join(sql.split()))
        if self.error and sql.startswith("INSERT"):
            raise self.error

    def fetchall(self):
        return self.rows

    def fetchone(self):
        return self.rows[0]

    def close(self):
        self.closed = True


@pytest.fixture
def client():
    return backend.app.test_client()


@pytest.fixture
def use_db(monkeypatch):
    def use(db):
        monkeypatch.setattr(backend, "_table_ready", False)
        monkeypatch.setattr(backend.psycopg2, "connect", lambda **kwargs: db)
        return db
    return use


@pytest.fixture
def no_db(monkeypatch):
    def refuse(**kwargs):
        raise OSError("could not connect to 10.0.10.5 as appuser")
    monkeypatch.setattr(backend.psycopg2, "connect", refuse)


def test_health_with_database(client, use_db):
    use_db(FakeDatabase())
    assert client.get("/api/health").get_json()["database"] == "connected"


def test_health_hides_the_reason_when_the_database_is_down(client, no_db):
    res = client.get("/api/health")
    assert res.status_code == 200
    assert res.get_json()["database"] == "unavailable"
    assert b"10.0.10.5" not in res.data


def test_table_is_created_once(client, use_db):
    db = use_db(FakeDatabase())
    client.get("/api/users")
    client.get("/api/users")
    assert sum("CREATE TABLE" in sql for sql in db.sql) == 1


def test_get_users(client, use_db):
    db = use_db(FakeDatabase(rows=[(1, "Ann", "ann@example.com", "2026-01-01")]))
    body = client.get("/api/users").get_json()
    assert body["count"] == 1
    assert body["users"][0]["email"] == "ann@example.com"
    assert db.closed


def test_get_users_without_database(client, no_db):
    assert client.get("/api/users").status_code == 500


def test_create_user(client, use_db):
    db = use_db(FakeDatabase(rows=[(7,)]))
    res = client.post("/api/users", json={"name": "Ann", "email": "ann@example.com"})
    assert res.status_code == 201
    assert res.get_json()["id"] == 7
    assert db.closed


@pytest.mark.parametrize("body", [{}, {"name": "Ann"}, {"email": "a@example.com"}, ["Ann"]])
def test_create_user_needs_name_and_email(client, body):
    assert client.post("/api/users", json=body).status_code == 400


def test_create_user_without_json(client):
    assert client.post("/api/users", data="hello").status_code == 400


def test_create_user_twice(client, use_db):
    db = use_db(FakeDatabase(error=backend.psycopg2.errors.UniqueViolation()))
    res = client.post("/api/users", json={"name": "Ann", "email": "ann@example.com"})
    assert res.status_code == 409
    assert db.closed


@pytest.mark.skipif(not os.environ.get("DB_HOST"), reason="no database")
def test_with_a_real_database(client):
    user = {"name": "Ann", "email": f"{uuid.uuid4()}@example.com"}
    assert client.get("/api/health").get_json()["database"] == "connected"
    assert client.post("/api/users", json=user).status_code == 201
    assert client.post("/api/users", json=user).status_code == 409
    assert user["email"] in [u["email"] for u in client.get("/api/users").get_json()["users"]]

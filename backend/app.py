"""
Three-Tier AWS App: Flask backend.
Connects to PostgreSQL (RDS) and serves a REST API.
"""

import logging
import os
from contextlib import closing

import psycopg2
import psycopg2.errors
from flask import Flask, jsonify, request
from flask_cors import CORS

app = Flask(__name__)
CORS(app)
logging.basicConfig(level=logging.INFO)

_table_ready = False


def get_db_connection():
    """Open a database connection. The first one also creates the table."""
    global _table_ready
    conn = psycopg2.connect(
        host=os.environ.get("DB_HOST"),
        port=os.environ.get("DB_PORT", 5432),
        dbname=os.environ.get("DB_NAME", "appdb"),
        user=os.environ.get("DB_USER", "appuser"),
        password=os.environ.get("DB_PASSWORD"),
        connect_timeout=5,
    )
    if not _table_ready:
        try:
            create_table(conn)
        except Exception:
            conn.close()
            raise
        _table_ready = True
    return conn


def create_table(conn):
    with conn, conn.cursor() as cur:
        # The lock stops two workers from creating the table at the same moment.
        cur.execute("SELECT pg_advisory_xact_lock(1)")
        cur.execute("""
            CREATE TABLE IF NOT EXISTS users (
                id SERIAL PRIMARY KEY,
                name VARCHAR(100) NOT NULL,
                email VARCHAR(100) UNIQUE NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)


@app.route("/api/health")
def health():
    """Reports whether the API runs and whether it reaches the database."""
    try:
        get_db_connection().close()
        database = "connected"
    except Exception as e:
        app.logger.error("Health check: no database: %s", e)
        database = "unavailable"
    return jsonify({"status": "healthy", "service": "backend", "database": database})


@app.route("/api/users", methods=["GET"])
def get_users():
    """Return all users from the database."""
    try:
        with closing(get_db_connection()) as conn, conn.cursor() as cur:
            cur.execute("SELECT id, name, email, created_at FROM users ORDER BY id")
            rows = cur.fetchall()
    except Exception as e:
        app.logger.error("Error fetching users: %s", e)
        return jsonify({"error": "Database error"}), 500
    users = [{"id": r[0], "name": r[1], "email": r[2], "created_at": str(r[3])} for r in rows]
    return jsonify({"users": users, "count": len(users)})


@app.route("/api/users", methods=["POST"])
def create_user():
    """Create a new user."""
    data = request.get_json(silent=True)
    if not isinstance(data, dict) or not data.get("name") or not data.get("email"):
        return jsonify({"error": "name and email required"}), 400
    try:
        with closing(get_db_connection()) as conn, conn, conn.cursor() as cur:
            cur.execute(
                "INSERT INTO users (name, email) VALUES (%s, %s) RETURNING id",
                (data["name"], data["email"]),
            )
            new_id = cur.fetchone()[0]
    except psycopg2.errors.UniqueViolation:
        return jsonify({"error": "Email already exists"}), 409
    except Exception as e:
        app.logger.error("Error creating user: %s", e)
        return jsonify({"error": "Database error"}), 500
    return jsonify({"message": "User created", "id": new_id}), 201


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)

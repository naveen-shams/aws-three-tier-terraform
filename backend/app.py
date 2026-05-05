"""
Three-Tier AWS App — Flask Backend
Connects to PostgreSQL RDS and serves a REST API.
"""

from flask import Flask, jsonify, request
from flask_cors import CORS
import psycopg2
import os
import logging

# ─── App Setup ────────────────────────────────────────────────────────────────
app = Flask(__name__)
CORS(app)
logging.basicConfig(level=logging.INFO)

# ─── Database Connection ──────────────────────────────────────────────────────
def get_db_connection():
    """Create a new database connection using environment variables."""
    conn = psycopg2.connect(
        host=os.environ.get("DB_HOST"),
        port=os.environ.get("DB_PORT", 5432),
        database=os.environ.get("DB_NAME", "appdb"),
        user=os.environ.get("DB_USER", "appuser"),
        password=os.environ.get("DB_PASSWORD"),
    )
    return conn

def init_db():
    """Create tables if they don't exist."""
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("""
        CREATE TABLE IF NOT EXISTS users (
            id SERIAL PRIMARY KEY,
            name VARCHAR(100) NOT NULL,
            email VARCHAR(100) UNIQUE NOT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    """)
    # Seed some data
    cur.execute("""
        INSERT INTO users (name, email)
        VALUES ('Naveen Shams', 'naveen@example.com')
        ON CONFLICT (email) DO NOTHING
    """)
    conn.commit()
    cur.close()
    conn.close()

# ─── Routes ───────────────────────────────────────────────────────────────────
@app.route("/api/health")
def health():
    """Health check endpoint — ALB and monitoring use this."""
    try:
        conn = get_db_connection()
        conn.close()
        db_status = "connected"
    except Exception as e:
        db_status = f"error: {str(e)}"

    return jsonify({
        "status": "healthy",
        "service": "backend",
        "database": db_status
    })

@app.route("/api/users", methods=["GET"])
def get_users():
    """Return all users from the database."""
    try:
        conn = get_db_connection()
        cur = conn.cursor()
        cur.execute("SELECT id, name, email, created_at FROM users ORDER BY id")
        rows = cur.fetchall()
        cur.close()
        conn.close()

        users = [
            {"id": r[0], "name": r[1], "email": r[2], "created_at": str(r[3])}
            for r in rows
        ]
        return jsonify({"users": users, "count": len(users)})
    except Exception as e:
        app.logger.error(f"Error fetching users: {e}")
        return jsonify({"error": "Database error"}), 500

@app.route("/api/users", methods=["POST"])
def create_user():
    """Create a new user."""
    data = request.get_json()
    if not data or not data.get("name") or not data.get("email"):
        return jsonify({"error": "name and email required"}), 400

    try:
        conn = get_db_connection()
        cur = conn.cursor()
        cur.execute(
            "INSERT INTO users (name, email) VALUES (%s, %s) RETURNING id",
            (data["name"], data["email"])
        )
        new_id = cur.fetchone()[0]
        conn.commit()
        cur.close()
        conn.close()
        return jsonify({"message": "User created", "id": new_id}), 201
    except psycopg2.errors.UniqueViolation:
        return jsonify({"error": "Email already exists"}), 409
    except Exception as e:
        app.logger.error(f"Error creating user: {e}")
        return jsonify({"error": "Database error"}), 500

# ─── Entry Point ──────────────────────────────────────────────────────────────
if __name__ == "__main__":
    try:
        init_db()
        app.logger.info("Database initialized successfully")
    except Exception as e:
        app.logger.warning(f"DB init skipped (not connected yet): {e}")

    app.run(host="0.0.0.0", port=5000, debug=False)

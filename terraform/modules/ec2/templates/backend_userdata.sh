#!/bin/bash
set -e
exec > /var/log/userdata.log 2>&1

echo "=== Installing Python and dependencies ==="
yum update -y
yum install -y python3 python3-pip git

echo "=== Cloning app code ==="
cd /home/ec2-user
git clone https://github.com/YOUR_USERNAME/three-tier-aws-app.git app || echo "Repo not set up yet"

echo "=== Setting up Flask app ==="
cd /home/ec2-user/app/backend || mkdir -p /home/ec2-user/app/backend && cd /home/ec2-user/app/backend

# Create a placeholder if no real app yet
if [ ! -f app.py ]; then
    pip3 install flask flask-cors psycopg2-binary gunicorn
    cat > app.py << 'PYTHON'
from flask import Flask, jsonify
from flask_cors import CORS
import os

app = Flask(__name__)
CORS(app)

@app.route('/api/health')
def health():
    return jsonify({"status": "healthy", "service": "backend"})

@app.route('/api/users')
def get_users():
    return jsonify({"users": [{"id": 1, "name": "Naveen"}, {"id": 2, "name": "Test User"}]})

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000)
PYTHON
else
    pip3 install -r requirements.txt
fi

echo "=== Creating systemd service ==="
cat > /etc/systemd/system/flask-app.service << 'EOF'
[Unit]
Description=Flask Backend App
After=network.target

[Service]
User=ec2-user
WorkingDirectory=/home/ec2-user/app/backend
ExecStart=/usr/bin/python3 -m gunicorn --workers 2 --bind 0.0.0.0:5000 app:app
Restart=always
RestartSec=5
Environment=FLASK_ENV=production

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable flask-app
systemctl start flask-app

echo "=== Backend setup complete ==="

#!/bin/bash
set -e
exec > /var/log/userdata.log 2>&1

echo "=== Installing Python and the app ==="
yum update -y
yum install -y python3 python3-pip git
git clone https://github.com/naveen-shams/aws-three-tier-terraform.git /opt/app
pip3 install -r /opt/app/backend/requirements.txt

# Reads the login from Secrets Manager each time the service starts, so a
# rotated password only needs a restart.
cat > /opt/app/start.sh << 'EOF'
#!/bin/bash
set -e
secret=$(aws secretsmanager get-secret-value --region ${aws_region} \
  --secret-id '${db_secret_arn}' --query SecretString --output text)
field() { python3 -c 'import json, sys; print(json.load(sys.stdin)[sys.argv[1]])' "$1" <<< "$secret"; }
DB_USER=$(field username)
DB_PASSWORD=$(field password)
export DB_USER DB_PASSWORD DB_HOST='${db_host}' DB_NAME='${db_name}'
cd /opt/app/backend
exec python3 -m gunicorn --workers 2 --bind 0.0.0.0:5000 app:app
EOF
chmod 755 /opt/app/start.sh

echo "=== Creating the service ==="
cat > /etc/systemd/system/flask-app.service << 'EOF'
[Unit]
Description=Flask Backend App
After=network-online.target
Wants=network-online.target

[Service]
User=ec2-user
ExecStart=/opt/app/start.sh
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now flask-app
echo "=== Backend setup complete ==="

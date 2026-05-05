#!/bin/bash
set -e
exec > /var/log/userdata.log 2>&1

echo "=== Installing packages ==="
yum update -y
yum install -y nginx git aws-cli

echo "=== Configuring Nginx ==="
cat > /etc/nginx/conf.d/app.conf << 'EOF'
server {
    listen 80;
    server_name _;
    root /var/www/html;
    index index.html;

    # Health check endpoint for ALB
    location /health {
        return 200 'OK';
        add_header Content-Type text/plain;
    }

    # Proxy API calls to backend
    location /api/ {
        proxy_pass ${backend_url};
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }

    # Serve React app (all routes go to index.html for SPA routing)
    location / {
        try_files $uri $uri/ /index.html;
    }
}
EOF

echo "=== Pulling frontend build from S3 ==="
mkdir -p /var/www/html
aws s3 sync s3://${s3_bucket_name}/frontend/ /var/www/html/ || echo "No build in S3 yet, using placeholder"

# Placeholder page if no build exists yet
if [ ! -f /var/www/html/index.html ]; then
    cat > /var/www/html/index.html << 'HTML'
<!DOCTYPE html>
<html>
<head><title>Three-Tier App</title></head>
<body style="font-family:sans-serif;text-align:center;margin-top:100px">
  <h1>Three-Tier AWS App</h1>
  <p>Frontend is running. Deploy your React build to S3.</p>
  <p>Backend API: <a href="/api/health">/api/health</a></p>
</body>
</html>
HTML
fi

echo "=== Starting Nginx ==="
systemctl enable nginx
systemctl start nginx

echo "=== Frontend setup complete ==="

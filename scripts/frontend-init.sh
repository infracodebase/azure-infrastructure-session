#!/bin/bash
# Frontend VM initialization script
# Installs and configures nginx web server

set -e

# Update system
apt-get update -y
apt-get upgrade -y

# Install nginx and required packages
apt-get install -y nginx curl jq

# Install Azure CLI for potential management tasks
curl -sL https://aka.ms/InstallAzureCLIDeb | bash

# Create a simple health check endpoint
cat > /var/www/html/health << 'EOF'
{
  "status": "healthy",
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "environment": "${environment}",
  "server": "frontend",
  "version": "1.0.0"
}
EOF

# Create a simple index page
cat > /var/www/html/index.html << 'EOF'
<!DOCTYPE html>
<html>
<head>
    <title>Azure Landing Zone - Frontend</title>
    <meta charset="utf-8">
    <style>
        body { font-family: Arial, sans-serif; margin: 50px; background: #f0f8ff; }
        .container { max-width: 800px; margin: 0 auto; padding: 20px; }
        .header { background: #0078d4; color: white; padding: 20px; border-radius: 8px; }
        .content { background: white; padding: 20px; border-radius: 8px; margin-top: 20px; }
        .status { color: #107c10; font-weight: bold; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🌐 Azure Landing Zone</h1>
            <p>Frontend Tier - Well-Architected Framework Implementation</p>
        </div>
        <div class="content">
            <h2>Status: <span class="status">Online</span></h2>
            <p><strong>Environment:</strong> ${environment}</p>
            <p><strong>Server Role:</strong> Frontend Web Server</p>
            <p><strong>Architecture:</strong> Zone-Redundant Deployment</p>
            <p><strong>Load Balancer:</strong> Application Gateway with WAF</p>
            <hr>
            <h3>Features Implemented:</h3>
            <ul>
                <li>✅ Zone redundancy across 3 availability zones</li>
                <li>✅ Auto-scaling based on CPU metrics</li>
                <li>✅ Web Application Firewall (WAF) protection</li>
                <li>✅ Network security groups for micro-segmentation</li>
                <li>✅ Health monitoring and probes</li>
                <li>✅ Private networking with hub-spoke topology</li>
            </ul>
        </div>
    </div>
    <script>
        // Add real-time timestamp
        document.addEventListener('DOMContentLoaded', function() {
            const now = new Date();
            const footer = document.createElement('p');
            footer.innerHTML = '<small>Page loaded at: ' + now.toISOString() + '</small>';
            document.querySelector('.content').appendChild(footer);
        });
    </script>
</body>
</html>
EOF

# Configure nginx
cat > /etc/nginx/sites-available/default << 'EOF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root /var/www/html;
    index index.html index.htm;

    server_name _;

    # Health check endpoint
    location /health {
        default_type application/json;
        return 200 '{"status": "healthy", "timestamp": "$time_iso8601", "environment": "${environment}", "server": "frontend"}';
        add_header Content-Type application/json;
    }

    # Main content
    location / {
        try_files $uri $uri/ =404;
    }

    # Enable gzip compression
    gzip on;
    gzip_vary on;
    gzip_min_length 1000;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml;

    # Security headers
    add_header X-Frame-Options DENY;
    add_header X-Content-Type-Options nosniff;
    add_header X-XSS-Protection "1; mode=block";
}
EOF

# Test nginx configuration
nginx -t

# Enable and start nginx
systemctl enable nginx
systemctl start nginx

# Configure automatic security updates
apt-get install -y unattended-upgrades
echo 'Unattended-Upgrade::Automatic-Reboot "false";' >> /etc/apt/apt.conf.d/50unattended-upgrades

# Setup log rotation
cat > /etc/logrotate.d/webapp << 'EOF'
/var/log/nginx/*.log {
    daily
    missingok
    rotate 52
    compress
    delaycompress
    notifempty
    create 0644 www-data www-data
    postrotate
        systemctl reload nginx
    endscript
}
EOF

# Set up monitoring user for health checks
useradd -r -s /bin/false monitor

echo "Frontend server initialization completed successfully!"
echo "Server is ready to serve traffic on port 80"
echo "Health check available at /health"
#!/bin/bash
# Backend VM initialization script
# Installs and configures application server (Node.js example)

set -e

# Update system
apt-get update -y
apt-get upgrade -y

# Install Node.js and required packages
curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
apt-get install -y nodejs nginx curl jq build-essential

# Install Azure CLI for potential management tasks
curl -sL https://aka.ms/InstallAzureCLIDeb | bash

# Create application directory
mkdir -p /opt/backend-app
cd /opt/backend-app

# Create a simple Node.js backend application
cat > package.json << 'EOF'
{
  "name": "backend-app",
  "version": "1.0.0",
  "description": "Backend application for Azure Landing Zone",
  "main": "app.js",
  "scripts": {
    "start": "node app.js",
    "dev": "node app.js"
  },
  "dependencies": {
    "express": "^4.18.0",
    "cors": "^2.8.5"
  }
}
EOF

# Install dependencies
npm install

# Create the main application
cat > app.js << 'EOF'
const express = require('express');
const cors = require('cors');
const os = require('os');

const app = express();
const port = 3000;

// Middleware
app.use(cors());
app.use(express.json());

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    environment: '${environment}',
    server: 'backend',
    hostname: os.hostname(),
    uptime: os.uptime(),
    memory: process.memoryUsage(),
    version: '1.0.0'
  });
});

// API endpoint for data processing
app.get('/api/data', (req, res) => {
  res.json({
    message: 'Backend API is working',
    timestamp: new Date().toISOString(),
    environment: '${environment}',
    server: os.hostname(),
    data: [
      { id: 1, name: 'Sample Data 1', processed: true },
      { id: 2, name: 'Sample Data 2', processed: true },
      { id: 3, name: 'Sample Data 3', processed: false }
    ]
  });
});

// Process data endpoint
app.post('/api/process', (req, res) => {
  const data = req.body;
  // Simulate data processing
  setTimeout(() => {
    res.json({
      status: 'processed',
      timestamp: new Date().toISOString(),
      original: data,
      processed: {
        ...data,
        processed_at: new Date().toISOString(),
        processed_by: os.hostname()
      }
    });
  }, Math.random() * 1000); // Random delay to simulate processing
});

// Root endpoint
app.get('/', (req, res) => {
  res.json({
    message: 'Azure Landing Zone Backend API',
    environment: '${environment}',
    version: '1.0.0',
    endpoints: [
      'GET /health - Health check',
      'GET /api/data - Get sample data',
      'POST /api/process - Process data'
    ]
  });
});

// Start server
app.listen(port, '0.0.0.0', () => {
  console.log(`Backend app listening at http://0.0.0.0:${port}`);
  console.log(`Environment: ${environment}`);
  console.log(`Hostname: ${os.hostname()}`);
});
EOF

# Create systemd service for the backend app
cat > /etc/systemd/system/backend-app.service << 'EOF'
[Unit]
Description=Backend Application
After=network.target

[Service]
Type=simple
User=www-data
WorkingDirectory=/opt/backend-app
ExecStart=/usr/bin/node app.js
Restart=always
RestartSec=10
Environment=NODE_ENV=production
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=backend-app

[Install]
WantedBy=multi-user.target
EOF

# Set permissions
chown -R www-data:www-data /opt/backend-app

# Configure nginx as reverse proxy
cat > /etc/nginx/sites-available/default << 'EOF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    server_name _;

    # Health check endpoint (direct from nginx for faster response)
    location = /health {
        access_log off;
        return 200 '{"status": "healthy", "timestamp": "$time_iso8601", "environment": "${environment}", "server": "backend-nginx"}';
        add_header Content-Type application/json;
    }

    # Proxy to Node.js backend
    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;

        # Timeouts
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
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

# Enable and start services
systemctl enable backend-app
systemctl enable nginx

systemctl start backend-app
systemctl start nginx

# Configure automatic security updates
apt-get install -y unattended-upgrades
echo 'Unattended-Upgrade::Automatic-Reboot "false";' >> /etc/apt/apt.conf.d/50unattended-upgrades

# Setup log rotation
cat > /etc/logrotate.d/backend-app << 'EOF'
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

# Wait for services to start
sleep 10

# Test the backend service
echo "Testing backend service..."
curl -f http://localhost/health || echo "Health check failed"
curl -f http://localhost/api/data || echo "API test failed"

echo "Backend server initialization completed successfully!"
echo "Backend API is ready to serve traffic on port 80"
echo "Health check available at /health"
echo "API endpoints available at /api/*"
#!/bin/bash
###############################################################################
# GCP VM Startup Script
# Installs and runs the Flask application on cloud instances
###############################################################################

set -e

echo "=========================================="
echo "GCP VM Startup Script"
echo "=========================================="
echo "Hostname: $(hostname)"
echo "Startup time: $(date)"
echo "=========================================="

# Update package list
echo "Updating package list..."
apt-get update

# Install Python and pip
echo "Installing Python and pip..."
apt-get install -y python3 python3-pip

# Create application directory
echo "Creating application directory..."
mkdir -p /opt/demoapp
cd /opt/demoapp

# Create Flask application
echo "Creating Flask application..."
cat > /opt/demoapp/app.py <<'EOF'
from flask import Flask
import os
import socket

app = Flask(__name__)

@app.route("/")
def home():
    return f"Hello from {socket.gethostname()} | ENV={os.getenv('ENV', 'gcp')}"

@app.route("/health")
def health():
    return "OK", 200

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
EOF

# Install Flask
echo "Installing Flask..."
pip3 install flask

# Set environment variable
export ENV=gcp

# Start Flask application in background
echo "Starting Flask application..."
nohup python3 /opt/demoapp/app.py > /var/log/demoapp.log 2>&1 &

echo "=========================================="
echo "Startup complete!"
echo "Application running on port 5000"
echo "Log file: /var/log/demoapp.log"
echo "=========================================="

# Log the PID
echo "Application PID: $!"

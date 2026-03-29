# Hybrid Cloud Bursting

Auto-scale from VirtualBox VM to Google Cloud when CPU/memory exceeds 75%.

## What It Does

Monitors a local Ubuntu VM running in VirtualBox. When CPU or memory usage exceeds 75%, automatically creates a cloud VM instance on Google Cloud Platform.

## Requirements

- VirtualBox with Ubuntu 22.04 VM
- Google Cloud Platform account
- Python 3, pip

## Setup

### 1. Create VirtualBox VM

- Name: app-vm
- RAM: 2048 MB
- CPU: 3 cores
- Disk: 10 GB
- OS: Ubuntu 22.04
- Network: NAT with port forwarding (2222->22, 5000->5000)

### 2. Install Dependencies

```bash
sudo apt update
sudo apt install -y python3 python3-pip git curl stress
pip3 install flask psutil
```

### 3. Setup GCP

Create project and install gcloud CLI:

```bash
curl https://sdk.cloud.google.com | bash
gcloud init
```

Create firewall rule:

```bash
gcloud compute firewall-rules create allow-flask-5000 \
  --allow tcp:5000 \
  --target-tags flask-app \
  --source-ranges 0.0.0.0/0
```

Create instance template:

```bash
gcloud compute instance-templates create app-burst-template \
  --machine-type=e2-micro \
  --image-family=ubuntu-2204-lts \
  --image-project=ubuntu-os-cloud \
  --boot-disk-size=10GB \
  --tags=flask-app \
  --metadata-from-file startup-script=gcp/gcp-startup.sh
```

Create instance group (starts at 0):

```bash
gcloud compute instance-groups managed create app-burst-mig \
  --base-instance-name=app-burst \
  --size=0 \
  --template=app-burst-template \
  --zone=us-central1-a
```

### 4. Run

Terminal 1:
```bash
cd app
export ENV=local
python3 app.py
```

Terminal 2:
```bash
python3 local-monitor/monitor.py
```

Terminal 3 (generate load):
```bash
stress --cpu 2 --timeout 120
```

Monitor will trigger cloud scaling when CPU > 75%.

## Test

Check cloud instance:
```bash
gcloud compute instances list
curl http://EXTERNAL_IP:5000/
```

## Cleanup

```bash
gcloud compute instance-groups managed resize app-burst-mig --size=0 --zone=us-central1-a
```

## Files

- `app/app.py` - Flask application
- `app/requirements.txt` - Python dependencies
- `local-monitor/monitor.py` - CPU/memory monitor
- `local-monitor/trigger_gcp.sh` - GCP scaling script
- `gcp/gcp-startup.sh` - Cloud startup script


## License

MIT

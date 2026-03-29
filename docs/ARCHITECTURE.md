# Architecture Design Document

## System Overview

The Hybrid Cloud Bursting solution implements an automatic workload migration strategy from a local VirtualBox VM to Google Cloud Platform when resource utilization exceeds predefined thresholds.

## Components

### 1. Local Environment

#### VirtualBox VM
- **OS:** Ubuntu 22.04 LTS
- **Resources:**
  - 2048 MB RAM
  - 3 CPU cores
  - 25 GB storage
- **Networking:** NAT with port forwarding
- **Purpose:** Primary execution environment for the application

#### Resource Monitor (monitor.py)
- **Language:** Python 3
- **Dependencies:** psutil
- **Function:** Continuously monitors CPU and memory usage
- **Thresholds:**
  - CPU: 75%
  - Memory: 75%
- **Check Interval:** 5 seconds
- **Cooldown Period:** 180 seconds (prevents trigger spam)

#### Trigger Script (trigger_gcp.sh)
- **Language:** Bash
- **Dependencies:** gcloud CLI
- **Function:** Executes GCP MIG resize operation
- **Invocation:** Called by monitor when thresholds exceeded

#### Sample Application (app.py)
- **Framework:** Flask
- **Port:** 5000
- **Endpoints:**
  - `/` - Returns hostname and environment
  - `/health` - Health check endpoint
- **Environment Variable:** ENV=local

### 2. Cloud Environment (GCP)

#### Managed Instance Group (MIG)
- **Name:** app-burst-mig
- **Region:** us-central1
- **Zone:** us-central1-a
- **Initial Size:** 0 (cost optimization)
- **Max Size:** 1 (configurable)
- **Scaling Policy:** On-demand via API call

#### Instance Template
- **Name:** app-burst-template
- **Machine Type:** e2-micro (cost-optimized)
- **OS:** Ubuntu 22.04 LTS
- **Boot Disk:** 10 GB
- **Network Tags:** flask-app
- **Metadata:** startup-script

#### Startup Script (gcp-startup.sh)
- **Function:** Bootstraps cloud instances
- **Actions:**
  1. Updates system packages
  2. Installs Python 3 and pip
  3. Creates application directory
  4. Deploys Flask application
  5. Starts application on port 5000
- **Environment Variable:** ENV=gcp

#### Firewall Configuration
- **Rule Name:** allow-flask-5000
- **Protocol:** TCP
- **Port:** 5000
- **Source:** 0.0.0.0/0 (internet)
- **Target Tags:** flask-app

## Data Flow

### Normal Operation (Below Threshold)

```
┌─────────────┐
│  Local VM   │
│             │
│  ┌───────┐  │      ┌──────────┐
│  │ Flask │  │◄─────┤  User    │
│  │ :5000 │  │      │  Traffic │
│  └───────┘  │      └──────────┘
│      ▲      │
│      │      │
│  ┌───┴────┐ │
│  │Monitor │ │
│  │CPU:45% │ │
│  │MEM:60% │ │
│  └────────┘ │
└─────────────┘

GCP MIG: 0 instances (no cost)
```

### Burst Mode (Above Threshold)

```
┌─────────────┐                    ┌─────────────────┐
│  Local VM   │                    │   GCP Cloud     │
│             │                    │                 │
│  ┌───────┐  │   ┌──────────┐    │  ┌───────────┐  │
│  │ Flask │  │◄──┤  User    │    │  │  MIG      │  │
│  │ :5000 │  │   │  Traffic │    │  │  Size: 1  │  │
│  └───────┘  │   └──────────┘    │  │           │  │
│      ▲      │                    │  │ ┌───────┐ │  │
│      │      │                    │  │ │ Flask │ │  │
│  ┌───┴────┐ │                    │  │ │ :5000 │ │  │
│  │Monitor │ │   ┌─────────────┐  │  │ └───────┘ │  │
│  │CPU:85% │─┼──►│gcloud resize│──┼─►└───────────┘  │
│  │MEM:78% │ │   └─────────────┘  │                 │
│  └────────┘ │                    └─────────────────┘
└─────────────┘
```

## Sequence Diagram

```
Local VM          Monitor         Trigger Script    GCP API         MIG
   │                │                    │              │             │
   │  CPU/MEM       │                    │              │             │
   ├───────────────►│                    │              │             │
   │                │                    │              │             │
   │                │ Check Threshold    │              │             │
   │                │ (75% exceeded)     │              │             │
   │                │                    │              │             │
   │                │ Execute Script     │              │             │
   │                ├───────────────────►│              │             │
   │                │                    │              │             │
   │                │                    │ gcloud resize│             │
   │                │                    ├─────────────►│             │
   │                │                    │              │             │
   │                │                    │              │ Set size=1  │
   │                │                    │              ├────────────►│
   │                │                    │              │             │
   │                │                    │              │ Create VM   │
   │                │                    │              │◄────────────┤
   │                │                    │              │             │
   │                │                    │  Response OK │             │
   │                │                    │◄─────────────┤             │
   │                │                    │              │             │
   │                │  Cooldown active   │              │             │
   │                │◄───────────────────┤              │    Run      │
   │                │                    │              │  Startup    │
   │                │                    │              │   Script    │
   │                │                    │              │             │
   │                │                    │              │   Flask     │
   │                │                    │              │   Running   │
```

## Scaling Decisions

### Scale-Out Trigger
- **Condition:** CPU > 75% OR Memory > 75%
- **Action:** Resize MIG from 0 → 1
- **Cooldown:** 180 seconds to prevent rapid scaling

### Scale-In Trigger
- **Manual:** `gcloud compute instance-groups managed resize app-burst-mig --size=0`
- **Automatic (optional):** Configure autoscaling with min-replicas=0

## Network Architecture

```
┌──────────────────────────────────────────────────────┐
│  Local Network (192.168.x.x)                         │
│                                                       │
│  ┌─────────────────────────────────────┐             │
│  │  VirtualBox NAT Network             │             │
│  │  ┌──────────────────────────┐       │             │
│  │  │  Ubuntu VM               │       │             │
│  │  │  IP: 10.0.2.15           │       │             │
│  │  │  Port: 5000              │       │             │
│  │  └──────────────────────────┘       │             │
│  │           │                          │             │
│  │           │ Port Forward             │             │
│  │           │ 2222 → 22 (SSH)          │             │
│  │           ▼                          │             │
│  │  Host: localhost:2222                │             │
│  └─────────────────────────────────────┘             │
└───────────────────────────┬──────────────────────────┘
                            │
                            │ Internet
                            │
┌───────────────────────────▼──────────────────────────┐
│  Google Cloud Platform                               │
│  Project: app-burst-demo                             │
│  Region: us-central1                                 │
│                                                       │
│  ┌──────────────────────────────────────┐            │
│  │  VPC Network (default)               │            │
│  │                                       │            │
│  │  Firewall: allow-flask-5000          │            │
│  │  TCP:5000, Source:0.0.0.0/0          │            │
│  │                                       │            │
│  │  ┌────────────────────────┐          │            │
│  │  │  Compute Instance      │          │            │
│  │  │  Type: e2-micro        │          │            │
│  │  │  IP: X.X.X.X (public)  │          │            │
│  │  │  Port: 5000            │          │            │
│  │  │  Tag: flask-app        │          │            │
│  │  └────────────────────────┘          │            │
│  └──────────────────────────────────────┘            │
└───────────────────────────────────────────────────────┘
```

## Security Considerations

### Local VM
- SSH enabled for remote access
- UFW firewall configured
- Port forwarding limits exposure
- NAT provides basic isolation

### GCP
- Firewall rules limit access to port 5000 only
- Service account permissions (if configured)
- Network tags for targeted firewall rules
- Regular security updates via startup script

## Cost Analysis

### Local Costs
- Electricity for running host machine
- VirtualBox: Free

### GCP Costs (us-central1)
| Resource | Quantity | Hours/Month | Unit Cost | Monthly Cost |
|----------|----------|-------------|-----------|--------------|
| e2-micro | 1 (idle) | 0 | $0.00838/hr | $0.00 |
| e2-micro | 1 (24/7) | 730 | $0.00838/hr | $6.12 |
| e2-micro | 1 (1hr/day) | 30 | $0.00838/hr | $0.25 |
| Boot Disk 10GB | 1 | 730 | $0.04/GB/mo | $0.40 |

**Recommended Usage:** MIG at size 0 when idle = ~$0.40/month

## Performance Characteristics

### Monitoring Overhead
- CPU: < 1%
- Memory: ~30 MB
- Disk I/O: Minimal

### Scale-Out Time
- Detection: 2-7 seconds (monitor interval)
- GCP API call: 2-5 seconds
- Instance boot: 30-60 seconds
- Application start: 5-10 seconds
- **Total:** ~45-90 seconds

### Application Performance
- Flask response time: < 50ms (local)
- Flask response time: 100-200ms (cloud, from internet)
- Network latency: Variable based on location

## Failure Modes and Recovery

### Monitor Crash
- **Detection:** Manual observation or process monitoring
- **Recovery:** Restart monitor script
- **Prevention:** Use systemd service for auto-restart

### GCP API Failure
- **Symptom:** Trigger script returns error
- **Recovery:** Check gcloud authentication, retry
- **Prevention:** Implement retry logic with exponential backoff

### Cloud Instance Failure
- **Detection:** Health check endpoint failure
- **Recovery:** MIG automatically replaces failed instances
- **Prevention:** Use GCP autoscaling with health checks

### Network Connectivity Loss
- **Symptom:** Cannot reach GCP API
- **Recovery:** Restore internet connectivity
- **Impact:** Cannot scale out, local app continues serving

## Future Enhancements

1. **Multi-Cloud Support:** Add AWS, Azure burst capabilities
2. **Load Balancing:** Distribute traffic between local and cloud
3. **Stateful Migration:** Transfer application state to cloud
4. **Advanced Metrics:** Monitor application-specific KPIs
5. **Auto Scale-In:** Automatically reduce MIG size when load decreases
6. **Alerting:** Integrate with monitoring solutions (Prometheus, etc.)
7. **Container Support:** Use Docker/Kubernetes for consistency
8. **CI/CD Integration:** Automated deployment and testing

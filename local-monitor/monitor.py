#!/usr/bin/env python3
"""
Resource Monitor for Hybrid Cloud Bursting
Monitors CPU and memory usage and triggers GCP auto-scaling when thresholds are exceeded.
"""

import time
import psutil
import subprocess
import os

# Configuration
CPU_THRESHOLD = 75
MEM_THRESHOLD = 75
CHECK_INTERVAL = 5  # seconds
COOLDOWN = 180  # seconds

last_trigger_time = 0

def trigger_gcp():
    """Trigger GCP scale-out by calling the trigger script."""
    print("Triggering GCP scale-out...")
    
    # Determine the script path relative to this file
    script_dir = os.path.dirname(os.path.abspath(__file__))
    trigger_script = os.path.join(script_dir, "trigger_gcp.sh")
    
    try:
        result = subprocess.run(
            ["bash", trigger_script],
            check=True,
            capture_output=True,
            text=True
        )
        print(f"GCP trigger executed successfully")
        print(f"Output: {result.stdout}")
    except subprocess.CalledProcessError as e:
        print(f"ERROR: GCP trigger failed: {e}")
        print(f"Error output: {e.stderr}")
    except FileNotFoundError:
        print(f"ERROR: Trigger script not found at: {trigger_script}")

def main():
    """Main monitoring loop."""
    global last_trigger_time
    
    print("=" * 60)
    print("Hybrid Cloud Burst Monitor Started")
    print("=" * 60)
    print(f"CPU Threshold: {CPU_THRESHOLD}%")
    print(f"Memory Threshold: {MEM_THRESHOLD}%")
    print(f"Check Interval: {CHECK_INTERVAL} seconds")
    print(f"Cooldown Period: {COOLDOWN} seconds")
    print("=" * 60)
    
    while True:
        # Get current resource usage
        cpu = psutil.cpu_percent(interval=2)
        mem = psutil.virtual_memory().percent
        
        # Display current metrics
        status = "NORMAL"
        if cpu > CPU_THRESHOLD or mem > MEM_THRESHOLD:
            status = "THRESHOLD EXCEEDED"
        
        print(f"[{time.strftime('%Y-%m-%d %H:%M:%S')}] {status} | CPU={cpu:.1f}% | MEM={mem:.1f}%")
        
        # Check if thresholds are exceeded and cooldown has passed
        now = time.time()
        if (cpu > CPU_THRESHOLD or mem > MEM_THRESHOLD):
            if (now - last_trigger_time > COOLDOWN):
                trigger_gcp()
                last_trigger_time = now
            else:
                remaining = int(COOLDOWN - (now - last_trigger_time))
                print(f"Cooldown active: {remaining} seconds remaining")
        
        time.sleep(CHECK_INTERVAL)

if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\n\nMonitor stopped by user")
    except Exception as e:
        print(f"\n\nERROR: Unexpected error: {e}")
        raise

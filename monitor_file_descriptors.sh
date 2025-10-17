#!/bin/bash
# ComfyUI File Descriptor Monitor for Linux/WSL
# Tracks file descriptors and handles in real-time

INTERVAL=${1:-1}  # Default 1 second interval
DETAILED=${2:-false}

echo "=== ComfyUI File Descriptor Monitor ==="
echo "Monitoring every $INTERVAL seconds. Press Ctrl+C to stop."
echo ""

# Function to get ComfyUI process info
get_comfyui_process() {
    ps aux | grep -E "python.*main\.py" | grep -v grep | head -1
}

# Function to get file descriptor count
get_fd_count() {
    local pid=$1
    if [ -n "$pid" ]; then
        # Count open file descriptors
        ls /proc/$pid/fd 2>/dev/null | wc -l
    else
        echo "0"
    fi
}

# Function to get network connections
get_network_connections() {
    netstat -an 2>/dev/null | grep ":8188" | wc -l
}

# Function to get memory usage
get_memory_usage() {
    local pid=$1
    if [ -n "$pid" ]; then
        # Get memory usage in MB
        ps -p $pid -o rss= 2>/dev/null | awk '{print int($1/1024)}'
    else
        echo "0"
    fi
}

# Main monitoring loop
start_time=$(date +%s)
baseline_fds=0
max_fds=0
leak_detected=false

printf "%-8s %-8s %-8s %-8s %-8s %-8s %-15s\n" "Time" "PID" "FDs" "Memory" "Conn" "Status" "Increase"
echo "----------------------------------------------------------------"

while true; do
    timestamp=$(date +%H:%M:%S)
    
    # Get ComfyUI process
    comfy_process=$(get_comfyui_process)
    
    if [ -n "$comfy_process" ]; then
        pid=$(echo $comfy_process | awk '{print $2}')
        fd_count=$(get_fd_count $pid)
        memory_mb=$(get_memory_usage $pid)
        connections=$(get_network_connections)
        
        # Set baseline on first run
        if [ $baseline_fds -eq 0 ]; then
            baseline_fds=$fd_count
            echo "Baseline file descriptors: $baseline_fds"
        fi
        
        # Track maximum FDs
        if [ $fd_count -gt $max_fds ]; then
            max_fds=$fd_count
        fi
        
        # Detect potential leak
        fd_increase=$((fd_count - baseline_fds))
        status="OK"
        
        if [ $fd_increase -gt 100 ]; then
            status="LEAK DETECTED!"
            leak_detected=true
        elif [ $fd_increase -gt 50 ]; then
            status="WARNING"
        fi
        
        printf "%-8s %-8s %-8s %-8s %-8s %-8s %-15s\n" \
            "$timestamp" "$pid" "$fd_count" "${memory_mb}MB" "$connections" "$status" "+$fd_increase"
        
        # Show detailed info if requested
        if [ "$DETAILED" = "true" ] && [ $fd_increase -gt 20 ]; then
            echo "  File descriptor increase: +$fd_increase (baseline: $baseline_fds)"
        fi
    else
        printf "%-8s %-8s %-8s %-8s %-8s %-8s %-15s\n" \
            "$timestamp" "N/A" "N/A" "N/A" "N/A" "ComfyUI not running" "N/A"
    fi
    
    sleep $INTERVAL
done

# Summary when stopped (Ctrl+C)
echo ""
echo "=== Monitoring Summary ==="
duration=$(( $(date +%s) - start_time ))
echo "Duration: ${duration}s"
echo "Baseline FDs: $baseline_fds"
echo "Maximum FDs: $max_fds"
echo "Maximum increase: +$((max_fds - baseline_fds))"

if [ "$leak_detected" = true ]; then
    echo "RESULT: File descriptor leak detected!"
else
    echo "RESULT: No significant leak detected"
fi

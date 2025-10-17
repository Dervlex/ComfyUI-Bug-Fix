#!/bin/bash
# Quick ComfyUI File Descriptor Check for Linux/WSL

echo "=== Quick ComfyUI File Descriptor Check ==="

# Find ComfyUI process
comfy_process=$(ps aux | grep -E "python.*main\.py" | grep -v grep | head -1)

if [ -n "$comfy_process" ]; then
    pid=$(echo $comfy_process | awk '{print $2}')
    fd_count=$(ls /proc/$pid/fd 2>/dev/null | wc -l)
    memory_mb=$(ps -p $pid -o rss= 2>/dev/null | awk '{print int($1/1024)}')
    connections=$(netstat -an 2>/dev/null | grep ":8188" | wc -l)
    
    echo "Process ID: $pid"
    echo "File Descriptors: $fd_count"
    echo "Memory Usage: ${memory_mb}MB"
    echo "Port 8188 Connections: $connections"
    
    # Warning levels
    if [ $fd_count -gt 1000 ]; then
        echo "⚠️  WARNING: High file descriptor count - potential leak!"
    elif [ $fd_count -gt 500 ]; then
        echo "⚠️  CAUTION: Elevated file descriptor count"
    else
        echo "✅ File descriptor count looks normal"
    fi
    
    # Show what files are open (top 10)
    echo ""
    echo "Top 10 open files:"
    ls -la /proc/$pid/fd 2>/dev/null | head -11 | tail -10
else
    echo "❌ ComfyUI process not found"
    echo "Make sure ComfyUI is running with: python main.py"
fi

#!/bin/bash

echo "Starting ComfyUI with improved connection management..."

# Increase file descriptor limits
ulimit -n 65536

# Check current limits
echo "Current file descriptor limits:"
ulimit -n

# Set environment variables for better resource management
export COMFYUI_MAX_CONNECTIONS=50
export COMFYUI_LOG_LEVEL=INFO
export PYTHONUNBUFFERED=1

# Optimize Python for better performance
export PYTHONOPTIMIZE=0

echo "Configuration:"
echo "- Max connections: 50 (reduced from 100)"
echo "- Connection timeout: 5 minutes"
echo "- Automatic cleanup: enabled"
echo "- File descriptor limit: $(ulimit -n)"
echo

# Start ComfyUI with optimized settings
echo "Starting ComfyUI..."
python main.py --listen 0.0.0.0 --port 8188 --disable-auto-launch --enable-cors-header "*"

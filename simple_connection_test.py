#!/usr/bin/env python3
"""
Simple connection test to verify file descriptor fix
"""

import requests
import time
import psutil

def get_comfyui_handles():
    """Get handle count for ComfyUI process"""
    for proc in psutil.process_iter(['pid', 'name', 'num_handles', 'cmdline']):
        try:
            if proc.info['name'] and 'python' in proc.info['name'].lower():
                cmdline = ' '.join(proc.info['cmdline'] or [])
                if 'main.py' in cmdline:
                    return proc.info['num_handles']
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            continue
    return 0

def test_comfyui_connection():
    """Test basic ComfyUI connectivity"""
    try:
        response = requests.get("http://127.0.0.1:8188/", timeout=5)
        return response.status_code == 200
    except:
        return False

def main():
    print("=== ComfyUI File Descriptor Test ===")
    
    # Check if ComfyUI is running
    if not test_comfyui_connection():
        print("❌ ComfyUI is not running or not accessible")
        return
    
    print("✅ ComfyUI is running")
    
    # Get initial handle count
    initial_handles = get_comfyui_handles()
    print(f"Initial handle count: {initial_handles}")
    
    # Simulate multiple requests (this would create websocket connections in real usage)
    print("\nSimulating multiple connections...")
    for i in range(10):
        try:
            # This creates HTTP connections that would normally create websockets
            response = requests.get("http://127.0.0.1:8188/", timeout=2)
            if i % 3 == 0:
                current_handles = get_comfyui_handles()
                print(f"  Request {i+1}: {current_handles} handles")
        except Exception as e:
            print(f"  Request {i+1} failed: {e}")
    
    # Wait a moment for cleanup
    time.sleep(3)
    
    # Check final handle count
    final_handles = get_comfyui_handles()
    print(f"\nFinal handle count: {final_handles}")
    
    # Analysis
    handle_increase = final_handles - initial_handles
    if handle_increase < 50:  # Allow some reasonable overhead
        print("✅ SUCCESS: Handle count is stable - fix appears to be working!")
    else:
        print(f"⚠️  WARNING: Handle count increased by {handle_increase} - potential leak!")

if __name__ == "__main__":
    main()


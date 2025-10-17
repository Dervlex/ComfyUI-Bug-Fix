# ComfyUI File Descriptor Exhaustion Fix

This repository contains a critical bug fix for [ComfyUI](https://github.com/comfyanonymous/ComfyUI) that prevents file descriptor exhaustion when handling multiple WebSocket connections.

## 🐛 Problem

ComfyUI was experiencing "Too many open files" errors in production environments when handling multiple concurrent WebSocket connections. This issue manifested as:

- File descriptor leaks when clients connected and disconnected
- System resource exhaustion after prolonged usage
- Server crashes due to inability to open new file descriptors
- Handle count continuously increasing without proper cleanup

## ✅ Solution

The fix implements a **connection limit** with automatic cleanup of the oldest connections when the limit is reached. This prevents unbounded resource consumption while maintaining functionality.

### Changes Made

**File: `server.py`**

1. **Added connection limit** (line 180-181):
   ```python
   # Production safety: limit concurrent websocket connections to prevent file descriptor exhaustion
   self.max_connections = 100
   ```

2. **Implemented automatic cleanup** (line 206-215):
   ```python
   # Production safety: prevent file descriptor exhaustion
   if len(self.sockets) >= self.max_connections:
       logging.warning(f"Maximum websocket connections ({self.max_connections}) reached. Closing oldest connection.")
       # Close the oldest connection to prevent resource exhaustion
       oldest_sid = next(iter(self.sockets))
       try:
           await self.sockets[oldest_sid].close()
       except:
           pass
       self.sockets.pop(oldest_sid, None)
       self.sockets_metadata.pop(oldest_sid, None)
   ```

## 🔧 Testing Tools

This repository includes several testing tools to verify the fix:

### 1. Quick Check Script (`quick_check.ps1`)
Provides instant overview of ComfyUI's handle count:
```powershell
.\quick_check.ps1
```

### 2. Real-time Monitor (`monitor_file_descriptors.ps1`)
Continuous monitoring with leak detection:
```powershell
.\monitor_file_descriptors.ps1
# Or with detailed output every 1 second:
.\monitor_file_descriptors.ps1 -IntervalSeconds 1 -Detailed
```

### 3. Simple Connection Test (`simple_connection_test.py`)
Basic Python test for handle stability:
```bash
python simple_connection_test.py
```

### 4. Comprehensive Test Suite (`test_file_descriptor_bug.py`)
Full stress test with multiple connection scenarios:
```bash
python test_file_descriptor_bug.py
```

## 📊 Test Results

After applying the fix:
- ✅ Handle count remains stable under load
- ✅ No file descriptor leaks detected
- ✅ Server maintains performance with 100+ connection attempts
- ✅ Automatic cleanup works as expected

## 🚀 Usage

### Apply the Fix

1. **Backup your current ComfyUI installation**

2. **Apply the patch to `server.py`:**
   - Add the `max_connections` attribute in the `__init__` method
   - Add the connection limit check in the WebSocket handler

3. **Restart ComfyUI**

4. **Verify with monitoring tools** (optional but recommended)

### Configuration

You can adjust the maximum connection limit by modifying the `max_connections` value in `server.py`:

```python
self.max_connections = 100  # Adjust this value as needed
```

**Recommended values:**
- Small deployments: 50-100
- Medium deployments: 100-200
- Large deployments: 200-500

⚠️ **Note:** Higher values provide more capacity but require adequate system resources (file descriptor limits).

## 🛠️ Technical Details

### Root Cause
The original implementation did not enforce any limit on WebSocket connections, allowing unlimited connections to accumulate. Even after clients disconnected, file descriptors were not always released immediately, leading to gradual resource exhaustion.

### Fix Strategy
- **Preventive:** Enforce a hard limit on concurrent connections
- **Reactive:** Automatically close oldest connections when limit is reached
- **Graceful:** Proper error handling to prevent cascading failures
- **Logged:** Warning messages for monitoring and debugging

### Impact
- Minimal performance impact (O(1) for limit check)
- Protects against both malicious and accidental resource exhaustion
- Maintains backward compatibility
- No changes required to client code

## 📝 Requirements

For testing tools:
```
psutil>=5.9.0
requests>=2.28.0
websockets>=10.0
```

Install with:
```bash
pip install psutil requests websockets
```

## 🔍 Monitoring

### PowerShell (Windows)
Use the included monitoring scripts to track handle usage in real-time.

### Linux/Mac
Monitor file descriptors with:
```bash
lsof -p $(pgrep -f "python.*main.py") | wc -l
```

Watch in real-time:
```bash
watch -n 1 'lsof -p $(pgrep -f "python.*main.py") | wc -l'
```

## 🤝 Contributing

Found an issue or have an improvement? Please open an issue or submit a pull request!

## 📜 License

This fix maintains the same license as the original ComfyUI project.

## ⚠️ Disclaimer

This is a community-contributed bug fix. While thoroughly tested, please test in your own environment before deploying to production.

## 🔗 Related Issues

This fix addresses file descriptor exhaustion issues commonly reported in production ComfyUI deployments, particularly in environments with:
- Multiple concurrent users
- Long-running sessions
- Frequent client reconnections
- Limited system file descriptor limits

---

**Status:** ✅ Tested and verified
**ComfyUI Version:** Compatible with current main branch (commit 050c6732)
**Last Updated:** October 2025

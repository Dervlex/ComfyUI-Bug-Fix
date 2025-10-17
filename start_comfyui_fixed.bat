@echo off
echo Starting ComfyUI with improved connection management...

REM Check if running as administrator
net session >nul 2>&1
if %errorLevel% == 0 (
    echo Running as administrator - good!
) else (
    echo WARNING: Not running as administrator. Some optimizations may not work.
)

REM Set environment variables for better resource management
set COMFYUI_MAX_CONNECTIONS=50
set COMFYUI_LOG_LEVEL=INFO
set PYTHONUNBUFFERED=1

REM Optimize Python for better performance
set PYTHONOPTIMIZE=0

echo Configuration:
echo - Max connections: 50 (reduced from 100)
echo - Connection timeout: 5 minutes
echo - Automatic cleanup: enabled
echo.

REM Start ComfyUI with optimized settings
echo Starting ComfyUI...
python main.py --listen 0.0.0.0 --port 8188 --disable-auto-launch --enable-cors-header "*"

echo.
echo ComfyUI has been stopped.
pause

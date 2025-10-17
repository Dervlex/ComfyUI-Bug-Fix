# Quick ComfyUI Handle Check
Write-Host "=== Quick ComfyUI Handle Check ===" -ForegroundColor Green

# Find ComfyUI process
$comfyProcess = Get-Process | Where-Object { 
    $_.ProcessName -like "*python*" -and 
    $_.CommandLine -like "*main.py*" 
} | Select-Object -First 1

if ($comfyProcess) {
    $handles = $comfyProcess.HandleCount
    $threads = $comfyProcess.Threads.Count
    $memoryMB = [math]::Round($comfyProcess.WorkingSet / 1MB, 2)
    
    Write-Host "Process ID: $($comfyProcess.Id)" -ForegroundColor White
    Write-Host "Handle Count: $handles" -ForegroundColor $(if ($handles -gt 1000) { "Red" } elseif ($handles -gt 500) { "Yellow" } else { "Green" })
    Write-Host "Thread Count: $threads" -ForegroundColor White
    Write-Host "Memory Usage: ${memoryMB} MB" -ForegroundColor White
    
    # Check network connections
    $connections = (netstat -an | Select-String ":8188").Count
    Write-Host "Port 8188 Connections: $connections" -ForegroundColor White
    
    # Warning levels
    if ($handles -gt 1000) {
        Write-Host "⚠️  WARNING: High handle count - potential leak!" -ForegroundColor Red
    }
    elseif ($handles -gt 500) {
        Write-Host "⚠️  CAUTION: Elevated handle count" -ForegroundColor Yellow
    }
    else {
        Write-Host "✅ Handle count looks normal" -ForegroundColor Green
    }
}
else {
    Write-Host "❌ ComfyUI process not found" -ForegroundColor Red
    Write-Host "Make sure ComfyUI is running with: python main.py" -ForegroundColor Yellow
}


# ComfyUI File Descriptor Monitor
# Tracks handle count and file descriptors in real-time

param(
    [int]$IntervalSeconds = 1,
    [switch]$Detailed = $false
)

Write-Host "=== ComfyUI File Descriptor Monitor ===" -ForegroundColor Green
Write-Host "Monitoring every $IntervalSeconds seconds. Press Ctrl+C to stop." -ForegroundColor Yellow
Write-Host ""

# Function to get ComfyUI process info
function Get-ComfyUIProcess {
    $processes = Get-Process | Where-Object { 
        $_.ProcessName -like "*python*" -and 
        $_.CommandLine -like "*main.py*" 
    }
    return $processes
}

# Function to get detailed file descriptor info
function Get-DetailedFileInfo {
    $comfyProcess = Get-ComfyUIProcess | Select-Object -First 1
    if ($comfyProcess) {
        try {
            $handles = $comfyProcess.HandleCount
            $threads = $comfyProcess.Threads.Count
            $workingSet = [math]::Round($comfyProcess.WorkingSet / 1MB, 2)
            
            return @{
                ProcessId = $comfyProcess.Id
                Handles = $handles
                Threads = $threads
                MemoryMB = $workingSet
            }
        }
        catch {
            return $null
        }
    }
    return $null
}

# Function to get network connections
function Get-NetworkConnections {
    try {
        $connections = netstat -an | Select-String ":8188"
        return $connections.Count
    }
    catch {
        return 0
    }
}

# Main monitoring loop
$startTime = Get-Date
$baselineHandles = $null
$maxHandles = 0
$leakDetected = $false

Write-Host "Timestamp`t`tPID`tHandles`tThreads`tMemory(MB)`tConnections`tStatus" -ForegroundColor Cyan
Write-Host ("-" * 90) -ForegroundColor Gray

while ($true) {
    $timestamp = Get-Date -Format "HH:mm:ss"
    $processInfo = Get-DetailedFileInfo
    $connections = Get-NetworkConnections
    
    if ($processInfo) {
        # Set baseline on first run
        if ($null -eq $baselineHandles) {
            $baselineHandles = $processInfo.Handles
            Write-Host "Baseline handles: $baselineHandles" -ForegroundColor Green
        }
        
        # Track maximum handles
        if ($processInfo.Handles -gt $maxHandles) {
            $maxHandles = $processInfo.Handles
        }
        
        # Detect potential leak (more than 100 handles above baseline)
        $handleIncrease = $processInfo.Handles - $baselineHandles
        $status = "OK"
        $statusColor = "Green"
        
        if ($handleIncrease -gt 100) {
            $status = "LEAK DETECTED!"
            $statusColor = "Red"
            $leakDetected = $true
        }
        elseif ($handleIncrease -gt 50) {
            $status = "WARNING"
            $statusColor = "Yellow"
        }
        
        Write-Host "$timestamp`t$($processInfo.ProcessId)`t$($processInfo.Handles)`t$($processInfo.Threads)`t$($processInfo.MemoryMB)`t$connections`t$status" -ForegroundColor $statusColor
        
        # Show detailed info if requested
        if ($Detailed -and $handleIncrease -gt 20) {
            Write-Host "  Handle increase: +$handleIncrease (baseline: $baselineHandles)" -ForegroundColor Yellow
        }
    }
    else {
        Write-Host "$timestamp`t`t`t`t`t`t`tComfyUI not running" -ForegroundColor Red
    }
    
    Start-Sleep $IntervalSeconds
}

# Summary when stopped
Write-Host ""
Write-Host "=== Monitoring Summary ===" -ForegroundColor Green
Write-Host "Duration: $((Get-Date) - $startTime)" -ForegroundColor White
Write-Host "Baseline handles: $baselineHandles" -ForegroundColor White
Write-Host "Maximum handles: $maxHandles" -ForegroundColor White
Write-Host "Maximum increase: +$($maxHandles - $baselineHandles)" -ForegroundColor White

if ($leakDetected) {
    Write-Host "RESULT: File descriptor leak detected!" -ForegroundColor Red
}
else {
    Write-Host "RESULT: No significant leak detected" -ForegroundColor Green
}


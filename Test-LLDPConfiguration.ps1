<#
.SYNOPSIS
    Diagnostic script to troubleshoot LLDP configuration and connectivity

.DESCRIPTION
    This script performs comprehensive diagnostics of LLDP configuration on Windows,
    including adapter status, driver support, LLDP agent status, and neighbor detection.

.PARAMETER InterfaceAlias
    Specific network interface to diagnose. If not specified, checks all interfaces.

.EXAMPLE
    .\Test-LLDPConfiguration.ps1
    Runs diagnostics on all network interfaces.

.EXAMPLE
    .\Test-LLDPConfiguration.ps1 -InterfaceAlias "Ethernet"
    Runs diagnostics on the "Ethernet" interface only.

.NOTES
    Requirements:
    - Windows 10/11 or Windows Server 2016+
    - Administrator privileges (recommended)

    Author: Switch Discovery Tool
    Version: 1.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false)]
    [string]$InterfaceAlias
)

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "   LLDP Configuration Diagnostics      " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

if (-not $isAdmin) {
    Write-Host "`n[WARNING] Not running as Administrator. Some tests may be limited." -ForegroundColor Yellow
    Write-Host "For complete diagnostics, run PowerShell as Administrator.`n" -ForegroundColor Yellow
}

$testResults = @{
    WindowsVersion = $false
    NetworkAdapters = $false
    LLDPSupport = $false
    LLDPEnabled = $false
    Neighbors = $false
    Issues = @()
    Recommendations = @()
}

# Test 1: Windows Version
Write-Host "`n[TEST 1] Checking Windows Version..." -ForegroundColor Cyan
$osVersion = [System.Environment]::OSVersion.Version
$osVersionString = "$($osVersion.Major).$($osVersion.Minor) Build $($osVersion.Build)"

if ($osVersion.Major -ge 10) {
    Write-Host "  [PASS] Windows $osVersionString supports LLDP" -ForegroundColor Green
    $testResults.WindowsVersion = $true
} else {
    Write-Host "  [FAIL] Windows $osVersionString does not support LLDP" -ForegroundColor Red
    Write-Host "  LLDP requires Windows 10/Server 2016 or later" -ForegroundColor Yellow
    $testResults.Issues += "Unsupported Windows version"
    $testResults.Recommendations += "Upgrade to Windows 10/11 or Windows Server 2016+"
}

# Test 2: Network Adapters
Write-Host "`n[TEST 2] Checking Network Adapters..." -ForegroundColor Cyan
try {
    $adapters = if ($InterfaceAlias) {
        Get-NetAdapter -Name $InterfaceAlias -ErrorAction Stop
    } else {
        Get-NetAdapter | Where-Object { $_.Status -eq 'Up' }
    }

    if ($adapters) {
        Write-Host "  [PASS] Found $($adapters.Count) active adapter(s)" -ForegroundColor Green
        $testResults.NetworkAdapters = $true

        foreach ($adapter in $adapters) {
            Write-Host "`n  Interface: $($adapter.Name)" -ForegroundColor Yellow
            Write-Host "    Description: $($adapter.InterfaceDescription)"
            Write-Host "    Status: $($adapter.Status)"
            Write-Host "    Speed: $($adapter.LinkSpeed)"
            Write-Host "    MAC: $($adapter.MacAddress)"

            # Check if virtual adapter
            if ($adapter.InterfaceDescription -match 'Virtual|Hyper-V|VMware|VirtualBox') {
                Write-Host "    [WARNING] Virtual adapter - LLDP may not work" -ForegroundColor Yellow
                $testResults.Issues += "Virtual adapter detected: $($adapter.Name)"
                $testResults.Recommendations += "Use physical network adapter for LLDP"
            }

            # Check if wireless
            if ($adapter.InterfaceDescription -match 'Wireless|Wi-Fi|802.11') {
                Write-Host "    [WARNING] Wireless adapter - LLDP typically requires wired connection" -ForegroundColor Yellow
                $testResults.Issues += "Wireless adapter detected: $($adapter.Name)"
                $testResults.Recommendations += "Use wired Ethernet connection for LLDP"
            }
        }
    } else {
        Write-Host "  [FAIL] No active network adapters found" -ForegroundColor Red
        $testResults.Issues += "No active network adapters"
        $testResults.Recommendations += "Check network cable connection"
    }
} catch {
    Write-Host "  [FAIL] Could not query network adapters: $_" -ForegroundColor Red
    $testResults.Issues += "Cannot query network adapters"
}

# Test 3: LLDP Support
Write-Host "`n[TEST 3] Checking LLDP Support..." -ForegroundColor Cyan
try {
    $lldpAgents = if ($InterfaceAlias) {
        Get-NetLldpAgent -InterfaceAlias $InterfaceAlias -ErrorAction Stop
    } else {
        Get-NetLldpAgent -ErrorAction Stop
    }

    if ($lldpAgents) {
        Write-Host "  [PASS] LLDP is supported on this system" -ForegroundColor Green
        $testResults.LLDPSupport = $true

        foreach ($agent in $lldpAgents) {
            Write-Host "`n  Interface: $($agent.InterfaceAlias)" -ForegroundColor Yellow
            Write-Host "    Transmit Enabled: $($agent.TransmitEnabled)"
            Write-Host "    Receive Enabled: $($agent.ReceiveEnabled)"
            Write-Host "    Transmit Interval: $($agent.TransmitInterval) seconds"

            if (-not $agent.TransmitEnabled -or -not $agent.ReceiveEnabled) {
                Write-Host "    [WARNING] LLDP is not fully enabled" -ForegroundColor Yellow
                $testResults.Issues += "LLDP not enabled on: $($agent.InterfaceAlias)"
                $testResults.Recommendations += "Run Setup-LLDP.ps1 to enable LLDP"
            } else {
                $testResults.LLDPEnabled = $true
            }
        }
    } else {
        Write-Host "  [FAIL] No LLDP agents found" -ForegroundColor Red
        $testResults.Issues += "LLDP not available"
        $testResults.Recommendations += "Check if network adapter driver supports LLDP"
    }
} catch {
    Write-Host "  [FAIL] LLDP not supported or cmdlet not available: $_" -ForegroundColor Red
    $testResults.Issues += "LLDP support not available"
    $testResults.Recommendations += "Update network adapter driver"
}

# Test 4: LLDP Neighbors
Write-Host "`n[TEST 4] Checking for LLDP Neighbors..." -ForegroundColor Cyan
try {
    $neighbors = if ($InterfaceAlias) {
        Get-CimInstance -Namespace "root\StandardCimv2" -ClassName "MSFT_NetLldpMsapCache" -Filter "InterfaceAlias='$InterfaceAlias'" -ErrorAction Stop
    } else {
        Get-CimInstance -Namespace "root\StandardCimv2" -ClassName "MSFT_NetLldpMsapCache" -ErrorAction Stop
    }

    if ($neighbors) {
        Write-Host "  [PASS] Found $($neighbors.Count) LLDP neighbor(s)" -ForegroundColor Green
        $testResults.Neighbors = $true

        foreach ($neighbor in $neighbors) {
            Write-Host "`n  Neighbor on: $($neighbor.InterfaceAlias)" -ForegroundColor Yellow

            # Chassis ID (MAC)
            if ($neighbor.ChassisId) {
                $macAddress = ($neighbor.ChassisId | ForEach-Object { $_.ToString("X2") }) -join ":"
                Write-Host "    Switch MAC: $macAddress"
            }

            # System Name
            if ($neighbor.SystemName) {
                Write-Host "    Switch Name: $($neighbor.SystemName)"
            }

            # Port ID
            if ($neighbor.PortId) {
                $portId = [System.Text.Encoding]::ASCII.GetString($neighbor.PortId)
                Write-Host "    Port: $portId"
            }

            # VLAN
            if ($neighbor.PortVlanId) {
                Write-Host "    VLAN: $($neighbor.PortVlanId)"
            }

            # TTL
            if ($neighbor.TimeToLive) {
                Write-Host "    TTL: $($neighbor.TimeToLive) seconds"
            }
        }
    } else {
        Write-Host "  [FAIL] No LLDP neighbors detected" -ForegroundColor Yellow
        $testResults.Issues += "No LLDP neighbors found"
        $testResults.Recommendations += "Ensure switch has LLDP enabled"
        $testResults.Recommendations += "Wait 30-60 seconds after enabling LLDP"
        $testResults.Recommendations += "Verify physical connection to managed switch"
    }
} catch {
    Write-Host "  [FAIL] Could not query LLDP neighbors: $_" -ForegroundColor Red
}

# Test 5: Driver Information
Write-Host "`n[TEST 5] Checking Network Adapter Drivers..." -ForegroundColor Cyan
try {
    if ($adapters) {
        foreach ($adapter in $adapters) {
            Write-Host "`n  Interface: $($adapter.Name)" -ForegroundColor Yellow

            # Get driver info
            $driverInfo = Get-NetAdapterAdvancedProperty -Name $adapter.Name -ErrorAction SilentlyContinue |
                          Where-Object { $_.RegistryKeyword -match 'LLDP' }

            if ($driverInfo) {
                Write-Host "    [INFO] Driver has LLDP-related properties:" -ForegroundColor Green
                $driverInfo | ForEach-Object {
                    Write-Host "      $($_.DisplayName): $($_.DisplayValue)"
                }
            } else {
                Write-Host "    [INFO] No LLDP-specific driver properties found" -ForegroundColor Gray
            }

            # Check driver version
            $driver = Get-NetAdapter -Name $adapter.Name | Get-NetAdapterBinding -ErrorAction SilentlyContinue
            Write-Host "    Driver Date: $($adapter.DriverDate)"
            Write-Host "    Driver Version: $($adapter.DriverVersion)"
        }
    }
} catch {
    Write-Host "  [WARNING] Could not retrieve driver information" -ForegroundColor Yellow
}

# Test 6: Firewall (Layer 2, so shouldn't be an issue, but checking anyway)
Write-Host "`n[TEST 6] Checking System Configuration..." -ForegroundColor Cyan
Write-Host "  [INFO] LLDP operates at Layer 2 (Data Link) - no firewall rules needed" -ForegroundColor Green

# Check if services are running
try {
    $lldpSvc = Get-Service -Name "lldpsvc" -ErrorAction SilentlyContinue
    if ($lldpSvc) {
        if ($lldpSvc.Status -eq 'Running') {
            Write-Host "  [PASS] LLDP Service is running" -ForegroundColor Green
        } else {
            Write-Host "  [WARNING] LLDP Service exists but is not running: $($lldpSvc.Status)" -ForegroundColor Yellow
            $testResults.Issues += "LLDP service not running"
            $testResults.Recommendations += "Start LLDP service: Start-Service lldpsvc"
        }
    } else {
        Write-Host "  [INFO] No dedicated LLDP service found (normal for some Windows versions)" -ForegroundColor Gray
    }
} catch {
    Write-Host "  [INFO] Could not check for LLDP service" -ForegroundColor Gray
}

# Summary Report
Write-Host "`n`n========================================" -ForegroundColor Cyan
Write-Host "           DIAGNOSTIC SUMMARY           " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

$passedTests = @($testResults.WindowsVersion, $testResults.NetworkAdapters, $testResults.LLDPSupport, $testResults.LLDPEnabled, $testResults.Neighbors) | Where-Object { $_ -eq $true } | Measure-Object
$totalTests = 5

Write-Host "`nTests Passed: $($passedTests.Count)/$totalTests" -ForegroundColor $(if ($passedTests.Count -eq $totalTests) { "Green" } else { "Yellow" })

if ($testResults.Issues.Count -gt 0) {
    Write-Host "`n[ISSUES DETECTED]" -ForegroundColor Red
    $testResults.Issues | Select-Object -Unique | ForEach-Object {
        Write-Host "  - $_" -ForegroundColor Yellow
    }
}

if ($testResults.Recommendations.Count -gt 0) {
    Write-Host "`n[RECOMMENDATIONS]" -ForegroundColor Cyan
    $testResults.Recommendations | Select-Object -Unique | ForEach-Object {
        Write-Host "  - $_" -ForegroundColor Gray
    }
}

# Overall Status
Write-Host "`n[OVERALL STATUS] " -NoNewline
if ($testResults.Neighbors) {
    Write-Host "SUCCESS - LLDP is working correctly!" -ForegroundColor Green
    Write-Host "You can now use Get-SwitchInfo.ps1 to view switch details." -ForegroundColor Green
} elseif ($testResults.LLDPEnabled) {
    Write-Host "PARTIAL - LLDP is enabled but no neighbors detected" -ForegroundColor Yellow
    Write-Host "Ensure your switch has LLDP enabled and wait 30-60 seconds." -ForegroundColor Yellow
} elseif ($testResults.LLDPSupport) {
    Write-Host "ACTION REQUIRED - LLDP is supported but not enabled" -ForegroundColor Yellow
    Write-Host "Run Setup-LLDP.ps1 to enable LLDP on your adapters." -ForegroundColor Yellow
} else {
    Write-Host "FAILED - LLDP is not available on this system" -ForegroundColor Red
    Write-Host "Check network adapter driver support and Windows version." -ForegroundColor Red
}

Write-Host "`n[INFO] Diagnostics complete.`n" -ForegroundColor Green

<#
.SYNOPSIS
    Setup script to enable LLDP on Windows network adapters

.DESCRIPTION
    This script enables LLDP (Link Layer Discovery Protocol) on all physical network adapters
    or a specific adapter. It must be run with Administrator privileges.

.PARAMETER InterfaceAlias
    Specific network interface to enable LLDP on. If not specified, enables on all physical adapters.

.PARAMETER Force
    Skip confirmation prompts.

.EXAMPLE
    .\Setup-LLDP.ps1
    Enables LLDP on all physical network adapters with confirmation.

.EXAMPLE
    .\Setup-LLDP.ps1 -InterfaceAlias "Ethernet" -Force
    Enables LLDP on the "Ethernet" interface without confirmation.

.NOTES
    Requirements:
    - Windows 10/11 or Windows Server 2016+
    - Administrator privileges (required)

    Author: Switch Discovery Tool
    Version: 1.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false)]
    [string]$InterfaceAlias,

    [Parameter(Mandatory=$false)]
    [switch]$Force
)

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "[ERROR] This script requires Administrator privileges." -ForegroundColor Red
    Write-Host "Please right-click PowerShell and select 'Run as Administrator', then run this script again." -ForegroundColor Yellow
    exit 1
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "     LLDP Setup for Windows            " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# Check Windows version
$osVersion = [System.Environment]::OSVersion.Version
Write-Host "`nOS Version: $($osVersion.Major).$($osVersion.Minor) Build $($osVersion.Build)" -ForegroundColor Gray

if ($osVersion.Major -lt 10) {
    Write-Host "[ERROR] This script requires Windows 10/Server 2016 or later." -ForegroundColor Red
    exit 1
}

# Get network adapters
Write-Host "`n[INFO] Detecting network adapters..." -ForegroundColor Green

$adapters = if ($InterfaceAlias) {
    Get-NetAdapter -Name $InterfaceAlias -ErrorAction SilentlyContinue
} else {
    Get-NetAdapter | Where-Object {
        $_.Status -eq 'Up' -and
        $_.InterfaceDescription -notmatch 'Virtual|Loopback|Bluetooth|Wireless|Wi-Fi'
    }
}

if (-not $adapters) {
    Write-Host "[ERROR] No suitable network adapters found." -ForegroundColor Red
    if ($InterfaceAlias) {
        Write-Host "Interface '$InterfaceAlias' not found." -ForegroundColor Red
    } else {
        Write-Host "No physical Ethernet adapters detected." -ForegroundColor Red
    }
    exit 1
}

Write-Host "[INFO] Found $($adapters.Count) adapter(s) to configure:" -ForegroundColor Green
$adapters | Format-Table -Property Name, InterfaceDescription, Status, LinkSpeed -AutoSize

# Confirm action
if (-not $Force) {
    Write-Host "`n[?] Enable LLDP on the above adapter(s)? (Y/N): " -ForegroundColor Yellow -NoNewline
    $response = Read-Host
    if ($response -ne 'Y' -and $response -ne 'y') {
        Write-Host "[INFO] Operation cancelled by user." -ForegroundColor Gray
        exit 0
    }
}

# Enable LLDP on each adapter
Write-Host "`n[INFO] Enabling LLDP..." -ForegroundColor Green
$successCount = 0
$failCount = 0

foreach ($adapter in $adapters) {
    try {
        Write-Host "  Processing: $($adapter.Name)..." -NoNewline

        # Try to enable LLDP agent
        Enable-NetLldpAgent -InterfaceAlias $adapter.Name -ErrorAction Stop

        # Verify it was enabled
        $lldpAgent = Get-NetLldpAgent -InterfaceAlias $adapter.Name -ErrorAction SilentlyContinue

        if ($lldpAgent -and $lldpAgent.TransmitEnabled -and $lldpAgent.ReceiveEnabled) {
            Write-Host " [SUCCESS]" -ForegroundColor Green
            $successCount++
        } else {
            Write-Host " [PARTIAL]" -ForegroundColor Yellow
            Write-Host "    LLDP enabled but may not be fully functional" -ForegroundColor Yellow
            $successCount++
        }

    } catch {
        Write-Host " [FAILED]" -ForegroundColor Red
        Write-Host "    Error: $_" -ForegroundColor Red
        $failCount++

        # Check if adapter supports LLDP
        if ($_.Exception.Message -match "not supported|not available") {
            Write-Host "    This adapter may not support LLDP" -ForegroundColor Gray
            Write-Host "    Consider updating the network driver" -ForegroundColor Gray
        }
    }
}

# Summary
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "              SUMMARY                   " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Successfully configured: $successCount adapter(s)" -ForegroundColor Green
if ($failCount -gt 0) {
    Write-Host "Failed to configure: $failCount adapter(s)" -ForegroundColor Red
}

# Show current LLDP status
Write-Host "`n[INFO] Current LLDP Status:" -ForegroundColor Green
try {
    $allLldpAgents = Get-NetLldpAgent -ErrorAction SilentlyContinue
    if ($allLldpAgents) {
        $allLldpAgents | Format-Table -Property InterfaceAlias, TransmitEnabled, ReceiveEnabled, TransmitInterval -AutoSize
    } else {
        Write-Host "  No LLDP agents found" -ForegroundColor Yellow
    }
} catch {
    Write-Host "  Could not retrieve LLDP status" -ForegroundColor Yellow
}

# Next steps
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "            NEXT STEPS                  " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "1. Wait 30-60 seconds for LLDP packets to be exchanged" -ForegroundColor Gray
Write-Host "2. Ensure LLDP is enabled on your network switch" -ForegroundColor Gray
Write-Host "3. Run Get-SwitchInfo.ps1 to discover connected switches" -ForegroundColor Gray
Write-Host "`n   Example:" -ForegroundColor Green
Write-Host "   PS> .\Get-SwitchInfo.ps1" -ForegroundColor White

Write-Host "`n[INFO] Setup complete!" -ForegroundColor Green

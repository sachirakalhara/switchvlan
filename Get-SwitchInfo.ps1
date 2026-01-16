<#
.SYNOPSIS
    Network Switch Discovery Tool using LLDP Protocol

.DESCRIPTION
    This script discovers connected network switch information using LLDP (Link Layer Discovery Protocol).
    It retrieves switch MAC address, name, port number, and VLAN details from connected network interfaces.

.PARAMETER InterfaceAlias
    Specific network interface to query. If not specified, queries all active interfaces.

.PARAMETER Detailed
    Show detailed LLDP information including all TLVs (Type-Length-Values).

.EXAMPLE
    .\Get-SwitchInfo.ps1
    Queries all active network interfaces for LLDP information.

.EXAMPLE
    .\Get-SwitchInfo.ps1 -InterfaceAlias "Ethernet"
    Queries only the "Ethernet" interface for LLDP information.

.EXAMPLE
    .\Get-SwitchInfo.ps1 -Detailed
    Shows detailed LLDP information for all interfaces.

.NOTES
    Requirements:
    - Windows 10/11 or Windows Server 2016+
    - Administrator privileges (recommended)
    - LLDP must be enabled on the network switch and Windows adapter

    Author: Switch Discovery Tool
    Version: 1.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false)]
    [string]$InterfaceAlias,

    [Parameter(Mandatory=$false)]
    [switch]$Detailed
)

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Warning "This script works best when run as Administrator. Some features may be limited."
}

function Get-LLDPNeighborInfo {
    <#
    .SYNOPSIS
        Retrieves LLDP neighbor information from network adapters
    #>
    param(
        [string]$InterfaceName
    )

    try {
        # Method 1: Try using NetLldpAgent cmdlet (Windows 10/11, Server 2016+)
        $lldpAgents = if ($InterfaceName) {
            Get-NetLldpAgent -InterfaceAlias $InterfaceName -ErrorAction SilentlyContinue
        } else {
            Get-NetLldpAgent -ErrorAction SilentlyContinue
        }

        if ($lldpAgents) {
            Write-Host "`n[INFO] Found LLDP Agent(s)" -ForegroundColor Green
            return $lldpAgents
        }
    } catch {
        Write-Verbose "NetLldpAgent cmdlet not available or failed: $_"
    }

    # Method 2: Try WMI/CIM approach
    try {
        $networkAdapters = if ($InterfaceName) {
            Get-NetAdapter -Name $InterfaceName | Where-Object { $_.Status -eq 'Up' }
        } else {
            Get-NetAdapter | Where-Object { $_.Status -eq 'Up' }
        }

        return $networkAdapters
    } catch {
        Write-Error "Failed to query network adapters: $_"
        return $null
    }
}

function Get-LLDPNeighbors {
    <#
    .SYNOPSIS
        Get LLDP neighbors using netsh command
    #>
    param(
        [string]$InterfaceName
    )

    try {
        # Try netsh command to get LLDP neighbors
        $netshOutput = netsh lan show interfaces 2>&1

        if ($LASTEXITCODE -eq 0) {
            return $netshOutput
        }
    } catch {
        Write-Verbose "netsh command failed: $_"
    }

    return $null
}

function Parse-LLDPData {
    <#
    .SYNOPSIS
        Parses LLDP data and extracts switch information
    #>
    param(
        [Parameter(Mandatory=$true)]
        $LLDPData
    )

    $switchInfo = @()

    foreach ($adapter in $LLDPData) {
        # Get interface details
        $ifAlias = $adapter.InterfaceAlias
        $ifIndex = $adapter.InterfaceIndex
        $ifDesc = $adapter.InterfaceDescription

        Write-Host "`n========================================" -ForegroundColor Cyan
        Write-Host "Interface: $ifAlias" -ForegroundColor Yellow
        Write-Host "========================================" -ForegroundColor Cyan

        # Try to get LLDP neighbor information
        try {
            # Use MSFT_NetLldpAgent WMI class
            $lldpInfo = Get-CimInstance -Namespace "root\StandardCimv2" -ClassName "MSFT_NetLldpAgent" -Filter "InterfaceAlias='$ifAlias'" -ErrorAction SilentlyContinue

            if ($lldpInfo) {
                $info = [PSCustomObject]@{
                    Interface = $ifAlias
                    InterfaceDescription = $ifDesc
                    SwitchMACAddress = "Not Available"
                    SwitchName = "Not Available"
                    SwitchPort = "Not Available"
                    VLAN = "Not Available"
                    Status = "LLDP Agent Found"
                }

                # Check if LLDP is enabled
                if ($lldpInfo.TransmitEnabled -and $lldpInfo.ReceiveEnabled) {
                    Write-Host "  LLDP Status: " -NoNewline
                    Write-Host "Enabled (Tx: $($lldpInfo.TransmitEnabled), Rx: $($lldpInfo.ReceiveEnabled))" -ForegroundColor Green
                    $info.Status = "Enabled"
                } else {
                    Write-Host "  LLDP Status: " -NoNewline
                    Write-Host "Disabled or Partially Enabled" -ForegroundColor Yellow
                    $info.Status = "Disabled"
                }

                # Try to get neighbor information from MSFT_NetLldpMsapCache
                $neighbors = Get-CimInstance -Namespace "root\StandardCimv2" -ClassName "MSFT_NetLldpMsapCache" -Filter "InterfaceAlias='$ifAlias'" -ErrorAction SilentlyContinue

                if ($neighbors) {
                    foreach ($neighbor in $neighbors) {
                        Write-Host "`n  Switch Information:" -ForegroundColor Green

                        # Chassis ID (MAC Address)
                        if ($neighbor.ChassisId) {
                            $macAddress = ($neighbor.ChassisId | ForEach-Object { $_.ToString("X2") }) -join ":"
                            $info.SwitchMACAddress = $macAddress
                            Write-Host "    MAC Address: $macAddress"
                        }

                        # System Name
                        if ($neighbor.SystemName) {
                            $info.SwitchName = $neighbor.SystemName
                            Write-Host "    Switch Name: $($neighbor.SystemName)"
                        }

                        # Port ID
                        if ($neighbor.PortId) {
                            $portId = [System.Text.Encoding]::ASCII.GetString($neighbor.PortId)
                            $info.SwitchPort = $portId
                            Write-Host "    Port Number: $portId"
                        }

                        # System Description
                        if ($neighbor.SystemDescription) {
                            Write-Host "    Description: $($neighbor.SystemDescription)"
                        }

                        # Management Address
                        if ($neighbor.ManagementAddress) {
                            $mgmtAddr = ($neighbor.ManagementAddress | ForEach-Object { $_ }) -join "."
                            Write-Host "    Management IP: $mgmtAddr"
                        }

                        # Port VLAN ID
                        if ($neighbor.PortVlanId) {
                            $info.VLAN = $neighbor.PortVlanId
                            Write-Host "    Port VLAN ID: $($neighbor.PortVlanId)"
                        }

                        # Time to Live
                        if ($neighbor.TimeToLive) {
                            Write-Host "    TTL: $($neighbor.TimeToLive) seconds"
                        }
                    }
                } else {
                    Write-Host "  No LLDP neighbors detected on this interface." -ForegroundColor Yellow
                    Write-Host "  Possible reasons:" -ForegroundColor Yellow
                    Write-Host "    - Switch doesn't support LLDP or it's disabled" -ForegroundColor Gray
                    Write-Host "    - No physical connection to switch" -ForegroundColor Gray
                    Write-Host "    - LLDP packets haven't been received yet" -ForegroundColor Gray
                }

                $switchInfo += $info

            } else {
                Write-Host "  LLDP Agent: Not Available" -ForegroundColor Yellow
                Write-Host "  Note: LLDP may not be supported on this adapter" -ForegroundColor Gray

                $info = [PSCustomObject]@{
                    Interface = $ifAlias
                    InterfaceDescription = $ifDesc
                    SwitchMACAddress = "N/A"
                    SwitchName = "N/A"
                    SwitchPort = "N/A"
                    VLAN = "N/A"
                    Status = "LLDP Not Available"
                }
                $switchInfo += $info
            }

        } catch {
            Write-Host "  Error querying LLDP data: $_" -ForegroundColor Red
        }
    }

    return $switchInfo
}

function Enable-LLDPOnAdapter {
    <#
    .SYNOPSIS
        Attempts to enable LLDP on network adapters
    #>
    param(
        [string]$InterfaceName
    )

    Write-Host "`n[INFO] Attempting to enable LLDP..." -ForegroundColor Yellow

    try {
        if ($InterfaceName) {
            Enable-NetLldpAgent -InterfaceAlias $InterfaceName -ErrorAction Stop
            Write-Host "[SUCCESS] LLDP enabled on $InterfaceName" -ForegroundColor Green
        } else {
            $adapters = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' }
            foreach ($adapter in $adapters) {
                try {
                    Enable-NetLldpAgent -InterfaceAlias $adapter.Name -ErrorAction Stop
                    Write-Host "[SUCCESS] LLDP enabled on $($adapter.Name)" -ForegroundColor Green
                } catch {
                    Write-Host "[WARNING] Could not enable LLDP on $($adapter.Name): $_" -ForegroundColor Yellow
                }
            }
        }
    } catch {
        Write-Host "[ERROR] Failed to enable LLDP: $_" -ForegroundColor Red
        Write-Host "You may need to enable LLDP manually through network adapter properties." -ForegroundColor Yellow
    }
}

function Show-Summary {
    <#
    .SYNOPSIS
        Displays a summary table of all discovered switches
    #>
    param(
        [Parameter(Mandatory=$true)]
        [array]$SwitchData
    )

    Write-Host "`n`n========================================" -ForegroundColor Cyan
    Write-Host "       SWITCH DISCOVERY SUMMARY        " -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan

    $SwitchData | Format-Table -AutoSize -Property Interface, SwitchName, SwitchMACAddress, SwitchPort, VLAN, Status
}

# Main Script Execution
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Network Switch Discovery Tool (LLDP)  " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# Check Windows version
$osVersion = [System.Environment]::OSVersion.Version
Write-Host "`nOS Version: $($osVersion.Major).$($osVersion.Minor) Build $($osVersion.Build)" -ForegroundColor Gray

if ($osVersion.Major -lt 10) {
    Write-Warning "This script requires Windows 10/Server 2016 or later for full LLDP support."
    exit 1
}

# Get network adapters
Write-Host "`n[INFO] Querying network interfaces..." -ForegroundColor Green

$adapters = if ($InterfaceAlias) {
    Get-NetAdapter -Name $InterfaceAlias -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' }
} else {
    Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Virtual|Loopback|Bluetooth' }
}

if (-not $adapters) {
    Write-Host "[ERROR] No active network interfaces found." -ForegroundColor Red
    if ($InterfaceAlias) {
        Write-Host "Interface '$InterfaceAlias' not found or not active." -ForegroundColor Red
    }
    exit 1
}

Write-Host "[INFO] Found $($adapters.Count) active interface(s)" -ForegroundColor Green

# Parse LLDP data
$switchData = Parse-LLDPData -LLDPData $adapters

# Show summary
if ($switchData -and $switchData.Count -gt 0) {
    Show-Summary -SwitchData $switchData

    # Check if any LLDP data was actually found
    $foundData = $switchData | Where-Object { $_.SwitchName -ne "Not Available" -and $_.SwitchName -ne "N/A" }

    if (-not $foundData) {
        Write-Host "`n[TIP] No LLDP neighbors detected. Try these steps:" -ForegroundColor Yellow
        Write-Host "  1. Ensure you're connected to a managed switch with LLDP enabled" -ForegroundColor Gray
        Write-Host "  2. Enable LLDP on your network adapter (requires admin rights)" -ForegroundColor Gray
        Write-Host "  3. Wait 30-60 seconds after enabling LLDP for neighbors to appear" -ForegroundColor Gray
        Write-Host "  4. Verify the switch port has LLDP transmit enabled" -ForegroundColor Gray

        if ($isAdmin) {
            Write-Host "`n[?] Would you like to enable LLDP on your adapter(s)? (Y/N): " -ForegroundColor Yellow -NoNewline
            $response = Read-Host
            if ($response -eq 'Y' -or $response -eq 'y') {
                Enable-LLDPOnAdapter -InterfaceName $InterfaceAlias
                Write-Host "`n[INFO] Wait 30-60 seconds, then run this script again to see neighbors." -ForegroundColor Green
            }
        } else {
            Write-Host "`n[INFO] Run this script as Administrator to enable LLDP automatically." -ForegroundColor Yellow
        }
    }
} else {
    Write-Host "`n[ERROR] No data retrieved." -ForegroundColor Red
}

Write-Host "`n[INFO] Script completed." -ForegroundColor Green

# Quick Start Guide

Get your network switch information in 3 simple steps!

## Prerequisites

- Windows 10, Windows 11, or Windows Server 2016+
- Physical Ethernet connection to a managed switch
- PowerShell (built into Windows)

## Installation

1. **Download the repository**
   ```powershell
   git clone <repository-url>
   cd switchvlan
   ```

2. **Allow script execution** (first time only)
   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

## Usage

### Option 1: Quick Discovery (Recommended)

Just run the main script - it will guide you through setup if needed:

```powershell
# Open PowerShell as Administrator (right-click > Run as Administrator)
.\Get-SwitchInfo.ps1
```

### Option 2: Step-by-Step Setup

If the quick method doesn't find your switch, follow these steps:

**Step 1: Run Diagnostics**
```powershell
# Check your LLDP configuration
.\Test-LLDPConfiguration.ps1
```

**Step 2: Enable LLDP** (if needed)
```powershell
# Run as Administrator
.\Setup-LLDP.ps1
```

**Step 3: Wait and Discover**
```powershell
# Wait 30-60 seconds, then discover switches
.\Get-SwitchInfo.ps1
```

## What You'll See

If everything works, you'll see output like this:

```
========================================
  Network Switch Discovery Tool (LLDP)
========================================

Interface: Ethernet
  LLDP Status: Enabled

  Switch Information:
    MAC Address: 00:1A:2B:3C:4D:5E
    Switch Name: CORE-SW-01
    Port Number: GigabitEthernet1/0/24
    Port VLAN ID: 100
```

## Troubleshooting

### No neighbors detected?

1. **Enable LLDP on Windows**
   ```powershell
   # Run as Administrator
   .\Setup-LLDP.ps1
   ```

2. **Check your switch has LLDP enabled**
   - Most managed switches support LLDP
   - Check switch documentation for enable command
   - Cisco: `lldp run`
   - HP: `lldp run`

3. **Wait 30-60 seconds**
   - LLDP packets are sent every 30 seconds
   - Give it time to receive the first packet

4. **Verify connection**
   - Must be physical Ethernet (not Wi-Fi)
   - Must be connected to a managed switch
   - Cable must be properly connected

### Still having issues?

Run the diagnostic tool:
```powershell
.\Test-LLDPConfiguration.ps1
```

This will tell you exactly what's wrong and how to fix it.

## Common Use Cases

### Check specific interface
```powershell
# List your interfaces first
Get-NetAdapter | Where-Object {$_.Status -eq 'Up'} | Select Name

# Check specific one
.\Get-SwitchInfo.ps1 -InterfaceAlias "Ethernet"
```

### Monitor continuously
```powershell
# Check every 5 minutes
while ($true) {
    Clear-Host
    .\Get-SwitchInfo.ps1
    Start-Sleep 300
}
```

### Check before and after moving a cable
```powershell
# Before
.\Get-SwitchInfo.ps1

# Move cable to different port

# Wait 30 seconds, then check again
Start-Sleep 30
.\Get-SwitchInfo.ps1
```

## What Information You Get

- **Switch MAC Address** - Unique identifier of the switch
- **Switch Name** - Hostname of the switch (e.g., "CORE-SW-01")
- **Port Number** - Which port you're connected to (e.g., "Gi1/0/24")
- **VLAN ID** - Native VLAN on the port (e.g., "100")
- **Switch Description** - Model and software version
- **Management IP** - IP address to manage the switch

## When LLDP Won't Work

LLDP requires:
- Physical Ethernet connection (not Wi-Fi or Bluetooth)
- Managed switch with LLDP support
- LLDP enabled on both Windows and the switch

LLDP will NOT work with:
- Home/consumer unmanaged switches
- Direct PC-to-PC connections
- Wireless connections
- Some virtual network adapters

## Need Help?

1. Read the full [README.md](README.md) for detailed information
2. Run diagnostics: `.\Test-LLDPConfiguration.ps1`
3. Check your switch documentation
4. Open an issue in the repository

## Tips

- Always run PowerShell as Administrator for best results
- LLDP data updates every 30 seconds
- Some adapters may need a driver update for LLDP support
- Virtual machines typically can't use LLDP (needs physical NIC)

That's it! You should now be able to discover your network switch information.

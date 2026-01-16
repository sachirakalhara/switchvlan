# Network Switch Discovery Tool

A PowerShell-based tool to discover connected network switch information using LLDP (Link Layer Discovery Protocol). This tool retrieves switch MAC address, name, port number, and VLAN details from your network connection.

## Features

- **Switch Discovery**: Automatically discovers connected switches via LLDP
- **Comprehensive Information**: Retrieves MAC address, switch name, port number, and VLAN details
- **Multi-Interface Support**: Can query all network interfaces or specific ones
- **Automatic LLDP Enablement**: Can enable LLDP on your Windows adapters
- **User-Friendly Output**: Clean, formatted display of switch information
- **Error Handling**: Robust error handling with helpful troubleshooting tips

## Requirements

- **Operating System**: Windows 10, Windows 11, Windows Server 2016 or later
- **PowerShell**: Version 5.1 or later (built into modern Windows)
- **Privileges**: Administrator rights (recommended for full functionality)
- **Network**:
  - Physical connection to a managed network switch
  - Switch must have LLDP enabled (most enterprise switches support this)

## What is LLDP?

LLDP (Link Layer Discovery Protocol) is an industry-standard protocol that allows network devices to advertise their identity and capabilities to neighbors. When enabled:

- Switches broadcast information about themselves every 30 seconds
- Your computer can receive and parse these broadcasts
- You can discover what switch and port you're connected to

## Installation

1. **Download the Script**
   ```powershell
   # Clone the repository or download Get-SwitchInfo.ps1
   git clone <repository-url>
   cd switchvlan
   ```

2. **Set Execution Policy** (if needed)
   ```powershell
   # Run PowerShell as Administrator
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

3. **Verify Requirements**
   ```powershell
   # Check PowerShell version
   $PSVersionTable.PSVersion

   # Should be 5.1 or higher
   ```

## Usage

### Basic Usage

Query all active network interfaces:

```powershell
.\Get-SwitchInfo.ps1
```

### Query Specific Interface

Query a specific network interface by name:

```powershell
.\Get-SwitchInfo.ps1 -InterfaceAlias "Ethernet"
```

To find your interface names:
```powershell
Get-NetAdapter | Where-Object {$_.Status -eq 'Up'} | Select-Object Name, InterfaceDescription
```

### Detailed Output

Show detailed LLDP information:

```powershell
.\Get-SwitchInfo.ps1 -Detailed
```

### Run as Administrator

For full functionality (enabling LLDP, etc.):

```powershell
# Right-click PowerShell and select "Run as Administrator"
.\Get-SwitchInfo.ps1
```

## Output Example

```
========================================
  Network Switch Discovery Tool (LLDP)
========================================

OS Version: 10.0 Build 19045

[INFO] Querying network interfaces...
[INFO] Found 1 active interface(s)

========================================
Interface: Ethernet
========================================
  LLDP Status: Enabled (Tx: True, Rx: True)

  Switch Information:
    MAC Address: 00:1A:2B:3C:4D:5E
    Switch Name: CORE-SW-01
    Port Number: GigabitEthernet1/0/24
    Description: Cisco IOS Software, Version 15.2
    Management IP: 192.168.1.1
    Port VLAN ID: 100
    TTL: 120 seconds


========================================
       SWITCH DISCOVERY SUMMARY
========================================

Interface SwitchName   SwitchMACAddress      SwitchPort              VLAN Status
--------- ----------   ----------------      ----------              ---- ------
Ethernet  CORE-SW-01   00:1A:2B:3C:4D:5E     GigabitEthernet1/0/24   100  Enabled
```

## First-Time Setup

### Enable LLDP on Windows

LLDP might not be enabled by default on your Windows network adapter. The script can enable it for you:

1. **Run the script as Administrator**
   ```powershell
   # Right-click PowerShell, select "Run as Administrator"
   .\Get-SwitchInfo.ps1
   ```

2. **Enable LLDP when prompted**
   - If no neighbors are detected, the script will ask if you want to enable LLDP
   - Type `Y` and press Enter

3. **Wait and re-run**
   - Wait 30-60 seconds for LLDP packets to be exchanged
   - Run the script again to see detected switches

### Manual LLDP Enablement

You can also enable LLDP manually:

```powershell
# Enable LLDP on specific adapter
Enable-NetLldpAgent -InterfaceAlias "Ethernet"

# Enable on all adapters
Get-NetAdapter | Where-Object {$_.Status -eq 'Up'} | ForEach-Object {
    Enable-NetLldpAgent -InterfaceAlias $_.Name
}
```

### Enable LLDP on Your Switch

Make sure LLDP is enabled on your network switch. Commands vary by manufacturer:

**Cisco:**
```
configure terminal
lldp run
interface GigabitEthernet1/0/1
lldp transmit
lldp receive
```

**HP/Aruba:**
```
lldp run
```

**Juniper:**
```
set protocols lldp interface all
```

## Troubleshooting

### No LLDP Neighbors Detected

**Possible Causes:**
1. LLDP is not enabled on your Windows adapter
2. LLDP is not enabled on the switch
3. You're connected to an unmanaged switch (no LLDP support)
4. Virtual or wireless adapter (LLDP typically works on physical Ethernet only)

**Solutions:**
- Run the script as Administrator and enable LLDP when prompted
- Check switch configuration to ensure LLDP is enabled
- Wait 30-60 seconds after enabling LLDP before querying
- Connect via physical Ethernet cable to a managed switch

### LLDP Agent Not Available

**Possible Causes:**
1. Network adapter driver doesn't support LLDP
2. Older Windows version (pre-Windows 10)
3. Virtual network adapter

**Solutions:**
- Update your network adapter driver
- Use a different physical network adapter
- Check if your adapter supports LLDP in Device Manager properties

### Access Denied Errors

**Cause:** Script needs Administrator privileges

**Solution:**
```powershell
# Right-click PowerShell and select "Run as Administrator"
```

### Script Execution Disabled

**Error:** "execution of scripts is disabled on this system"

**Solution:**
```powershell
# Run as Administrator
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

## Advanced Usage

### Check LLDP Status

```powershell
# Check if LLDP is enabled on adapters
Get-NetLldpAgent | Select-Object InterfaceAlias, TransmitEnabled, ReceiveEnabled

# View LLDP neighbor cache
Get-CimInstance -Namespace "root\StandardCimv2" -ClassName "MSFT_NetLldpMsapCache"
```

### Continuous Monitoring

Create a scheduled task or loop to continuously monitor:

```powershell
# Monitor every 5 minutes
while ($true) {
    Clear-Host
    .\Get-SwitchInfo.ps1
    Start-Sleep -Seconds 300
}
```

### Export to CSV

Modify the script to export results:

```powershell
# Run script and export to CSV
.\Get-SwitchInfo.ps1 | Export-Csv -Path "switch-info.csv" -NoTypeInformation
```

## Supported Switch Vendors

LLDP is an industry-standard protocol supported by most enterprise switch manufacturers:

- Cisco (Catalyst, Nexus, etc.)
- HP/HPE/Aruba
- Juniper Networks
- Dell/Dell EMC
- Extreme Networks
- Huawei
- Ubiquiti (UniFi, EdgeSwitch)
- Netgear (Managed switches)
- Mikrotik
- And many more...

## Technical Details

### LLDP Protocol Information

- **Standard**: IEEE 802.1AB
- **Protocol Type**: Layer 2 (Data Link Layer)
- **Multicast MAC**: 01:80:C2:00:00:0E
- **EtherType**: 0x88CC
- **Update Interval**: Typically 30 seconds
- **TTL**: Usually 120 seconds

### Retrieved Information

The script extracts the following LLDP TLVs (Type-Length-Values):

1. **Chassis ID** - Switch MAC address
2. **System Name** - Switch hostname
3. **Port ID** - Switch port identifier
4. **System Description** - Switch model and software version
5. **Management Address** - Switch management IP
6. **Port VLAN ID** - Native VLAN on the port
7. **Time to Live** - How long the data is valid

## Limitations

- **Physical Connections Only**: LLDP typically works on physical Ethernet connections
- **Managed Switches Required**: LLDP must be supported and enabled on the switch
- **Windows 10+ Required**: Full LLDP support requires Windows 10/Server 2016 or later
- **Local Network Only**: Discovers directly connected switches, not upstream devices
- **Driver Dependent**: Some network adapters may not support LLDP

## Security Considerations

- LLDP broadcasts information about your network infrastructure
- This is normal for managed networks but consider disabling on untrusted networks
- The script requires no special firewall rules (LLDP is Layer 2)
- Running as Administrator is recommended but not strictly required for viewing data

## Contributing

Contributions are welcome! Please submit issues or pull requests.

## License

This project is provided as-is for network administration and troubleshooting purposes.

## Support

For issues, questions, or feature requests, please open an issue in the repository.

## Version History

- **v1.0** (2026-01-16)
  - Initial release
  - LLDP neighbor discovery
  - Multi-interface support
  - Automatic LLDP enablement
  - Comprehensive error handling and troubleshooting

## Additional Resources

- [IEEE 802.1AB LLDP Standard](https://standards.ieee.org/standard/802_1AB-2016.html)
- [Microsoft LLDP Documentation](https://docs.microsoft.com/en-us/powershell/module/netldp/)
- [PowerShell Network Adapter Cmdlets](https://docs.microsoft.com/en-us/powershell/module/netadapter/)

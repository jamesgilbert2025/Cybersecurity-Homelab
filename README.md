## Current Infrastructure

- **Hypervisors:** Three standalone Proxmox VE hosts
  - Dell OptiPlex 3060 (24GB RAM, 500GB HDD), main host
  - Two G6 hosts (16GB RAM and SSD each)
- **Networking:** Netgear GS108Tv3 managed switch, GL.iNet GL-MT300N-V2 travel router (repeater mode) providing WAN
- **Remote Access:** WireGuard tunnel from the travel router to an authorized external endpoint
- **Domain Controller:** Windows Server 2022 (Desktop Experience) for `khoo.local`
- **Client:** Windows 11 Pro, domain joined
- **SIEM:** Ubuntu Server running the Wazuh manager, indexer, and dashboard
- **Offensive Tooling:** Kali Linux on bare metal

## Completed Work

### Active Directory Domain
Installed Active Directory Domain Services on Windows Server 2022, promoted the server to a domain controller, configured the domain from scratch, and joined a Windows 11 client (resolving a DNS misconfiguration along the way).

### AD Joiner Automation
Wrote a PowerShell script that creates users from a CSV into department OUs, with a duplicate username check. See `AD Setup`.

### Wazuh SIEM Deployment
Deployed a full Wazuh stack on a dedicated Ubuntu Server VM and enrolled the domain controller as a monitored agent, resolving a chain of install and config failures. See [the deployment write-up](Wazuh/wazuh-siem-deployment.md).

### Wazuh Log Ingestion Troubleshooting
Fixed a Filebeat crash, DC clock skew, duplicate alerts, and a missing index template, then verified the pipeline with a failed login (Event ID 4771). See [the troubleshooting write-up](Wazuh/wazuh-log-ingestion-troubleshooting.md).

### Proxmox Host Migration
Moved the domain controller and Windows 11 VMs to a second host using `vzdump`, `scp`, and `qmrestore` to relieve a RAM bottleneck.

## In Progress

- **JML lifecycle:** adding Mover and Leaver processes to the Joiner automation
- **Attack simulation:** Atomic Red Team and password spraying against the domain, validating detection of failed logon events (4771, 4776, 4625) in Wazuh
- **Additional agent coverage:** enrolling the Windows 11 client

## Planned

- **Hybrid identity:** connecting `khoo.local` to Microsoft Entra ID to learn directory sync and SSO
- **VLAN segmentation** on the GS108Tv3
- **Vulnerability scanning** with OpenVAS or Nessus
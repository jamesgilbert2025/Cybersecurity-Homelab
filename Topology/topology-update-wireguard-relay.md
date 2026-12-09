# Topology Update: Three-Host Expansion and WireGuard Remote Access Relay

**Status:** Completed (remote client access path still being verified)
**Date:** December 2026
**Related write-ups:** `wazuh-siem-deployment.md`, `proxmox-host-migration.md`

---

## 1. Executive Objective

The lab outgrew a single Proxmox host and needed a way to be reached remotely. This update covers two changes:

1. **Compute expansion.** The lab went from one Proxmox host to three, plus a dedicated Kali machine, which removed the RAM ceiling that forced VMs to take turns running.
2. **Remote access.** The lab's internet uplink is a cellular hotspot, which sits behind carrier-grade NAT (CGNAT). Inbound connections can't reach the lab directly, so a standard "port forward to a VPN server" design was not possible. Remote access was solved with a WireGuard tunnel that dials **outbound** to an external relay.

---

## 2. Architecture Topology

### Hardware inventory

| Device | Role | Specs | Address |
| --- | --- | --- | --- |
| GL.iNet GL-MT300N-V2 (Mango) | Edge router, DHCP, WireGuard client | Repeater mode, hotspot as WAN | LAN gateway, 192.168.4.0/24 |
| Netgear GS108Tv3 | Lab switch | 8-port managed | N/A |
| Dell OptiPlex 3060 | Proxmox host 1 | 7.6 GB usable RAM, 6 threads | 192.168.4.x (DHCP reserved) |
| G6 (pve-g6) | Proxmox host 2 | 16 GB RAM | 192.168.4.106 |
| G6 (pve-g6-2) | Proxmox host 3 | 16 GB RAM | 192.168.4.22 |
| Toshiba Satellite | Dedicated Kali Linux (CLI) | Pentium B940, 4 GB RAM | DHCP |

### Workload placement

| Host | Workloads |
| --- | --- |
| OptiPlex 3060 | Ubuntu Server: Wazuh manager, indexer, dashboard (4 GB / 2 vCPU) |
| pve-g6 | Windows Server 2022 DC, `khoo.local` (VMID 200); Windows 11 Pro client (VMID 400) |
| pve-g6-2 | Online, no workloads assigned yet |
| Toshiba | Bare-metal Kali for attack and enumeration |

The three Proxmox hosts run **independently**, not as a cluster.

### Diagram

```mermaid
flowchart TB
    Remote["Remote device<br/>(away from lab)"]
    Relay["External OPNsense WireGuard endpoint<br/>(authorized relay)"]
    Hotspot["Cellular hotspot<br/>(CGNAT, no inbound)"]
    Mango["GL.iNet Mango<br/>WireGuard client<br/>192.168.4.0/24 gateway"]
    Switch["Netgear GS108Tv3"]

    subgraph Lab["Lab LAN 192.168.4.0/24"]
        Opti["OptiPlex 3060<br/>Wazuh (Ubuntu Server)"]
        G6["pve-g6 .106<br/>Win Server 2022 DC<br/>Win 11 client"]
        G62["pve-g6-2 .22<br/>unassigned"]
        Kali["Toshiba<br/>Kali Linux"]
    end

    Remote -. "remote session<br/>(path being verified)" .-> Relay
    Mango == "outbound WireGuard tunnel" ==> Hotspot
    Hotspot == "internet" ==> Relay
    Mango --- Switch
    Switch --- Opti
    Switch --- G6
    Switch --- G62
    Switch --- Kali
```

### Before vs. after

| Area | Before | After |
| --- | --- | --- |
| Compute | One OptiPlex, VMs shut down in rotation to fit RAM | Three hosts, DC and client moved off the OptiPlex |
| Kali | VM only | Dedicated bare-metal machine |
| Remote access | None | WireGuard tunnel through an external relay |

---

## 3. Operational Execution

### Why a relay was needed

CGNAT means the carrier shares one public IP across many subscribers. The lab has no publicly reachable address, so nothing on the internet can start a connection to it. Outbound connections still work, though. The fix is to have the lab connect **out** to a host that *is* publicly reachable, and keep that tunnel open.

### How the relay works

1. The Mango is configured as a WireGuard **client peer** of an external OPNsense WireGuard server (used with the owner's permission).
2. The Mango opens the tunnel outbound through the hotspot. Keepalive traffic holds the tunnel open so the relay can send traffic back down it.
3. The tunnel's AllowedIPs carry the **entire lab subnet (192.168.4.0/24)**, so the relay can route to every lab device, not just the Mango.
4. A remote device reaches the lab by connecting to the relay, which forwards traffic down the existing tunnel.

This is a **hub-and-spoke** design. The relay is the hub, and the lab is a spoke that never needs an inbound port.

### Prior migration work this builds on

- DC and Windows 11 client moved from the OptiPlex to pve-g6 using `vzdump`, `scp`, and `qmrestore` (see `proxmox-host-migration.md`).
- Lab LAN on 192.168.4.0/24 with DHCP reservations for hosts and VMs.

---

## 4. Log Analysis

Validation evidence to collect for this change:

| Check | Where | What it proves |
| --- | --- | --- |
| Latest handshake timestamp | Mango WireGuard status page | Tunnel is up and renewing |
| Transfer counters increasing | Mango WireGuard status page | Traffic is actually crossing the tunnel |
| Peer status | OPNsense WireGuard status (relay side) | Relay sees the lab as a connected peer |
| Remote session to a lab service | e.g. Proxmox GUI over the tunnel | End-to-end remote access works |

*Remote end-to-end access is still being verified and will be updated with screenshots.*

---

## 5. Hardening and Remediation

| Finding | Risk | Planned remediation |
| --- | --- | --- |
| Full /24 routed through the tunnel | Anything on the relay's network can reach every lab device, including the DC and the Kali box | Restrict on the relay side with firewall rules so only specific remote peers can reach specific lab hosts and ports |
| Trust between two networks | Lab attack tools could reach the relay's network if routes are not one-way | Confirm the lab cannot initiate traffic toward the relay's internal subnets |
| VPN authentication is key-only | A stolen device with its key is full access | Per-device keys, revoke unused peers, periodic key rotation |
| SSH config on lab VMs unverified | Password SSH may still be enabled | Audit each VM, move to key-only auth |
| Flat network | No segmentation between targets, attackers, and management | VLAN segmentation on the GS108Tv3 (planned) |

---

## 6. Next Steps

- [ ] Verify and document the remote client path end to end
- [ ] Scope relay firewall rules to least privilege
- [ ] Audit SSH on all lab VMs
- [ ] Assign a role to pve-g6-2
- [ ] VLAN segmentation (planned, design not final)

## Skills Demonstrated

WireGuard, CGNAT traversal, hub-and-spoke VPN design, Proxmox VE multi-host management, network documentation, threat-aware design review.

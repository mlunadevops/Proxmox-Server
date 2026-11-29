# TECHNICAL LOG & AUTOMATION ENGINEERING GUIDE

## Disabling the **Enterprise Repo*

**Miguelangel Luna**
---

## CONTENT:

[Comunity Scripts](https://community-scripts.org/scripts/post-pbs-install?id=post-pbs-install&category=Proxmox%20&%20Virtualization=)

## Use Case:

This script is a post-installation tool for Proxmox VE (a Debian-based virtualization hypervisor). Its purpose is to automate the initial configuration that is normally done manually after installing Proxmox, especially in homelab environments / without a paid subscription

## 1. IMPLEMENTATION:

This script provides options for managing Proxmox VE repositories, including disabling the **Enterprise Repo**, adding or correcting PVE sources, enabling the No-Subscription Repo, adding the test Repo, disabling the subscription nag, updating Proxmox VE, and rebooting the system.

**2.1)** Run the following command:

```text
bash -c "$(curl -fsSL https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/tools/pve/post-pve-install.sh)"
```

![PVE Post-Install](images/01PVEinstall.png)



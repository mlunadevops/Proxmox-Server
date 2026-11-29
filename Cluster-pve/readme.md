# TECHNICAL LOG & AUTOMATION ENGINEERING GUIDE

## Creating a Cluster in Proxmox Backup Server
## Automated ZFS Pool & PBS Datastore Creator
**Miguelangel Luna**
---

## CONTENT:

[Comunity Scripts](https://community-scripts.org/scripts/post-pbs-install?id=post-pbs-install&category=Proxmox%20&%20Virtualization=)

## 1. Introduction and Theoretical Framework:

**This scripts (prepare.sh)**: create a datastore and prepare the physical disk in **RAID 1** or alone if you want.

## Logic & Flow:

**Verification:** Checks the health of the pool and confirms registration within the PBS environment.

Script detects and displays the available physical disks in PBS, allows you to create a **RAID 1** in software with the disks you specify, and will create a **ZFS datastore** (the place where backups will be stored). The variables that the user must add are:

Script Overview (prepare.sh): Automated ZFS Pool & PBS Datastore Creator:

## 2. IMPLEMENTATION:

Creating a Cluster.

**2.1)** Escoge cualquier node y crea el cluster (elite01):

```text
pvecm create stecluster
```

**2.2)** Verifica el estado del cluster (elite01):

```text
pvecm status
```

![Cluster](images/01PVECluster.png)

**2.3)** En elite02 (consola / SSH), únelos al clúster apuntando a la IP de elite01:

```text
pvecm add 192.168.0.11
```
```text
pvecm add 192.168.0.11 -fingerprint '72:AB:8D:A1:62:E1:FA:E5:A0:D7:ED:F4:62:31:74:97:B7:09:56:FE:CC:C9:5F:F1:2D:FF:72:0A:C1:5C:91:F4'
```
![Cluster](images/02Add12.png)

**2.4)** En pvethinkpad (consola / SSH), únelos al clúster apuntando a la IP de elite01:

```text
pvecm add 192.168.0.11
```



![PVE Post-Install](images/01PVEC.png)


# TECHNICAL LOG & AUTOMATION ENGINEERING GUIDE

## Creating a Cluster in Proxmox Server
## Cluster
**Miguelangel Luna**
---

## CONTENT:

[Comunity Scripts](https://community-scripts.org/scripts/post-pbs-install?id=post-pbs-install&category=Proxmox%20&%20Virtualization=)

## 1. Introduction and Theoretical Framework:

**This scripts (prepare.sh)**: create a datastore and prepare the physical disk in **RAID 1** or alone if you want.

## TOPOLOGY

![Cluster](images/top.svg)

![Cluster](images/Topologiacluster.jpg)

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
```text
pvecm add 192.168.0.11 -fingerprint '72:AB:8D:A1:62:E1:FA:E5:A0:D7:ED:F4:62:31:74:97:B7:09:56:FE:CC:C9:5F:F1:2D:FF:72:0A:C1:5C:91:F4'
```

**2.5)** Añadir el Proxmox Backup Server (Conectar el Proxmox Backup Server (`192.168.0.10`) al clúster):

 Conectar el Proxmox Backup Server (192.168.0.10) al clústerAntes de empezar a crear VMs automatizadas y desplegar clústeres/servicios:En la interfaz web de PBS ([https://192.168.0.10:8007](https://192.168.0.10:8007)), confirma que tu datastore existe y copia el SHA-256 fingerprint del certificado.En la interfaz web de Proxmox ([https://192.168.0.11:8006](https://192.168.0.11:8006)), ve a Datacenter → Storage → Add → Proxmox Backup Server.   Completa ID (ej. pbs-backup), Server (192.168.0.10), usuario/contraseña del datastore, nombre del Datastore y el Fingerprint. Así todos los nodos del clúster podrán respaldar y restaurar desde ahí.


Antes de empezar a crear VMs automatizadas y desplegar clústeres/servicios:

1. En la interfaz web de PBS (`https://192.168.0.10:8007`), confirma que tu datastore existe y copia el **SHA-256 fingerprint** del certificado.
2. En la interfaz web de Proxmox (`https://192.168.0.11:8006`), ve a **Datacenter → Storage → Add → Proxmox Backup Server**. Completa **ID** (ej. `pbs-backup`), **Server** (`192.168.0.10`), usuario/contraseña del datastore, nombre del **Datastore** y el **Fingerprint**. Así todos los nodos del clúster podrán respaldar y restaurar desde ahí.

![Cluster](images/03Addpbs.png)

**2.6)** Reiniciar servicios del cluster.

```text
systemctl restart corosync
systemctl restart pve-cluster
```

**2.6)** Visualizar estatus del cluster.

```text
pvesh get /cluster/status
```

![Cluster Status](images/04PVEclusterstatus.png)


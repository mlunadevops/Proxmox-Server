# TECHNICAL LOG & AUTOMATION ENGINEERING GUIDE

## Aprovsionamiento automatizado de Infraestructura
## Cluster
**Miguelangel Luna**
---

## CONTENT:

[Comunity Scripts](https://community-scripts.org/scripts/post-pbs-install?id=post-pbs-install&category=Proxmox%20&%20Virtualization=)

## 1. Introduction and Theoretical Framework:

Lo que vas a hacer a partir de este punto se conoce principalmente como Infrastructure as Code (IaC) o aprovisionamiento automatizado de infraestructura, combinando la creación de una imagen base / plantilla dorada (golden image o base template) con Cloud-Init.

En términos prácticos, el flujo de trabajo tiene estas etapas con nombre propio:

**1)** Preparación de plantilla base (Golden Image con Cloud-Init): crear una máquina virtual base lista para clonarse e inyectar red, usuarios y llaves SSH al arrancar.

**2)** Aprovisionamiento declarativo (Terraform / OpenTofu): crear, modificar y destruir máquinas virtuales y recursos en Proxmox a partir de código declarativo.

**3)** Gestión de configuración (Ansible): configurar los sistemas operativos, paquetes, seguridad y servicios (como Docker o K3s) de forma repetible e idempotente.

**4)** Orquestación de infraestructura: coordinar todo el ciclo de vida de los nodos y cargas de trabajo desde una definición reproducible.

## TOPOLOGY

![Cluster](images/top.svg)

## 2. IMPLEMENTATION:

Creating a Cluster.

**2.1)** En cualquier nodo crea la plantilla base **Cloud-Init** (para Terraform / OpenTofu):

```text
wget https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
qm create 9000 --name "ubuntu-2404-template" --memory 2048 --cores 2 --cpu x86-64-v2 --net0 virtio,bridge=vmbr0
qm importdisk 9000 noble-server-cloudimg-amd64.img local-lvm
qm set 9000 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9000-disk-0
qm set 9000 --ide2 local-lvm:cloudinit
qm set 9000 --boot c --bootdisk scsi0
qm set 9000 --serial0 socket --vga serial0
qm set 9000 --agent enabled=1
qm template 9000
```

**2.2)** Crear el API Token en Proxmox para orquestación:

En Proxmox ve a **Datacenter → Permissions**:

1. Crea un usuario (ej. `terraform@pve` en **Users**).

![Usuario IaC](images/05Usuarioiac.png)

2. En **API Tokens → Add**, crea un token (ej. `iac`) y guarda el **Token ID** y el **Secret**.

![Usuario IaC](images/05Apitokenservicio.png)

![API Token Permission](images/06Apitokenservicio.png)

3. Asigna los permisos necesarios (rol como `PVEVMAdmin` o permisos sobre VMs, datastore y red según el proveedor que uses) para que Terraform/OpenTofu pueda clonar, arrancar, ajustar y destruir VMs.

![User Permission](images/07Userpermission.png)

![User Permission1](images/08Userpermission.png)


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

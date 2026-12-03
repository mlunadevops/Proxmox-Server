# TECHNICAL LOG & AUTOMATION ENGINEERING GUIDE

## Aprovisionamiento automatizado de Infraestructura
## Cluster
**Miguelangel Luna**
---

## CONTENT:

[Comunity Scripts](https://community-scripts.org/scripts/post-pbs-install?id=post-pbs-install&category=Proxmox%20&%20Virtualization=)

## 1. Introduction and Theoretical Framework:

Implementar **Infrastructure as Code (IaC)** o aprovisionamiento automatizado de infraestructura, combinando la creación de una imagen base / plantilla dorada (golden image o base template) con Cloud-Init.

En términos prácticos, el flujo de trabajo tiene estas etapas con nombre propio:

**1) Preparación de plantilla base (Golden Image con Cloud-Init):** crear una VM base lista para clonarse e inyectar red, usuarios y llaves SSH al arrancar.

**2) Aprovisionamiento declarativo (Terraform / OpenTofu):**  crear, modificar y destruir VM y recursos en Proxmox a partir de código declarativo.

**3) Gestión de configuración (Ansible):** configurar los sistemas operativos, paquetes, seguridad y servicios (como Docker o K3s) de forma repetible e idempotente.

**4)  Orquestación de infraestructura:** coordinar todo el ciclo de vida de los nodos y cargas de trabajo desde una definición reproducible.

**¿Qué es `cloud-init`?**

**`cloud-init`** es una herramienta de inicialización de código abierto que se utiliza para personalizar y configurar automáticamente instancias de máquinas virtuales Linux cuando se inician por primera vez.


## 2 TOPOLOGY

![Cluster](images/top.svg)

## 3. IMPLEMENTATION:

**3.1) Preparación de plantilla base (Golden Image con Cloud-Init):** En cualquier nodo crea la plantilla base **Cloud-Init** (para Terraform / OpenTofu):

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

**3.2)Crear el API Token en Proxmox para orquestación:** 

En Proxmox ve a **Datacenter → Permissions**:

**3.2.1) Crea un usuario (ej. `terraform@pve` en Users).**

![Usuario IaC](images/05Usuarioiac.png)

**3.2.2)  En **API Tokens → Add**, crea un token asociado al usuario (ej. terraform@pve `iac`) y guarda el **Token ID** y el **Secret**.**

![Usuario IaC](images/05Apitokenservicio.png)

![API Token Permission](images/06Apitokenservicio.png)

Claves API generadas:

```text
terraform@pve!IAC
1bdcd7b3-a86c-4b2e-92ad-8ffc6000f548
```

**3.2.2)Probar las claves generadas:**

```text
  curl -k -s -w "\nHTTP_CODE: %{http_code}\n" \
  -H 'Authorization: PVEAPIToken=terraform@pve!IAC=1bdcd7b3-a86c-4b2e-92ad-8ffc6000f548' \
  'https://192.168.0.11:8006/api2/json/version'
```

![Verificacion de credenciales](images/12verificacioncredenciales.png)


**3.2.3). Asigna los permisos (rol como `PVEVMAdmin` o permisos sobre VMs, datastore y red para que Terraform) pueda clonar, arrancar, ajustar y destruir VMs.**

La forma directa es asignar el rol **`PVEVMAdmin`** (o rol equivalente con privilegios de VM, disco y red) sobre la ruta `/`:

**3.2.4)** Ve a **Datacenter → Permissions → Add → User Permission** (o **API Token Permission**).

  ![User Permission](images/07Userpermission.png)

**3.2.5)** Selecciona **Path:** `/` para aplicar el permiso a todo el datacenter (o permisos por separado en `/vms`, `/storage` y `/sdn` o `/nodes/<nodo>`).

  ![User Permission](images/08Userpermission.png)

**3.2.6)** Elige el usuario **`terraform@pve`** (o el token **`terraform@pve!iac`**) y selecciona el rol **`PVEVMAdmin`**, clic en **Add**.

![User Permission2](images/09Userpermission.png)


**3.2.7)** Dar permisos al API Token  el permiso a todo el datacenter (o permisos por separado en `/vms`, `/storage` y `/sdn` o `/nodes/<nodo>`).

En Datacenter → Permissions, vuelve a hacer clic en Add y selecciona API Token Permission

![Permisos al Token](images/13Asingarpermisostoken.png)


## 4. IMPLEMENTATION:

**4.1**) Crear Keygen:

```text
ssh-keygen -t ed25519 -C "steclustercontrol"
```

![User Permission2](images/01creacionkeygen.png)

**4.2**) Instala OpenTofu y Ansible:En Ubuntu / WSL2.Instala las dependencias básicas y luego OpenTofu y Ansible en tu estación de control:

Instalar Ansible:

```text
sudo apt update && sudo apt install -y curl gnupg software-properties-common ansible
```

![Opentofuinstall](images/10opentofu.png)

Instalar opentofu:

```text
# Instalar OpenTofu desde su repositorio oficial
curl --proto '=https' --tlsv1.2 -fsSL https://get.opentofu.org/install-opentofu.sh -o install-opentofu.sh
chmod +x install-opentofu.sh
./install-opentofu.sh --install-method deb
rm install-opentofu.sh
```
![Opentofuinstall](images/11opentofu.png)

Verificar la instalacion:

```text
tofu version
ansible --version
ls -la ~/.ssh/id_ed25519.pub
```
![Opentofuinstall](images/12verificaropentofu.png)

Inicializar Opentofu:

```text
mkdir -p ~/lab-tofu && cd ~/lab-tofu
nano main.tf
```

Configurar el archivo **main.tf** con el siguiente contenido, estas son las claves del API:

```text
terraform@pve!IAC
1bdcd7b3-a86c-4b2e-92ad-8ffc6000f548
```
El contenido del **main.tf** hace lo siguiente:

1) Clona la plantilla 9000 dos (2) veces.

2) Asigna a cada clon su nombre, node, VM ID, CPU, RAM, IP y usuario SSH.

3) Arranca las VMs (por defecto) y **cloud-init** configura red y usuario.

4) Guarda todo en **terraform.tfstate**.

Si luego añades una tercera entrada al mapa vms y vuelves a aplicar, solo se creará esa VM; las otras dos no se tocan

```text
terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.66"
    }
  }
}

provider "proxmox" {
  endpoint  = "https://192.168.0.11:8006/"
  api_token = "terraform@pve!IAC=1bdcd7b3-a86c-4b2e-92ad-8ffc6000f548"
  insecure  = true
}

variable "vms" {
  default = {
    "lab-vm-01" = { node = "elite01", vm_id = 301, ip = "192.168.0.201/24" }
    "lab-vm-02" = { node = "elite02", vm_id = 302, ip = "192.168.0.202/24" }
  }
}

resource "proxmox_virtual_environment_vm" "test_vms" {
  for_each  = var.vms
  name      = each.key
  node_name = each.value.node
  vm_id     = each.value.vm_id

  clone {
    node_name = "elite01"
    vm_id     = 9000
  }

  cpu {
    cores = 2
    type  = "x86-64-v2"
  }

  memory {
    dedicated = 2048
  }

  initialization {
    ip_config {
      ipv4 {
        address = each.value.ip
        gateway = "192.168.0.1"
      }
    }
    user_account {
      username = "ubuntu"
      keys     = [file("~/.ssh/id_ed25519.pub")]
    }
  }
}
```



```text
tofu init
tofu plan
tofu apply -auto-approve
```


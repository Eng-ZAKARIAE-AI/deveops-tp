
### Correspondances des concepts AWS → Azure

* **Région** : `eu-north-1` → `francecentral` ou `swedencentral` (vérifiez celles autorisées par votre abonnement Azure for Students / gratuit).
* **Réseau** : `VPC` → `Virtual Network (VNet)` ; `Subnet` → `Subnet` ; `Security Group` → `Network Security Group (NSG)`.
* **IP Publique** : Attribuée automatiquement sur AWS via le subnet, elle doit être créée explicitement (`azurerm_public_ip`) et liée à une carte réseau (`azurerm_network_interface`) sur Azure.
* **Calcul** : `EC2 (t3.micro)` → `Linux Virtual Machine (Standard_B1s)` ; `User Data` → `Custom Data` (`custom_data` encodé en base64).

---

## Exercice 2 (Version Azure) : Provisionnement d’une VM Azure et déploiement Docker

**Objectif :** Créer une VM Linux sur Azure avec Terraform, installer Docker au premier démarrage via Cloud-init et déployer l’image `alielhabchi/tp8-terraform-demo:v1` (port 5000).

---

### 1. Préparer l’environnement Azure

1. Installer **Azure CLI** (`az`) sur votre ordinateur : [https://learn.microsoft.com/fr-fr/cli/azure/install-azure-cli](https://learn.microsoft.com/fr-fr/cli/azure/install-azure-cli)
2. Ouvrir un terminal, se connecter et vérifier l'abonnement actif :

```bash
az login
az account show --output table

```

*(Si vous avez plusieurs abonnements, sélectionnez le bon avec `az account set --subscription "<ID_OU_NOM>"`).*

---

### 2. Créer le projet Terraform et la clé SSH

Dans votre dossier de travail, créer un nouveau répertoire :

```bash
mkdir tp-terraform-azure
cd tp-terraform-azure

```

Générer la paire de clés SSH (Azure exige une clé **RSA** ou **Ed25519** ; RSA 4096 bits est compatible avec toutes les régions Azure) :

```bash
ssh-keygen -t rsa -b 4096 -f tp-azure-key

```

Récupérer votre IPv4 publique :

```bash
curl -4 https://ifconfig.me

```

Créer les fichiers : `main.tf`, `variables.tf`, `terraform.tfvars`, `outputs.tf`, `user-data.sh` et `.gitignore`.

**`.gitignore`**

```gitignore
.terraform/
*.tfstate
*.tfstate.*
*.tfplan
*.tfvars
tp-azure-key
*.pem

```

**`variables.tf`**

```hcl
variable "location" {
  type    = string
  default = "francecentral"
}

variable "vm_size" {
  type    = string
  default = "Standard_B1s"
}

variable "ssh_cidr" {
  type = string
}

```

**`terraform.tfvars`** *(remplacer l'IP par la vôtre)*

```hcl
location = "francecentral"
vm_size  = "Standard_B1s"
ssh_cidr = "203.0.113.10/32"

```

---

### 3. Définir le provider et le Resource Group (`main.tf`)

Sur Azure, toute ressource doit appartenir à un **Resource Group** (conteneur logique). Ajouter dans `main.tf` :

```hcl
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "main" {
  name     = "rg-tp-terraform-docker"
  location = var.location
}

```

---

### 4. Créer le réseau et le pare-feu (`main.tf`)

Ajouter à la suite dans `main.tf` le réseau virtuel (VNet), le sous-réseau (Subnet), l'adresse IP publique, le pare-feu (NSG) et la carte réseau (NIC) :

```hcl
resource "azurerm_virtual_network" "main" {
  name                = "tp-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_subnet" "public" {
  name                 = "tp-subnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_public_ip" "web" {
  name                = "tp-public-ip"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_security_group" "web" {
  name                = "tp-web-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowSSH"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.ssh_cidr
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowHTTP"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface" "web" {
  name                = "tp-nic"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.public.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.web.id
  }
}

resource "azurerm_network_interface_security_group_association" "web" {
  network_interface_id      = azurerm_network_interface.web.id
  network_security_group_id = azurerm_network_security_group.web.id
}

```

---

### 5. Créer la machine virtuelle Linux (`main.tf`)

Ajouter à la fin de `main.tf` la VM Ubuntu 22.04 LTS. Notez que sur Azure, le script de démarrage s'appelle `custom_data` et doit être encodé en **Base64** (`filebase64`).

```hcl
resource "azurerm_linux_virtual_machine" "web" {
  name                = "tp-docker-vm"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = var.vm_size
  admin_username      = "azureuser"

  network_interface_ids = [
    azurerm_network_interface.web.id,
  ]

  admin_ssh_key {
    username   = "azureuser"
    public_key = file("${path.module}/tp-azure-key.pub")
  }

  custom_data = filebase64("${path.module}/user-data.sh")

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 30
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }
}

```

*(Note : Dans `azurerm_linux_virtual_machine`, une modification de `custom_data` déclenche automatiquement le remplacement de la VM par défaut, comme `user_data_replace_on_change = true` sur AWS).*

---

### 6. Script Cloud-init (`user-data.sh`)

Puisque la VM est sous Ubuntu (et non Amazon Linux), on utilise `apt-get` au lieu de `dnf`. Enregistrer en **LF** :

```bash
#!/bin/bash
set -e

apt-get update -y
apt-get install -y docker.io
systemctl enable --now docker

```

---

### 7. Définir les outputs (`outputs.tf`)

```hcl
output "vm_id" {
  value = azurerm_linux_virtual_machine.web.id
}

output "public_ip" {
  value = azurerm_public_ip.web.ip_address
}

output "application_url" {
  value = "http://${azurerm_public_ip.web.ip_address}"
}

output "ssh_command" {
  value = "ssh -i tp-azure-key azureuser@${azurerm_public_ip.web.ip_address}"
}

```

---

### 8. Provisionner et tester (Étapes 9 à 11 du TP)

1. **Déployer l'infrastructure :**

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply

```

2. **Se connecter en SSH :**

```bash
terraform output -raw ssh_command
# Copier et exécuter la commande affichée (ssh -i tp-azure-key azureuser@IP_PUBLIQUE)

```

3. **Vérifier Cloud-init et Docker sur la VM :**

```bash
sudo cloud-init status --wait
docker --version
sudo systemctl is-active docker

```

4. **Lancer le conteneur manuellement :**

```bash
sudo docker pull alielhabchi/tp8-terraform-demo:v1
sudo docker run -d \
  --name web-app \
  --restart unless-stopped \
  -p 80:5000 \
  alielhabchi/tp8-terraform-demo:v1

sudo docker ps
curl http://localhost
exit

```

5. Ouvrir l'URL donnée par `terraform output -raw application_url` dans votre navigateur.

---

### 9. Automatiser le déploiement (Étape 12 du TP)

Remplacer le contenu de **`user-data.sh`** par :

```bash
#!/bin/bash
set -e

apt-get update -y
apt-get install -y docker.io
systemctl enable --now docker

docker pull alielhabchi/tp8-terraform-demo:v1

docker run -d \
  --name web-app \
  --restart unless-stopped \
  -p 80:5000 \
  alielhabchi/tp8-terraform-demo:v1

```

Exécuter `terraform plan` (constater le remplacement `-/+` de `azurerm_linux_virtual_machine.web`), puis `terraform apply` et tester l'URL dans le navigateur après quelques minutes.

---

### 10. Modifier et supprimer l’infrastructure (Étape 13 du TP)

1. Dans `terraform.tfvars`, changer temporairement `Standard_B1s` par `Standard_B2s` et lancer `terraform plan` pour observer la mise à jour sur place (`~`). Remettre `Standard_B1s`.
2. Détruire toutes les ressources créées (le Resource Group et tout son contenu) :

```bash
terraform destroy
terraform state list
az logout

```

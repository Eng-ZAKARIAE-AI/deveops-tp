# TP7 - Kubernetes

## Installation

### Installation via Chocolatey (PowerShell)

```powershell
choco install minikube -y
minikube version
```

Ou installer depuis la documentation officielle :  
[Télécharger Minikube (Windows x86-64)](https://minikube.sigs.k8s.io/docs/start/?arch=%2Fwindows%2Fx86-64%2Fstable%2F.exe+download)

---

## Exercise 1

### 1. Démarrage et vérification du cluster

* Démarrer un cluster minikube en utilisant Docker comme driver :
  ```bash
  minikube start --driver=docker --cpus=2 --memory=4096
  ```

* Vérifier que le cluster est accessible :
  ```bash
  kubectl cluster-info
  kubectl get nodes
  ```
  > Le node principal doit apparaître avec le statut `Ready`.

* Vérifier les pods systèmes par défaut :
  ```bash
  kubectl get pods -A
  ```
  > Les pods dans les namespaces `kube-system` et `kube-public` doivent être en statut `Running` ou `Completed`.

---

### 2. Création d’un namespace de travail

* Créer un fichier `namespace-mlops-dev.yaml` :
  ```yaml
  apiVersion: v1
  kind: Namespace
  metadata:
    name: mlops-dev
  ```

* Appliquer le fichier :
  ```bash
  kubectl apply -f namespace-mlops-dev.yaml
  ```

* Vérifier la création :
  ```bash
  kubectl get namespaces
  ```

---

### 3. Déploiement d'un Pod Nginx

* Créer un fichier `pod-nginx.yaml` :
  ```yaml
  apiVersion: v1
  kind: Pod
  metadata:
    name: pod-nginx
    labels:
      app: nginx-demo
  spec:
    containers:
      - name: nginx
        image: nginx:1.27
        ports:
          - containerPort: 80
  ```

* Appliquer le Pod dans le namespace `mlops-dev` :
  ```bash
  kubectl apply -f pod-nginx.yaml -n mlops-dev
  ```

* Vérifier l’état du Pod :
  ```bash
  kubectl get pods -n mlops-dev
  kubectl get pods -n mlops-dev -o wide
  ```

* Si le Pod n’est pas `Running`, inspecter les détails :
  ```bash
  kubectl describe pod pod-nginx -n mlops-dev
  ```

---

### 4. Création et gestion d'un Deployment

* Créer un fichier de déploiement `deployment-nginx.yaml` :
  ```yaml
  apiVersion: apps/v1
  kind: Deployment
  metadata:
    name: deploy-nginx
  spec:
    replicas: 3
    selector:
      matchLabels:
        app: nginx-demo
    template:
      metadata:
        labels:
          app: nginx-demo
      spec:
        containers:
          - name: nginx
            image: nginx:1.27
            ports:
              - containerPort: 80
  ```

* Appliquer le déploiement :
  ```bash
  kubectl apply -f deployment-nginx.yaml -n mlops-dev
  ```

* Vérifier que le déploiement se passe bien :
  ```bash
  kubectl get deployments -n mlops-dev
  kubectl get pods -n mlops-dev -o wide
  ```

* Supprimer un pod :
  ```bash
  kubectl delete pod <nom-d-un-pod> -n mlops-dev
  ```

* Vérifier que le pod est recréé automatiquement :
  ```bash
  kubectl get pods -n mlops-dev
  ```
# nimbus-cm

A static website deployed to Azure Kubernetes Service (AKS), with the infrastructure in Terraform, deployment through GitHub Actions, and monitoring with Prometheus and Grafana.

The site itself is simple. The project is about what surrounds it: provisioning a cluster, releasing to it without stored credentials, and finding out when the service loses redundancy.

## Architecture

```
Push to main (nimbus-site/, k8s/ or the workflow file)
      │
      ▼
GitHub Actions
      ├── Build image, tagged with the commit SHA
      ├── Sign in to Azure with OIDC
      ├── Push image ─────────────────► Azure Container Registry
      └── Apply manifests, wait for rollout          │
                │                                    │ pull (AcrPull)
                ▼                                    ▼
          AKS cluster (nimbus-aks)
                ├── default namespace
                │     └── nimbus-site: 2 replicas behind a LoadBalancer
                └── monitoring namespace
                      └── kube-prometheus-stack: Prometheus, Grafana, alert rules
```

## What it deploys

| Area                                 | Resources                                                                                                     |
| ------------------------------------ | ------------------------------------------------------------------------------------------------------------- |
| **Infrastructure** (`nimbus-infra/`) | Resource group, AKS, Azure Container Registry, Key Vault, storage account for Terraform state                 |
| **Application** (`k8s/`)             | Deployment with two replicas, rolling updates, health probes and resource limits; public LoadBalancer service |
| **Monitoring** (`monitoring/`)       | `kube-prometheus-stack` Helm chart and a custom Prometheus alert                                              |

Key Vault is provisioned but the site does not use it yet.

## Design decisions

**No stored Azure credentials.** GitHub Actions signs in with OIDC. AKS pulls images using its kubelet identity, which has `AcrPull` on the registry, and the registry's admin account is disabled.

**Images tagged with the commit SHA.** Each running image can be traced to the commit that built it.

**The pipeline waits for the rollout.** `kubectl rollout status` fails the run if the new pods are not ready within 180 seconds. A concurrency group stops two deployments running at once.

**Dashboards stay internal.** Grafana and Prometheus have no public endpoint. They are reached with `kubectl port-forward`.

**Control plane scraping turned off.** AKS manages etcd, the scheduler and the controller manager, so Prometheus cannot reach them. Leaving those targets on would raise false alerts.

**Pinned versions.** The Helm chart and the `azurerm` provider are both pinned to exact versions.

## Monitoring

The custom alert, `NimbusSiteBelowMinReplicas`, fires when fewer than two replicas have been available for two minutes. The delay stops a brief pod restart from raising an alert.

The rule carries the label `release: kps` because the chart's Prometheus only loads rules with that label.

No notification route is configured yet, so alerts are only visible in Prometheus and Alertmanager.

## Running it

### Prerequisites

- An Azure subscription where you can create resources and role assignments (Owner, or Contributor plus User Access Administrator)
- Terraform 1.5 or later, Azure CLI, `kubectl` and Helm

The names of the registry, Key Vault and storage account must be unique across Azure. Change them if you are deploying your own copy.

### 1. Provision the infrastructure

Terraform stores its state in a storage account that this same configuration creates, so the first apply has to use local state. Comment out the contents of `nimbus-infra/backend.tf`, then:

```bash
cd nimbus-infra
az login
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
terraform init
terraform apply
```

Restore `backend.tf` and move the state into Azure:

```bash
terraform init -migrate-state
```

### 2. Configure GitHub Actions

Terraform does not create the pipeline's identity. Create an Entra ID application with a federated credential for this repository's `main` branch, and give it:

- `AcrPush` on the container registry
- `Azure Kubernetes Service Cluster User Role` on the AKS cluster

Then add these repository **variables**:

| Variable                | Value                       |
| ----------------------- | --------------------------- |
| `AZURE_CLIENT_ID`       | The application's client ID |
| `AZURE_TENANT_ID`       | Your tenant ID              |
| `AZURE_SUBSCRIPTION_ID` | Your subscription ID        |
| `ACR_NAME`              | `nimbusacr21`               |
| `AKS_RESOURCE_GROUP`    | `nimbus-rg`                 |
| `AKS_CLUSTER`           | `nimbus-aks`                |

### 3. Deploy the site

Push a change to `nimbus-site/` or `k8s/`, or run the workflow manually. Then find the public IP address:

```bash
az aks get-credentials -g nimbus-rg -n nimbus-aks
kubectl get service nimbus-site
```

### 4. Install monitoring

From the repository root:

```bash
bash monitoring/monitoring-setup.sh
kubectl apply -f monitoring/nimbus-site-alerts.yaml
```

Run them in this order, because the chart installs the `PrometheusRule` resource type that the alert needs. The script prints the Grafana password and the port-forward commands.

### 5. Test the alert

```bash
kubectl scale deployment nimbus-site --replicas=1
```

After about two minutes, `NimbusSiteBelowMinReplicas` should be firing at `http://localhost:9090/alerts`. Restore the second replica:

```bash
kubectl scale deployment nimbus-site --replicas=2
```

### Tear down

The state is held in a storage account that `terraform destroy` removes, so move it back to local first. Comment out the contents of `backend.tf` again, then:

```bash
cd nimbus-infra
terraform init -migrate-state
terraform destroy
```

## Known limitations

- **One node by default.** Both replicas run on the same node, so they protect against a pod failure but not a node failure.
- **No alert notifications.** Alertmanager needs a receiver, such as email or Teams.
- **HTTP only.** The site has no TLS or ingress controller.
- **No image scanning.** The pipeline does not check for vulnerabilities before pushing.
- **State shares a lifecycle with the infrastructure.** A separate bootstrap configuration for the storage account would remove the extra steps above.
- **The contact form is a placeholder.** It shows a message but sends nothing.

## Repository structure

```
nimbus-cm/
├── .github/workflows/build.yml     # build, push and deploy
├── k8s/                            # deployment and service
├── monitoring/                     # Helm install script and alert rule
├── nimbus-infra/                   # Terraform
└── nimbus-site/                    # static site, Dockerfile, nginx config
```

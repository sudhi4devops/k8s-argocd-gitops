# Kubernetes GitOps with Argo CD (app-of-apps + Kustomize)

![validate](https://github.com/sudhi4devops/k8s-argocd-gitops/actions/workflows/validate.yml/badge.svg)
![live-deploy](https://github.com/sudhi4devops/k8s-argocd-gitops/actions/workflows/live-deploy.yml/badge.svg)
![Argo CD](https://img.shields.io/badge/Argo%20CD-app--of--apps-EF7B4D?logo=argo)
![Kustomize](https://img.shields.io/badge/Kustomize-overlays-326CE5?logo=kubernetes)

The **desired state** of an AKS cluster, managed by Argo CD. The cluster itself is created by
[aks-terraform-gitops](https://github.com/sudhi4devops/aks-terraform-gitops), which installs Argo CD and points
a root application at `argocd/apps/<env>`. From then on, **every change to the cluster is a pull request here**.

## How it fits together

```mermaid
flowchart LR
  DEV[Developer PR] -->|validate + rendered diff| MAIN[(main branch)]
  CI[python-microservice-cicd<br/>builds image] -->|bumps image tag in dev overlay| MAIN
  MAIN --> ROOT[root app<br/>argocd/apps/env]
  ROOT --> P[projects]
  ROOT --> PLAT[platform add-ons<br/>ingress-nginx · cert-manager · kube-prometheus-stack]
  ROOT --> APP[orders-api-env<br/>Kustomize overlay]
  APP --> K8S[(AKS cluster)]
  PLAT --> K8S
```

## Live deployment

Every push (and every Monday) [`live-deploy`](.github/workflows/live-deploy.yml) **really deploys this
repository**: it creates a 3-node Kubernetes cluster (kind) on the runner, adds what a cloud cluster provides
(MetalLB load balancer, metrics-server), installs Argo CD and points the same root app-of-apps at
`argocd/apps/dev` that Terraform installs on AKS. It then verifies:

| Check | Result |
|---|---|
| All Argo CD applications (root, projects, ingress-nginx, cert-manager, kube-prometheus-stack, orders-api) | **Synced + Healthy** |
| orders-api smoke test: `/health`, `/version`, create an order | **passes** |
| Self-healing: the orders-api Deployment is deleted by hand | **Argo CD restores it from Git in ~8 s** |

📄 **Latest evidence:** [run summary](https://github.com/sudhi4devops/k8s-argocd-gitops/actions/runs/48009929656) (applications, smoke test, self-heal, namespace, nodes) and
the `live-deploy-evidence` artifact.

## Repository layout

```
apps/orders-api/
├── base/                 # Deployment, Service, HPA, PDB, NetworkPolicy, Ingress, ServiceAccount, ResourceQuota, LimitRange
└── overlays/{dev,staging,prod}/   # replicas, resources, quota size, image tag, hostnames, log level
argocd/
├── projects/             # AppProjects: RBAC, allowed repos/namespaces, prod sync window
└── apps/{dev,staging,prod}/       # Applications loaded by the root app
scripts/
├── validate.sh           # kustomize build + kubeconform (incl. Argo CD CRD schemas)
└── promote.sh            # promote an image tag between environments
```

## Practices demonstrated

| Practice | Where |
|---|---|
| **App-of-apps** pattern with **sync waves** (projects → add-ons → apps) | `argocd/apps/*` |
| **Automated sync, self-heal, prune**; prod keeps `prune: false` for safety | `orders-api.yaml` |
| **AppProject guardrails**: allowed repos, namespaces, RBAC roles, prod **sync window** | `argocd/projects/` |
| Hardened workloads: non-root, read-only root FS, dropped capabilities, seccomp, **restricted Pod Security** | `base/deployment.yaml`, `base/namespace.yaml` |
| **Zero-downtime** rollouts (`maxUnavailable: 0`), readiness/liveness probes, **PDB**, zone spread | `base/` |
| **HPA** autoscaling, tuned per environment | `base/hpa.yaml` + overlays |
| **Default-deny NetworkPolicies** with explicit allows | `base/networkpolicy.yaml` |
| **ResourceQuota + LimitRange** per namespace (dev 1 CPU / 1Gi, staging 2 / 2Gi, prod 4 / 4Gi requested), defaults for containers without resources | `base/resourcequota.yaml`, `base/limitrange.yaml` + overlays |
| **Workload Identity** service account (no secrets in pods) | `base/serviceaccount.yaml` |
| Environment **promotion** as a Git change | `scripts/promote.sh` |
| Shift-left validation and **rendered diffs** on every PR | `.github/workflows/validate.yml` |

## Promotion flow

```bash
# dev is updated automatically by the app's CI pipeline
./scripts/promote.sh dev staging     # open a PR, review the rendered diff, merge
./scripts/promote.sh staging prod    # syncs in the prod maintenance window (or sync manually)
```

## Validate locally

```bash
./scripts/validate.sh
```

## License

MIT

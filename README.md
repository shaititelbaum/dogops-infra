# 🐾 DogOps - Cloud Infrastructure (IaC)

![Terraform](https://img.shields.io/badge/Terraform-1.5+-purple) ![AWS](https://img.shields.io/badge/AWS-EKS-orange) ![Security](https://img.shields.io/badge/Checkov-Secured-brightgreen) ![IaC](https://img.shields.io/badge/Infrastructure-as--Code-blue)

Welcome to the **DogOps Infrastructure** repository. This repository defines the entire AWS cloud footprint for the DogOps ecosystem using highly modular, DRY, and secure **Terraform**.

> **Live Interactive Demo (FinOps `$0/mo`):** Instead of idling EKS/RDS/NAT 24/7, explore the interactive DogOps sandbox live at **[`https://dogops.co`](https://dogops.co)** (powered by [`dogops-live-demo`](https://github.com/shaititelbaum/dogops-live-demo) on GitHub Pages + Cloudflare WAF + AWS Lambda/DynamoDB 7-day TTL) or view the full portfolio at **[`https://shai.services`](https://shai.services)**.

---

## 🏗 AWS Cloud Architecture

This repository provisions an enterprise-grade, production-ready AWS environment from the ground up, supporting two distinct deployment paradigms:

### 🏢 Architectural Paradigms

**1. Hard Isolation (The `staging` and `prod` folders)**
* Builds a complete, isolated AWS footprint for each environment (Separate VPC, EKS, RDS, S3).
* **Pros:** Ultimate security and blast-radius protection. The enterprise gold standard.
* **Cons:** Higher AWS costs due to duplicated infrastructure.

**2. Multi-Tenant Shared Cloud (The `multi-tenant` folder)**
* Builds exactly 1 VPC and 1 EKS cluster, but dynamically provisions 3 sets of isolated databases, S3 buckets, and IRSA IAM Roles (using Terraform `for_each` loops) securely attached to the shared cluster.
* **Pros:** Massive cost savings while maintaining zero-trust data separation via namespace-scoped IRSA policies.
* **Cons:** Shared compute layer means a severe failure could impact all environments simultaneously.

### 🌐 Networking (`vpc.tf` & `domain.tf` & `ingress.tf`)
* **Custom VPC**: Provisions public and private subnets, NAT Gateways, and Internet Gateways across multiple Availability Zones for high availability.
* **DNS & SSL**: Integrates with **Route53** for domain management and **AWS Certificate Manager (ACM)** for auto-renewing SSL certificates.
* **Ingress**: Configures the **AWS Load Balancer Controller** and NGINX Ingress to expose the cluster to the web securely.

### 💻 Compute (`eks.tf` & `iam.tf`)
* **Amazon EKS**: Deploys a managed Kubernetes cluster acting as the backbone of the DogOps microservices.
* **IRSA (IAM Roles for Service Accounts)**: Implements strict principle-of-least-privilege security. Pods do not use node roles; they use OIDC federated IAM roles tightly scoped to their specific namespace and ServiceAccount (e.g., granting the `app` pod access only to the DogOps S3 bucket).

### 🗄️ Stateful Services (`rds.tf` & `s3.tf`)
* **Amazon RDS**: Provisions a highly available PostgreSQL database for robust, persistent storage of users, dog profiles, and behavioral data.
* **Smart Database Toggle**: Integrates seamlessly with the GitOps application via a `postgres.enabled` helm toggle. Set to `true` to deploy a cost-saving local Postgres pod, or `false` to automatically route microservices to this robust AWS RDS instance.
* **Amazon S3**: Provisions a dedicated S3 bucket (`devops-dogops-images`) with strict CORS and public access block policies to securely store canine profile images uploaded via `boto3`.

### 🛡️ Security & Observability (`secrets.tf`, `eso.tf`, `monitoring.tf`, `logging.tf`, `tailscale.tf`)
* **AWS Secrets Manager**: Provisions centralized secrets (API keys, OAuth credentials) that are securely injected into the cluster via the **External Secrets Operator (ESO)**.
* **Zero Trust VPN (Tailscale)**: Integrates the Tailscale Kubernetes Operator (`tailscale.tf`) to completely remove internal tools (ArgoCD, Grafana, Prometheus) from the public internet. Access is restricted exclusively to authenticated employees on the Tailnet overlay network, drastically reducing the attack surface.
* **Cloudflare DDoS Proxy Toggle (`domain.tf`)**: Features a multi-cloud "toggle switch" (`var.use_cloudflare`). When enabled, ExternalDNS dynamically shifts the authoritative DNS routing from AWS Route53 to Cloudflare. This instantly proxies incoming traffic through Cloudflare's WAF for Enterprise-grade Layer 7 DDoS mitigation, without a single line of application code change.
* **ArgoCD & Monitoring**: Pre-provisions Helm charts for **ArgoCD** (`argocd.tf`) and dynamically bootstraps the GitOps root application (`root-app-${var.environment}.yaml`) to guarantee perfect enterprise environment isolation across clusters.
* **OpenTelemetry & Distributed Tracing**: Deploys **Grafana Tempo** as a backend tracing store, integrated seamlessly into the existing Grafana datasource list to track request latency across microservices.
* **CloudWatch**: Configures centralized `logging.tf` for audit trails and network flow logs.

## 📚 Self-Documenting Infrastructure
This Terraform repository is engineered to be presentation-ready. Inside almost every critical module (`modules/vpc/main.tf`, `modules/eks/main.tf`, `environments/multi-tenant/main.tf`), you will find large **Architectural Block Comments** detailing the "Why" and "How" behind major design decisions (like Karpenter limits, IRSA Security, and Blast-Radius mapping).

## 🚀 Automated Lifecycle Scripts (Bash Automation)
Because Terraform hits a "Catch-22" dependency limitation when deploying a Kubernetes cluster and Helm charts in the exact same state file (it cannot plan the ArgoCD installation because the EKS cluster does not exist yet), we wrap our deployment logic in custom bash scripts.

These scripts act as the "Day-0 to Day-2" orchestrators for every environment:

### 🟢 `launch.sh` (The One-Click Deploy)
This script orchestrates the deployment in two phases to safely bypass DAG limitations:
1. **Phase 1 (The Foundation)**: Runs `terraform apply -target=...` to build only the VPC, EKS, RDS, and S3, completely bypassing the Kubernetes provider.
2. **Phase 2 (The Paint)**: Automatically pauses for 4 minutes to let the EKS API and AWS DNS stabilize, injects the new `kubeconfig` into your local machine, and then runs a standard `terraform apply` to install ArgoCD and External DNS. (Includes a 45-second Terraform sleep lock to ensure NGINX webhooks are fully registered before ArgoCD deploys, preventing race conditions).

### 🟡 `plan.sh` (The Safe Dry-Run)
If you want to validate the code **before** launching, use `plan.sh`. This script safely exports dummy DB variables (to prevent Terraform from pausing and asking for input) and runs a targeted `terragrunt plan` so you can review the Cloud blueprint before committing to it.

### 🔴 `destroy.sh` (The Persistent Teardown)
Destroying a GitOps Kubernetes cluster natively via Terraform often results in the famous "ArgoCD Finalizer Deadlock" (the cluster refuses to delete because the applications haven't fully terminated). `destroy.sh` intelligently connects to the cluster, runs `kubectl patch` to aggressively strip finalizers from the applications, and wraps `terragrunt destroy` in an infinite retry loop until your AWS bill hits $0.

### 💣 `bomb-test.sh` (The End-to-End Health Validator)
**What:** A single-command, end-to-end infrastructure health check script that validates every public-facing DogOps endpoint. It tests every subdomain (production, staging, test, Grafana, Prometheus, and ArgoCD) and reports `✅ PASS` or `❌ FAIL` with a clear exit code.

**Why:** After deploying infrastructure, manually verifying 6+ endpoints in a browser is error-prone and slow. This script acts as a "smoke test" that can be run in CI/CD, after every `terraform apply`, or during on-call incident triage. It gives you a green/red summary in seconds.

**How:**
```bash
# Run from the root of this repository
./bomb-test.sh
```

Expected output when everything is healthy:
```text
🚀 Initiating the DogOps End-to-End Bomb Test...

📡 Pinging Production App (https://dogops.co)...           ✅ PASS
📡 Pinging Staging App (https://staging.dogops.co)...      ✅ PASS
📡 Pinging Test App (https://test.dogops.co)...            ✅ PASS
📡 Pinging Grafana Dashboard (https://grafana.dogops.co)...✅ PASS
📡 Pinging Prometheus Server (https://prometheus.dogops.co)✅ PASS
📡 Pinging ArgoCD UI (https://argocd.dogops.co)...         ✅ PASS

🎉 ALL SYSTEMS GO! The entire DogOps infrastructure is perfectly healthy!
```
> **Note on ArgoCD:** The script uses `--resolve` to bypass macOS local DNS cache, which can lag behind Route53 changes by several minutes. The endpoint itself is always live; this is a client-side workaround only.

---

## 🏗️ DRY Infrastructure with Terragrunt
To adhere to Enterprise DevOps best practices, this repository uses **Terragrunt** to wrap Terraform. 

By defining the AWS Provider (`provider "aws"`) and the S3 Remote State (`backend "s3"`) exactly **once** in the master `root.hcl` file, we completely eliminate duplicate backend code. 
* **Dynamic Pathing**: The `root.hcl` dynamically resolves S3 state file paths (e.g. `environments/multi-tenant/terraform.tfstate`) using `${path_relative_to_include()}`.
* **Child Inheritance**: Each environment directory contains a tiny `terragrunt.hcl` file that inherits from `root.hcl`.
* **CI Integration**: The `.github/workflows/infra-ci-cd.yml` workflow automatically runs `terragrunt validate` across all environments.

---

## 🌳 Complete Repository Tree

```text
📦 dogops-infra
 ┣ 📂 .github
 ┃ ┗ 📂 workflows
 ┃ ┃ ┗ 📜 infra-ci.yaml
 ┣ 📂 environments
 ┃ ┣ 📂 global
 ┃ ┣ 📂 prod
 ┃ ┣ 📂 staging
 ┃ ┣ 📂 multi-tenant
 ┃ ┗ 📂 test
 ┃ ┃ ┣ 📜 .terraform.lock.hcl
 ┃ ┃ ┣ 📜 main.tf
 ┃ ┃ ┣ 📜 providers.tf
 ┃ ┃ ┗ 📜 variables.tf
 ┣ 📂 modules
 ┃ ┣ 📂 eks
 ┃ ┣ 📂 kubernetes-addons
 ┃ ┣ 📂 rds
 ┃ ┣ 📂 s3
 ┃ ┗ 📂 vpc
 ┣ 📜 README.md
 ┣ 📜 antigravity.md
 ┣ 📜 bomb-test.sh
 ┗ 📜 test-all-envs.sh
```

---

## 🔍 Deep-Dive Technical Specification

The following is an exhaustive file-by-file breakdown of the core Terraform modules that power DogOps.

### 🧩 Module-per-Service Architecture
The entire infrastructure has been heavily refactored from a monolith into isolated, independent "Lego blocks" (`vpc`, `eks`, `rds`, `s3`). This dramatically reduces the blast radius of terraform changes, increases code reusability, and keeps variable scopes strictly tied to their respective services. The `kubernetes-addons` module securely consumes outputs from these blocks to install all necessary Helm charts.

### 🔐 `iam.tf` - Identity and Access Management
This module enforces zero-trust architecture using Kubernetes OIDC identity federation (IRSA).
* **Backend S3 Policy**: Creates a policy strictly allowing `s3:PutObject`, `s3:GetObject`, and `s3:DeleteObject` *only* to the specific environment's image bucket ARN.
* **OIDC Provider Mapping**: Uses `terraform-aws-modules/iam/aws` to bind the S3 policy directly to the `var.environment:devops-dogops-backend` Kubernetes ServiceAccount. No other pod can access the bucket.
* **ExternalDNS Role**: Grants `route53:ChangeResourceRecordSets` solely to the `kube-system:external-dns` ServiceAccount to enable automatic domain record creation.

### ☸️ `eks.tf` - Kubernetes Cluster & Karpenter
Deploys a robust, auto-scaling Kubernetes 1.30 cluster.
* **Fargate Profiles**: Specifically configures a Serverless Fargate profile strictly for the `karpenter` namespace. This means the auto-scaler itself runs completely serverless, managing the standard EC2 nodes dynamically.
* **Node Tagging**: Implements the `"karpenter.sh/discovery" = "devops-dogops-cluster-${var.environment}"` security group tag so Karpenter-provisioned nodes can seamlessly join the cluster.
* **Helm Integration**: Directly bootstraps the `oci://public.ecr.aws/karpenter` Helm chart (v0.37.0) via Terraform, mapping its SQS Interruption Queue.
* **Spot Instance NodePool** (`karpenter.tf`): A post-deployment CRD that instructs Karpenter to aggressively provision heavily discounted **Spot Instances**, cutting compute costs by 70-90%. When combined with KEDA's nightly scale-down, Karpenter's consolidation policy dynamically terminates underutilized nodes, bringing the cluster's nightly cost close to $0.

### 🚦 `ingress.tf` - Traffic Routing & TLS Offloading (31 Lines)
Manages the NGINX Ingress Controller installation natively through Terraform's `helm_release`.
* **Network Load Balancer (NLB)**: Uses the `service.beta.kubernetes.io/aws-load-balancer-type = nlb` annotation to provision an ultra-fast Layer 4 load balancer.
* **TLS Offloading**: Implements ACM certificate bindings natively in the YAML (`aws-load-balancer-ssl-cert`). Traffic arrives over HTTPS (443), is decrypted at the AWS NLB, and forwarded as raw HTTP traffic to NGINX, vastly reducing CPU overhead inside the cluster.

### 🔑 `eso.tf` - External Secrets Operator
* Deploys the `external-secrets` Helm chart (v0.14.2) into a dedicated namespace. This operator runs continuously in the cluster, communicating with AWS Secrets Manager to dynamically rotate GitHub, Microsoft, LinkedIn, and Gemini AI tokens as Kubernetes Native Secrets.

### 🔮 `ebpf.tf` - Future Architecture: eBPF Zero-Code Observability
* Contains a **dormant toggle** (`enable_ebpf_observability = false`) for the Pixie eBPF agent. 
* **Why:** Traditionally, monitoring requires Application-Level Instrumentation (like monkey-patching Python with OpenTelemetry SDKs). eBPF is a next-generation technology that runs sandboxed programs directly inside the Linux Kernel Space, intercepting all network packets, traces, and logs from the ground up without modifying any application code.
* **How to Switch:** To migrate from standard OpenTelemetry to eBPF:
  1. Set `enable_ebpf_observability = true` in your environment's `main.tf` and run `terraform apply`.
  2. You can then delete the OpenTelemetry SDK dependencies from the Python App Repository (`app.py` & `requirements.txt`) and disable `promtail` in `logging.tf`.
  3. The eBPF kernel agent will automatically and invisibly take over 100% of the observability workload, drastically reducing the App's memory/CPU overhead.

### 📈 `keda.tf` - Kubernetes Event-Driven Autoscaling
* Provisions the **KEDA** (Kubernetes Event-driven Autoscaling) operator via Helm (`kedacore/keda`).
* **Why:** KEDA empowers the cluster to autoscale pods based on advanced external metrics (Prometheus queries, Cron schedules, AWS SQS) rather than lagging CPU/Memory utilization. Crucially, KEDA enables **Scale to Zero**, turning off idle pods at night to drastically cut cloud costs.
* **Architecture:** We designed our application Helm charts to feature a modular toggle switch. KEDA works perfectly in tandem with **Karpenter**: KEDA demands more Pods, and Karpenter instantly provisions the EC2 instances to hold them.

---

## 🔒 State Management

**NEVER commit `.tfstate` files to this repository.**

This repository utilizes an **S3 Remote Backend** with **DynamoDB State Locking**. 
Defined in `environments/{env}/providers.tf`, this ensures that:
1. State files are encrypted at rest in AWS S3.
2. Multiple DevOps engineers cannot run `terraform apply` concurrently (DynamoDB prevents race conditions and state corruption).

---

## 🚀 Usage & Deployment

### Prerequisites
* Terraform CLI (v1.5+)
* AWS CLI authenticated with administrator credentials.
* `tflint` and `checkov` installed for DevSecOps pipeline scanning.

### The Dry-Run Automation (`test-all-envs.sh`)
Before opening a Pull Request, you **MUST** validate that your changes do not break any of the downstream environments. We provide a custom script for this:

```bash
./test-all-envs.sh
```
This bash script automatically loops through the `test`, `staging`, and `prod` directories, executing:
1. `terraform init`
2. `terraform validate`
3. A dummy `terraform plan` (injecting mock DB passwords via `-var` flags).
It outputs beautifully formatted safety reports directly into the `test-result-output/` directory for your review.

### Manual Deployment
If you need to deploy an environment manually:
```bash
cd environments/test
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

---

## 🐛 Ops Lessons & Key Fixes

This section documents critical bugs discovered in production and how they were diagnosed and resolved. These are hard-won lessons that are important to preserve.

---

### 🔧 Fix 1: ArgoCD Ingress Not Routing to `argocd.dogops.co`

**Symptom:** After deployment, `argocd.dogops.co` resolved in DNS but returned HTTP 000 (connection refused). The Kubernetes Ingress resource showed `argocd.example.com` as the host instead of the real domain.

**Root Cause:** A **breaking change in ArgoCD Helm Chart v7**. The `server.ingress` block changed the hostname configuration key:

| Chart Version | Correct Key | Type |
|---|---|---|
| v6 and older | `server.ingress.hosts` | `list` (array) |
| **v7+** | `server.ingress.hostname` | `string` |

Because our `argocd.tf` was still using the old `hosts` (array) format, Helm silently ignored the value and fell back to the default placeholder `argocd.example.com`.

**Fix:** Updated `modules/kubernetes-addons/argocd.tf`:
```hcl
# ❌ Before (broken - Helm v7 silently ignores this)
set {
  name  = "server.ingress.hosts[0]"
  value = "argocd.dogops.co"
}

# ✅ After (correct for argo-cd Helm chart v7+)
set {
  name  = "server.ingress.hostname"
  value = "argocd.dogops.co"
}
```

**Lesson:** When upgrading a Helm chart major version, always diff the default `values.yaml` against the previous version. Key renames are common and Helm will silently use defaults without erroring.

---

### 🔔 Fix 2: Slack CI/CD Notifications Stopped Working

**Symptom:** The `#ci-cd` Slack channel stopped receiving ArgoCD sync notifications. The annotations on the `Application` resources were correct (`notifications.argoproj.io/subscribe.on-sync-succeeded.slack: ci-cd`), but the notifications controller logs showed `Trigger on-sync-succeeded result: []` — meaning the trigger was evaluating to empty every cycle.

**Root Cause:** The `argocd-notifications-cm` ConfigMap was **missing the trigger and template definitions**. The Helm chart ships with an empty `triggers: {}` and `templates: {}` by default — it only provides *examples* as YAML comments. The ArgoCD Notifications Catalog (the official set of pre-built triggers and message templates) must be applied separately.

Without these definitions, the controller had no idea *what* `on-sync-succeeded` meant or *what* message to send, so it silently did nothing.

**Fix:** Applied the official ArgoCD Notifications Catalog to inject the standard templates and triggers:
```bash
# Fetch and apply the standard notifications catalog
curl -s https://raw.githubusercontent.com/argoproj/argo-cd/stable/notifications_catalog/install.yaml \
  | kubectl apply -n argocd -f -
```

This patches `argocd-notifications-cm` with all the standard entries like `trigger.on-sync-succeeded`, `trigger.on-sync-failed`, `template.app-deployed`, etc.

**Lesson:** Annotating an ArgoCD `Application` with `notifications.argoproj.io/subscribe.on-sync-succeeded.slack: channel-name` only *subscribes* the app. The actual trigger logic and message templates must be defined in `argocd-notifications-cm`. If you're using the Helm chart without explicitly setting `notifications.templates` and `notifications.triggers` in your values, the catalog will be empty. Always apply the catalog as part of your bootstrap process or include it in your Helm values.

> **Secure Note:** The Slack Bot Token (`$slack-token`) is never hardcoded. It is fetched from AWS Secrets Manager by Terraform during provisioning and injected into the `argocd-notifications-secret` Kubernetes Secret. The `argocd-notifications-cm` references it only as `$slack-token`.

---
*Built with ❤️ and strict DevSecOps principles for DogOps.*

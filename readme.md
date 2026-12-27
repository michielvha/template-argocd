# GitOps Platform Template

This repository is used for bootstrapping a **complete GitOps platform foundation** including Continuous Delivery, Secret Management, and load balancing controllers.

It serves as a base template for managing a GitOps platform configurations across different environments (development and production) using a kustomize-based approach.

All the environment specific stuff will have to be added to an overlay based on your needs.

We include the Platform Engineering and GitOps Paradigms to ensure a scalable and secure foundation for managing Kubernetes clusters and applications.

> [!IMPORTANT]
> By default the `main` branch of this repository is continually reconciled by the Argo CD Controller. Any changes made to this
> branch will be automatically applied to the live environment. Please ensure all modifications are intentional and reviewed before committing.

## General Architecture

What makes a great platform is pretty subjective and really comes down to your own requirements.
It depends on the cloud provider you are using, or maybe you are on prem, who knows.

The purpose of this repository is to provide a basic template that can be used as a starting point for any platform no matter which infrastructure you are on. 
While the main focus of this template is the cloud we will include an on-prem component as well (for all my home labbers and true kubernetes warriors).

I use this pattern when I want to upgrade the management cluster and the workload clusters independently. This repository contains the components that run on the management cluster. Each workload cluster gets its own bootstrap Application.

I use IaC for the infrastructure the cluster needs, including the cloud resources and IAM roles for its controllers. For example, on AWS I create the role with Terraform and deploy the load balancer controller through the platform overlay if the management cluster needs it.

For application infrastructure, I like to give developers self-service through Crossplane. The platform team owns the shared infrastructure and defines what teams can provision.

### GitOps Definition

The GitOps conventions I use for this setup:

- Git as the single source of truth for declarative infrastructure and applications.
  - state is automatically reconciled by agents (pull based).
- Folder per environment (e.g., `dev`, `prd`) containing kustomize overlays for environment-specific configurations. **NO Branches per environment.**
  - Automated deployment of changes (through pull requests) on main branch using "trunk-based" development.
- Clear separation of concerns between platform setup, argocd applications and K8S application configuration.

To ensure separation of concerns, three repositories are used to manage the complete platform setup:

- [**Platform**](https://github.com/michielvha/template-argocd) owns the management cluster overlay, including Argo CD, ESO and any controllers the management cluster needs.
- [**Apps**](https://github.com/michielvha/template-ArgoCD-Apps) declares Argo CD Applications, their source revisions and their destinations. The root Application selects the workload bootstrap for each cluster.
- [**Resources**](https://github.com/michielvha/k8s-resources) holds the manifests and overlays for those Applications, including the workload clusters' bootstrap components.

The apps and resources repositories are private while I prepare the examples for publication. You can use this template with your own repositories by pointing the root Application at your apps repository and each workload Application at its resources overlay.

## Essential Platform Components

The essential components of this GitOps platform are the minimum required to provide a robust and secure foundation for managing Kubernetes clusters and applications.

Of course this is just a template, so you can remove/add any components you (don't) need. However, I would recommend to keep these components as a pure base.

- **Secret Management Tool:** for secure handling of sensitive information.
  - **External Secrets Operator:** (ESO): Integrates external secret management systems with Kubernetes, providing secure secret synchronization from external sources.
- **Continuous Delivery Tool:** Automates the deployment of applications and infrastructure changes.
  - **Argo CD:** for GitOps-based continuous delivery, configured for self-management and application deployment.
- **Essential Add-ons:**
  - **Reloader:** A Kubernetes controller that watches for changes in ConfigMaps and Secrets and triggers pod restarts to apply the new

## Optional Platform Components

The optional components can be included based on specific requirements and use cases. 
These are often the cloud specific components, you are still best of using in most case and thus cannot escape.
These components enhance the platform's capabilities but are not strictly necessary for what we might consider basic operation.

- **Load Balancer Management:** 
  - **Envoy Proxy:** as a high-performance proxy server for load balancing and service mesh capabilities, fully cloud-agnostic, however unfortunately no longer actively maintained on EKS since it creates a classic load balancer, this is thus not suitable for AWS.
  - **AWS Load Balancer Controller:** for managing load balancers (ALB/NLB) in AWS environments via ingress sources, currently only option for proper aws integration.
  - **Metal-lb:** as a simple, lightweight load balancer for bare-metal Kubernetes clusters.

> [!NOTE]
> You might notice that we do not include many tools, this is fully intentional.
> I keep the management platform focused on what it needs to run. Workload clusters can have their own policies, autoscaling and monitoring. I put those in a `post-deploy` Application in `argocd-apps`, with the manifests in `k8s-resources`.

A workload cluster can run its own ESO or load balancer controller. Its bootstrap Application owns that installation. Changing a version in this repository only changes the management cluster.

## Repository Structure

Our template Platform configuration follows a kustomize-based approach with the following structure:

```
manifests/
  base/                             # Base platform components (see individual app readme files)
    platform-app.yaml               # Application that manages this platform
    argocd/                         # ArgoCD base setup (see manifests/base/argocd/readme.md)
    envoy/                          # Envoy base setup (see manifests/base/envoy/readme.md)
    aws-load-balancer-controller/   # AWS LB Controller base setup
    external-secrets-operator/      # ESO base setup
    reloader/                       # Reloader base setup
  overlays/
    dev/                            # Separate management cluster for upgrade testing
    prd/                            # Production environment overlay
```

> Details for each base app (argocd, envoy, etc.) are documented in their respective readme files under manifests/base.

Main overlays import the applicative bases, which may include their own respective overlays if the config is not identical for all environments.

I run a separate management cluster for development. I test upgrades there first, then promote the version I tested to production. Each platform Application tracks its own overlay on `main`.

## Usage

Set the repository URL in [platform-app.yaml](manifests/base/platform-app.yaml) to your fork. The [development](manifests/overlays/dev/kustomization.yaml) and [production](manifests/overlays/prd/kustomization.yaml) overlays each select their components and set the Application source path to their own directory.

Argo CD uses the pinned GitHub HA manifest in the [dev](manifests/base/argocd/overlays/dev/kustomization.yaml) and [prd](manifests/base/argocd/overlays/prd/kustomization.yaml) component overlays. The default overlay includes Argo CD and Reloader. To add ESO, uncomment one provider overlay. For AWS, you can also enable the load balancer controller. Fill in the placeholders for your environment before applying anything.

Components will be deployed into their respective namespaces:

- Argo CD: `argocd` namespace
- External Secrets Operator: `external-secrets` namespace
- AWS Load Balancer Controller: `kube-system` namespace
- Reloader: `reloader` namespace

Pick the overlay that matches the management cluster you are working on. Render it and inspect the output. Use `--enable-helm` only if a selected component uses `helmCharts`, including ESO or the AWS load balancer controller.

```bash
# Default components
kubectl kustomize manifests/overlays/dev
kubectl kustomize manifests/overlays/prd
```

```bash
# With Helm charts
kubectl kustomize --enable-helm manifests/overlays/dev
kubectl kustomize --enable-helm manifests/overlays/prd
```

For the first deployment, commit the configuration to the branch the Application tracks and check your management cluster context. Pipe the selected build into one apply. These examples use `prd`. Substitute `dev` for the development cluster. With the default overlay:

```bash
kubectl kustomize manifests/overlays/prd | kubectl apply --server-side --field-manager=argocd-controller -f -
```

With ESO or the AWS load balancer controller enabled:

```bash
kubectl kustomize --enable-helm manifests/overlays/prd | kubectl apply --server-side --field-manager=argocd-controller -f -
```

I use the same field manager as Argo CD so it can take over the resources from the first sync. This installs the components and the `platform` Application together. Argo CD then reconciles the platform from Git. Apply the root Application from your apps repository separately to start managing workload clusters.

## Workload cluster registration

The [Argo CD component](manifests/base/argocd/readme.md#declarative-cluster-configuration) includes separate AKS and EKS bases. I select the workload clusters in Git after the infrastructure is ready. ESO reads the connection details from the chosen store and creates the Argo CD cluster Secrets on the management cluster.

## Dependency updates

[Renovate](renovate.json) tracks the Helm chart versions and the release tags in raw GitHub URLs in Kustomize files. Enable Renovate for your fork and review the rendered overlay before merging an update.

## TODO:

- Add external DNS operator
- Add Cluster Auto Scaler
- **Turn into our main template that has functionalities for all cloud platforms we've used. We should allow to easily enable and disable these features via kustomize.**
- **Add references to the infrastructure repos for azure, eks and use ansible with proxmox for on-prem.**

# Cloud and infrastructure: AWS, Kubernetes, Flux, OpenTofu and Terraform, Aiven, Atlas, Temporal, psql.
tap "fluxcd/tap", trusted: { formula: "flux" }
tap "hashicorp/tap", trusted: { formula: "terraform" }
tap "ariga/tap", trusted: { formula: "atlas" }

# tooling
brew "awscli"                           # Install AWS CLI
brew "kubernetes-cli"                   # Kubernetes CLI
brew "fluxcd/tap/flux"                  # Flux GitOps CLI (core "flux" is another tool)
brew "opentofu"                         # IaC Terraform alternative
brew "hashicorp/tap/terraform"          # IaC Terraform
brew "terragrunt"                       # Terraform/OpenTofu wrapper
brew "trivy"                            # terraform security check
brew "conftest"                         # Policy tests for config files (OPA)
brew "aiven-client"                     # Aiven CLI (avn)
brew "buf"                              # Protobuf CLI
brew "ariga/tap/atlas"                  # install atlas cli
brew "temporal"                         # temporal state management
brew "postgresql@18", link: true        # PostgreSQL client (psql); keg-only, so link it

# apps
cask "session-manager-plugin"           # AWS CLI plugin for SSM sessions

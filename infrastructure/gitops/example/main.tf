# ArgoCD deployed via Helm with a single Git repository and one root application.

module "argocd" {
  source = "../"

  argocd_enabled   = true
  eks_cluster_name = "example-customer-dev"  # change to your EKS cluster name
  aws_region       = "eu-west-1"             # change to your AWS region
  argocd_domain    = "argocd.dev.example.io" # change to your ArgoCD hostname

  argocd_version         = "9.5.11"
  argocd_server_replicas = 1

  environment = "dev"

  argocd_repos = {
    apps = {
      type     = "git"
      url      = "https://github.com/example-org/argocd-apps.git" # change to your GitOps repo
      username = "argocd-token"                                   # GitHub username or token name
      password = "gh-token-here"                                  # use a secret or variable in real usage
    }
  }

  argocd_root_applications = [
    {
      app_name       = "bootstrap-addons"
      repository_url = "https://github.com/example-org/argocd-apps.git"
      repo_path      = "bootstrap/addons"
      branch         = "main"
    },
    # Optional per-entry fields (defaults: false / true / true)
    # {
    #   app_name        = "bootstrap-root"
    #   repository_url  = "https://github.com/example-org/argocd-apps.git"
    #   repo_path       = "bootstrap"
    #   branch          = "main"
    #   in_cluster_only = true  # generator selects only clustername = eks_cluster_name
    #   automated       = false # manual sync
    #   finalizer       = false # no resources-finalizer on the ApplicationSet
    # }
  ]

  # Hub ArgoCD: IRSA role for the controller/server/applicationSet ServiceAccounts
  # argocd_role_arn = "arn:aws:iam::111122223333:role/argocd-controller" # on an existing install, restart controller/server/applicationset pods after adding (IRSA creds inject at pod creation)

  # Remote clusters registered via awsAuthConfig (IRSA role needs an EKS access entry on each)
  # remote_clusters = {
  #   dev = {
  #     endpoint     = "https://ABCDEF.gr7.eu-west-1.eks.amazonaws.com"
  #     ca_data      = "<base64 cluster CA>"
  #     cluster_name = "example-customer-dev-remote" # real EKS cluster name
  #     environment  = "dev"
  #     labels       = { enable_cert_manager = "true" }
  #   }
  # }

  # Notifications (optional)
  enable_argocd_notifications = false
  # slack_token               = var.slack_token
}

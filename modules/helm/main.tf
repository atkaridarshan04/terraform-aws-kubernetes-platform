# --------------------------------------------------------------------
# AWS Load Balancer Controller
# Reconciles the "service.beta.kubernetes.io/aws-load-balancer-*"
# annotations below into a real NLB with IP-target-type routing.
# IAM role + Pod Identity association live in modules/iam.
# --------------------------------------------------------------------

resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "1.11.0"
  namespace  = "kube-system"

  values = [
    yamlencode({
      clusterName = var.cluster_name
      region      = var.aws_region
      serviceAccount = {
        create = true
        name   = "aws-load-balancer-controller"
      }
    })
  ]
}

# --------------------------------------------------------------------
# Envoy Gateway
# CNCF implementation of the Gateway API spec.
# Creates a LoadBalancer Service which the controller above turns into an NLB.
# NOTE: Gateway API CRDs must be installed manually before applying:
#   kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml
# --------------------------------------------------------------------

resource "kubernetes_namespace_v1" "envoy_gateway" {
  metadata {
    name = "envoy-gateway-system"
  }
}

resource "helm_release" "envoy_gateway" {
  name      = "envoy-gateway"
  chart     = "oci://docker.io/envoyproxy/gateway-helm" # published as an OCI artifact, no classic chart repo exists
  version   = "1.3.2"
  namespace = kubernetes_namespace_v1.envoy_gateway.metadata[0].name

  values = [
    yamlencode({
      service = {
        type = "LoadBalancer"
        annotations = {
          # NLB does TCP passthrough — TLS is terminated inside the cluster by Envoy
          "service.beta.kubernetes.io/aws-load-balancer-type"            = "nlb"
          "service.beta.kubernetes.io/aws-load-balancer-scheme"          = "internet-facing"
          "service.beta.kubernetes.io/aws-load-balancer-nlb-target-type" = "ip"
        }
      }
    })
  ]

  depends_on = [helm_release.aws_load_balancer_controller]
}

# --------------------------------------------------------------------
# cert-manager
# Issues and renews TLS certificates from Let's Encrypt.
# Stores certs as Kubernetes Secrets mounted by the Gateway.
# --------------------------------------------------------------------

resource "kubernetes_namespace_v1" "cert_manager" {
  metadata {
    name = "cert-manager"
  }
}

resource "helm_release" "cert_manager" {
  name       = "cert-manager"
  repository = "https://charts.jetstack.io"
  chart      = "cert-manager"
  version    = "v1.17.2"
  namespace  = kubernetes_namespace_v1.cert_manager.metadata[0].name

  values = [
    yamlencode({
      crds = { enabled = true }
      # Without this, cert-manager never watches Gateway resources at all -
      # the cert-manager.io/cluster-issuer annotation on gateway.yaml (and
      # the whole TLS automation this project documents) silently does
      # nothing. See https://cert-manager.io/docs/usage/gateway/.
      config = {
        gatewayAPI = { enabled = true }
      }
    })
  ]
}

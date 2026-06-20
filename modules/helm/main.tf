# --------------------------------------------------------------------
# Envoy Gateway
# CNCF implementation of the Gateway API spec.
# Creates a LoadBalancer Service which AWS auto-provisions an NLB for.
# NOTE: Gateway API CRDs must be installed manually before applying:
#   kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml
# --------------------------------------------------------------------

resource "kubernetes_namespace_v1" "envoy_gateway" {
  metadata {
    name = "envoy-gateway-system"
  }
}

resource "helm_release" "envoy_gateway" {
  name       = "envoy-gateway"
  repository = "https://charts.gateway.envoyproxy.io"
  chart      = "gateway-helm"
  version    = "v1.3.2"
  namespace  = kubernetes_namespace_v1.envoy_gateway.metadata[0].name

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
    })
  ]
}

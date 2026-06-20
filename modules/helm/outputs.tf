output "envoy_gateway_namespace" {
  description = "Namespace where Envoy Gateway is installed"
  value       = kubernetes_namespace_v1.envoy_gateway.metadata[0].name
}

output "cert_manager_namespace" {
  description = "Namespace where cert-manager is installed"
  value       = kubernetes_namespace_v1.cert_manager.metadata[0].name
}

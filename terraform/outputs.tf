output "urls" {
  value = { for name, port in var.instances : name => "http://localhost:${port}" }
}
variable "instances" {
  description = "Name der Instanz => Host-Port"
  type        = map(number)
  default = {
    a = 8081
    b = 8082
  }

  validation {
    condition     = alltrue([for p in values(var.instances) : p > 1024 && p <= 65535])
    error_message = "Alle Ports muessen zwischen 1025 und 65535 liegen."
  }
}
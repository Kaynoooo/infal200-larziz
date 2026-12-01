variable "region" {
  description = "Région AWS (le Learner Lab n'autorise que us-east-1 et us-west-2). Les zones utilisées sont <région>a et <région>b."
  type        = string
  default     = "us-east-1"
}

variable "nat_per_zone" {
  description = "false : une seule NAT, dans la zone a (moins cher). true : une NAT par zone, pour survivre à la perte d'une zone (environ 1 $ de plus par jour)."
  type        = bool
  default     = false
}

variable "name" {
  description = "Nom du serveur (étiquette Name), le même que dans scripts/server-*.sh."
  type        = string
  default     = "logisud-server"
}

variable "server_zone" {
  description = "Zone du serveur de l'application : a ou b (sous-réseau App de cette zone)."
  type        = string
  default     = "a"

  validation {
    condition     = contains(["a", "b"], var.server_zone)
    error_message = "server_zone vaut a ou b."
  }
}

variable "instance_type" {
  description = "Type d'instance EC2 (t3.small : 2 vCPU et 2 Go pour l'application et PostgreSQL)."
  type        = string
  default     = "t3.small"
}

variable "instance_profile" {
  description = "Profil d'instance du Learner Lab ; son rôle LabRole permet l'enregistrement dans Session Manager."
  type        = string
  default     = "LabInstanceProfile"
}

variable "wait_for_app" {
  description = "Si true, tofu apply attend que l'application réponde et que Session Manager voie le serveur (nécessite bash, curl et l'AWS CLI)."
  type        = bool
  default     = true
}

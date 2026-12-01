variable "region" {
  description = "Région AWS (le Learner Lab n'autorise que us-east-1 et us-west-2)."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Nom du serveur et de son groupe de sécurité, le même que dans scripts/server-*.sh."
  type        = string
  default     = "logisud-server"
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

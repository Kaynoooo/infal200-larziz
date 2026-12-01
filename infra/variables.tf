variable "region" {
  description = "Région AWS (le Learner Lab n'autorise que us-east-1 et us-west-2)."
  type        = string
  default     = "us-east-1"
}

variable "availability_zone" {
  description = "Zone de disponibilité du serveur ; on prend le sous-réseau par défaut de cette zone."
  type        = string
  default     = "us-east-1b"
}

variable "name" {
  description = "Nom du serveur et de son groupe de sécurité."
  type        = string
  default     = "logisud-m2"
}

variable "ami_id" {
  description = "AMI Amazon Linux 2023, figée pour reconstruire un serveur identique."
  type        = string
  default     = "ami-000d209a4fc9822c4"
}

variable "instance_type" {
  description = "Type d'instance EC2."
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Paire de clés SSH déjà présente dans le Learner Lab."
  type        = string
  default     = "vockey"
}

variable "instance_profile" {
  description = "Profil d'instance fourni par le Learner Lab (on ne peut pas créer de rôle IAM)."
  type        = string
  default     = "LabInstanceProfile"
}

variable "admin_cidrs" {
  description = "Adresses autorisées en SSH (port 22), une par membre de l'équipe, en /32."
  type        = list(string)

  validation {
    condition = length(var.admin_cidrs) > 0 && alltrue([
      for cidr in var.admin_cidrs : can(cidrhost(cidr, 0)) && cidr != "0.0.0.0/0"
    ])
    error_message = "Donnez au moins une adresse au format CIDR (ex. 203.0.113.10/32), jamais 0.0.0.0/0."
  }
}

variable "wait_for_app" {
  description = "Si true, tofu apply attend que l'application réponde sur /health/live (nécessite bash et curl)."
  type        = bool
  default     = true
}

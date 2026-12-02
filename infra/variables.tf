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
  description = "Nom du groupe Auto Scaling, du modèle de serveur et des serveurs d'application."
  type        = string
  default     = "logisud-app"
}

variable "asg_min" {
  description = "Nombre minimal de serveurs d'application : au moins un par zone, pour survivre à la perte d'une zone."
  type        = number
  default     = 2

  validation {
    condition     = var.asg_min >= 2
    error_message = "asg_min vaut au moins 2 : un serveur par zone."
  }
}

variable "asg_max" {
  description = "Nombre maximal de serveurs d'application. Le Learner Lab plafonne à 9 instances : 6 laissent de la marge."
  type        = number
  default     = 6

  validation {
    condition     = var.asg_max <= 6
    error_message = "asg_max vaut au plus 6 dans le Learner Lab."
  }
}

variable "cpu_target" {
  description = "Processeur moyen (en %) que l'Auto Scaling cherche à maintenir sur le groupe."
  type        = number
  default     = 50
}

variable "load_test" {
  description = "Si true, ouvre POST /api/load/cpu sur les serveurs, pour un test de charge. À laisser à false en dehors des tests."
  type        = bool
  default     = false
}

variable "instance_type" {
  description = "Type d'instance des serveurs d'application."
  type        = string
  default     = "t3.small"
}

variable "instance_profile" {
  description = "Profil d'instance du Learner Lab ; son rôle LabRole permet l'enregistrement dans Session Manager."
  type        = string
  default     = "LabInstanceProfile"
}

variable "db_instance_class" {
  description = "Classe des bases RDS (le Learner Lab autorise jusqu'à db.t3.medium)."
  type        = string
  default     = "db.t3.micro"
}

variable "db_replica" {
  description = "Si true, un réplica de la base dans Data b, à promouvoir si la zone a tombe."
  type        = bool
  default     = true
}

variable "wait_for_app" {
  description = "Si true, tofu apply attend que les serveurs soient en bonne santé et visibles dans Session Manager (nécessite bash, curl et l'AWS CLI)."
  type        = bool
  default     = true
}

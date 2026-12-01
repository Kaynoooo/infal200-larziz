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
  description = "Préfixe du nom des serveurs d'application : <name>-a et <name>-b."
  type        = string
  default     = "logisud-app"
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

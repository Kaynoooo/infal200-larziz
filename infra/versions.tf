terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Identifiants lus dans ~/.aws/credentials (voir docs/LEARNER_LAB.md).
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "logisud"
      Mission   = "2"
      ManagedBy = "opentofu"
    }
  }
}

terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# Identifiants lus dans ~/.aws/credentials (voir docs/LEARNER_LAB.md).
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "logisud"
      ManagedBy = "opentofu"
    }
  }
}

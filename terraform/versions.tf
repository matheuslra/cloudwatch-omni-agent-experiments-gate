terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.60"
    }
    # hashicorp/aws has no CloudWatch experiment resource yet; Cloud Control (awscc) does.
    awscc = {
      source  = "hashicorp/awscc"
      version = ">= 1.112"
    }
  }
}

provider "aws" {
  region = var.region
}

provider "awscc" {
  region = var.region
}

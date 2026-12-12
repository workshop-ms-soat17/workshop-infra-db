terraform {
  required_version = ">= 1.10"

  # Same bucket as workshop-infra-k8s, different key (see bootstrap/README.md in that repository). The bucket name
  # is supplied with terraform init -backend-config="bucket=<bucket name>" (TF_STATE_BUCKET in the pipeline).
  backend "s3" {
    key          = "infra-db/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }

  # "~> X.Y.0" accepts patch releases only; .terraform.lock.hcl records the exact version and checksums.
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.69.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9.0"
    }
  }
}

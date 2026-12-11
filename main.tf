terraform {

  required_version = ">= 1.5"

  required_providers {

    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }

    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }

    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

provider "aws" {
  region = var.region
}

# 設定値から決まる値をここに集約する。各ファイルはこの値を参照し、
# リージョンなどを直書きしない（直すのは variables.tf とここだけにする）。
locals {
  website_origin = "http://${aws_s3_bucket.website.bucket}.s3-website-${var.region}.amazonaws.com"
}

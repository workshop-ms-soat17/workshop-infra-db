variable "region" {
  description = "AWS region allowed by the Learner Lab (RFC-003 in the application repository)."
  type        = string
  default     = "us-east-1"
}

variable "state_bucket" {
  description = "State bucket (TF_STATE_BUCKET), used to read the workshop-infra-k8s outputs."
  type        = string
}

variable "namespace" {
  description = "Namespace shared by the application objects; owned by this stack, not by Kustomize."
  type        = string
  default     = "workshop"
}

variable "mysql_engine_version" {
  description = "RDS MySQL major version; same major as the local StatefulSet (mysql:8.4). AWS picks the minor."
  type        = string
  default     = "8.4"
}

variable "instance_class" {
  description = "RDS instance class allowed by the Learner Lab."
  type        = string
  default     = "db.t3.micro"
}

variable "allocated_storage" {
  description = "RDS storage in GiB (gp3 minimum is 20)."
  type        = number
  default     = 20
}

variable "database_name" {
  description = "Schema created by RDS and migrated by Flyway; the suffix names the single environment (ADR-010)."
  type        = string
  default     = "workshop_hml"
}

variable "database_username" {
  description = "RDS master user, also used by the application (see the security note in main.tf)."
  type        = string
  default     = "workshop_user"
}

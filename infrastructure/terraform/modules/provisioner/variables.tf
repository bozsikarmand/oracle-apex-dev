# Provisioner Module - Variables

variable "host" {
  description = "Target host IP address"
  type        = string
}

variable "ssh_user" {
  description = "SSH username"
  type        = string
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key"
  type        = string
}

variable "project_git_repo" {
  description = "Git repository URL"
  type        = string
}

variable "project_git_branch" {
  description = "Git branch to deploy"
  type        = string
  default     = "main"
}

variable "deploy_path" {
  description = "Deployment path on target"
  type        = string
  default     = "/opt/oracle-apex"
}

variable "secrets_provider" {
  description = "Secret manager provider"
  type        = string
}

variable "bws_access_token" {
  description = "Bitwarden access token"
  type        = string
  sensitive   = true
  default     = ""
}

variable "bws_project_id" {
  description = "Bitwarden project ID"
  type        = string
  default     = ""
}

variable "bws_api_url" {
  description = "Bitwarden API URL (for self-hosted)"
  type        = string
  default     = ""
}

variable "infisical_token" {
  description = "Infisical token"
  type        = string
  sensitive   = true
  default     = ""
}

variable "infisical_project_id" {
  description = "Infisical project ID"
  type        = string
  default     = ""
}

variable "infisical_environment" {
  description = "Infisical environment"
  type        = string
  default     = "prod"
}

variable "infisical_api_url" {
  description = "Infisical API URL (for self-hosted)"
  type        = string
  default     = ""
}

variable "cloudflare_tunnel_token" {
  description = "Cloudflare Tunnel token"
  type        = string
  sensitive   = true
}

variable "apex_domain" {
  description = "APEX domain"
  type        = string
}

variable "apex_admin_email" {
  description = "APEX admin email"
  type        = string
}

variable "timezone" {
  description = "Timezone"
  type        = string
  default     = "UTC"
}

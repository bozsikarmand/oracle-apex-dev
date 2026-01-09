# Provisioner Module - Main Configuration
#
# Provisions the Oracle APEX stack on the target VM

# Wait for VM to be ready
resource "null_resource" "wait_for_cloud_init" {
  connection {
    type        = "ssh"
    host        = var.host
    user        = var.ssh_user
    private_key = file(pathexpand(var.ssh_private_key_path))
    timeout     = "10m"
  }

  provisioner "remote-exec" {
    inline = [
      "echo 'Waiting for cloud-init to complete...'",
      "cloud-init status --wait || true",
      "test -f /var/lib/cloud/instance/boot-finished",
      "echo 'Cloud-init complete!'"
    ]
  }
}

# Copy deployment scripts to target
resource "null_resource" "copy_scripts" {
  depends_on = [null_resource.wait_for_cloud_init]

  connection {
    type        = "ssh"
    host        = var.host
    user        = var.ssh_user
    private_key = file(pathexpand(var.ssh_private_key_path))
  }

  provisioner "file" {
    source      = "${path.module}/scripts/"
    destination = "/tmp/apex-deploy"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/apex-deploy/*.sh"
    ]
  }
}

# Install Podman and dependencies
resource "null_resource" "install_podman" {
  depends_on = [null_resource.copy_scripts]

  connection {
    type        = "ssh"
    host        = var.host
    user        = var.ssh_user
    private_key = file(pathexpand(var.ssh_private_key_path))
  }

  provisioner "remote-exec" {
    inline = [
      "echo '=== Installing Podman ==='",
      "/tmp/apex-deploy/install-podman.sh"
    ]
  }
}

# Setup secrets from secret manager
resource "null_resource" "setup_secrets" {
  depends_on = [null_resource.install_podman]

  connection {
    type        = "ssh"
    host        = var.host
    user        = var.ssh_user
    private_key = file(pathexpand(var.ssh_private_key_path))
  }

  provisioner "remote-exec" {
    inline = [
      "echo '=== Setting up secrets ==='",
      "export SECRETS_PROVIDER='${var.secrets_provider}'",
      "export BWS_ACCESS_TOKEN='${var.bws_access_token}'",
      "export BWS_PROJECT_ID='${var.bws_project_id}'",
      "export BWS_API_URL='${var.bws_api_url}'",
      "export INFISICAL_TOKEN='${var.infisical_token}'",
      "export INFISICAL_PROJECT_ID='${var.infisical_project_id}'",
      "export INFISICAL_ENVIRONMENT='${var.infisical_environment}'",
      "export INFISICAL_API_URL='${var.infisical_api_url}'",
      "/tmp/apex-deploy/setup-secrets.sh"
    ]
  }
}

# Deploy Oracle APEX stack
resource "null_resource" "deploy_apex" {
  depends_on = [null_resource.setup_secrets]

  connection {
    type        = "ssh"
    host        = var.host
    user        = var.ssh_user
    private_key = file(pathexpand(var.ssh_private_key_path))
  }

  provisioner "remote-exec" {
    inline = [
      "echo '=== Deploying Oracle APEX ==='",
      "export PROJECT_GIT_REPO='${var.project_git_repo}'",
      "export PROJECT_GIT_BRANCH='${var.project_git_branch}'",
      "export DEPLOY_PATH='${var.deploy_path}'",
      "export CLOUDFLARE_TUNNEL_TOKEN='${var.cloudflare_tunnel_token}'",
      "export APEX_DOMAIN='${var.apex_domain}'",
      "export APEX_ADMIN_EMAIL='${var.apex_admin_email}'",
      "export TIMEZONE='${var.timezone}'",
      "/tmp/apex-deploy/deploy-apex.sh"
    ]
  }
}

# Cleanup deployment scripts
resource "null_resource" "cleanup" {
  depends_on = [null_resource.deploy_apex]

  connection {
    type        = "ssh"
    host        = var.host
    user        = var.ssh_user
    private_key = file(pathexpand(var.ssh_private_key_path))
  }

  provisioner "remote-exec" {
    inline = [
      "rm -rf /tmp/apex-deploy",
      "echo '=== Deployment complete! ==='",
      "echo 'Access APEX at: https://${var.apex_domain}/ords/apex'"
    ]
  }
}

output "deployment_status" {
  description = "Deployment status"
  value       = "Deployment completed to ${var.host}"
}

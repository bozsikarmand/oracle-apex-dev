#cloud-config
# Oracle APEX VM Cloud-init Configuration
# Security-hardened AlmaLinux/Rocky Linux setup

#------------------------------------------------------------------------------
# SYSTEM SETTINGS
#------------------------------------------------------------------------------
hostname: ${hostname}
manage_etc_hosts: true
timezone: ${timezone}
locale: en_US.UTF-8

#------------------------------------------------------------------------------
# USER CONFIGURATION
#------------------------------------------------------------------------------
users:
  - name: ${admin_username}
    groups: [wheel, systemd-journal]
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: true
    ssh_authorized_keys:
      - ${ssh_public_key}

# Disable root SSH login
disable_root: true
ssh_pwauth: false

#------------------------------------------------------------------------------
# PACKAGE MANAGEMENT
#------------------------------------------------------------------------------
package_update: true
package_upgrade: true
packages: ${packages_yaml}

#------------------------------------------------------------------------------
# WRITE FILES - Security Configuration
#------------------------------------------------------------------------------
write_files:
  # SSH Hardening
  - path: /etc/ssh/sshd_config.d/99-hardening.conf
    permissions: '0600'
    content: |
      # SSH Security Hardening
      PermitRootLogin no
      PasswordAuthentication no
      PubkeyAuthentication yes
      AuthenticationMethods publickey
      PermitEmptyPasswords no
      X11Forwarding no
      AllowTcpForwarding no
      AllowAgentForwarding no
      MaxAuthTries 3
      LoginGraceTime 30
      ClientAliveInterval 300
      ClientAliveCountMax 2
      UseDNS no

  # Kernel Security (sysctl)
  - path: /etc/sysctl.d/99-security.conf
    permissions: '0644'
    content: |
      # Network Security
      net.ipv4.conf.all.rp_filter = 1
      net.ipv4.conf.default.rp_filter = 1
      net.ipv4.conf.all.accept_redirects = 0
      net.ipv4.conf.default.accept_redirects = 0
      net.ipv4.conf.all.send_redirects = 0
      net.ipv4.conf.default.send_redirects = 0
      net.ipv4.conf.all.accept_source_route = 0
      net.ipv4.conf.default.accept_source_route = 0
      net.ipv4.conf.all.log_martians = 1
      net.ipv4.icmp_echo_ignore_broadcasts = 1
      net.ipv4.icmp_ignore_bogus_error_responses = 1
      net.ipv4.tcp_syncookies = 1

      # Disable IPv6 (if not needed)
      net.ipv6.conf.all.disable_ipv6 = 1
      net.ipv6.conf.default.disable_ipv6 = 1

      # Kernel Hardening
      kernel.randomize_va_space = 2
      kernel.kptr_restrict = 2
      kernel.dmesg_restrict = 1
      kernel.yama.ptrace_scope = 1

      # Rootless Podman support
      net.ipv4.ip_unprivileged_port_start = 80
      user.max_user_namespaces = 28633

  # Podman configuration for rootless containers
  - path: /etc/containers/containers.conf.d/podman.conf
    permissions: '0644'
    content: |
      [engine]
      compose_providers = ["podman-compose"]

      [containers]
      label = true

  # Fail2ban SSH configuration
  - path: /etc/fail2ban/jail.local
    permissions: '0644'
    content: |
      [DEFAULT]
      bantime = 3600
      findtime = 600
      maxretry = 3

      [sshd]
      enabled = true
      port = ssh
      filter = sshd
      logpath = /var/log/secure
      maxretry = 3
      bantime = 3600

      [sshd-aggressive]
      enabled = true
      port = ssh
      filter = sshd[mode=aggressive]
      logpath = /var/log/secure
      maxretry = 2
      bantime = 86400

  # Auditd rules for security monitoring
  - path: /etc/audit/rules.d/99-security.rules
    permissions: '0640'
    content: |
      # Monitor authentication files
      -w /etc/passwd -p wa -k identity
      -w /etc/shadow -p wa -k identity
      -w /etc/group -p wa -k identity
      -w /etc/gshadow -p wa -k identity
      -w /etc/sudoers -p wa -k sudoers
      -w /etc/sudoers.d/ -p wa -k sudoers

      # Monitor SSH
      -w /etc/ssh/sshd_config -p wa -k sshd
      -w /etc/ssh/sshd_config.d/ -p wa -k sshd

      # Monitor login/logout
      -w /var/log/lastlog -p wa -k logins
      -w /var/log/faillog -p wa -k logins

      # Monitor container runtime
      -w /usr/bin/podman -p x -k container

  # DNF Automatic - Security updates only
  - path: /etc/dnf/automatic.conf
    permissions: '0644'
    content: |
      [commands]
      upgrade_type = security
      random_sleep = 360
      download_updates = yes
      apply_updates = yes

      [emitters]
      emit_via = stdio

      [email]
      email_from = root@localhost
      email_to = root
      email_host = localhost

#------------------------------------------------------------------------------
# RUN COMMANDS - Post-install configuration
#------------------------------------------------------------------------------
runcmd:
  # Enable lingering for rootless podman (run containers without login)
  - loginctl enable-linger ${admin_username}

  # Apply sysctl settings
  - sysctl --system

  # Restart SSH with new settings
  - systemctl restart sshd

  #---------------------------------------------------------------------------
  # FIREWALL CONFIGURATION - Internal SSH only
  #---------------------------------------------------------------------------
  - systemctl enable --now firewalld
  # Create internal zone for SSH
  - firewall-cmd --permanent --zone=internal --add-source=${internal_network_cidr}
  - firewall-cmd --permanent --zone=internal --add-service=ssh
  # Remove SSH from public zone
  - firewall-cmd --permanent --zone=public --remove-service=ssh || true
  - firewall-cmd --permanent --zone=public --remove-service=dhcpv6-client || true
  - firewall-cmd --permanent --zone=public --remove-service=cockpit || true
  # Block all other incoming traffic
  - firewall-cmd --permanent --set-default-zone=public
  - firewall-cmd --reload

  #---------------------------------------------------------------------------
  # SECURITY SERVICES
  #---------------------------------------------------------------------------
  # Enable fail2ban
  - systemctl enable --now fail2ban

  # Enable auditd
  - systemctl enable --now auditd
  - augenrules --load

  # Enable automatic security updates
  - systemctl enable --now dnf-automatic.timer

  #---------------------------------------------------------------------------
  # DISABLE UNNECESSARY SERVICES
  #---------------------------------------------------------------------------
  - systemctl disable --now rpcbind.socket || true
  - systemctl disable --now rpcbind || true
  - systemctl disable --now cups || true
  - systemctl disable --now avahi-daemon || true
  - systemctl mask rpcbind.socket rpcbind cups avahi-daemon || true

  #---------------------------------------------------------------------------
  # FILESYSTEM HARDENING
  #---------------------------------------------------------------------------
  # Secure /tmp with noexec (add to fstab)
  - |
    if ! grep -q "tmpfs /tmp" /etc/fstab; then
      echo "tmpfs /tmp tmpfs defaults,noexec,nosuid,nodev 0 0" >> /etc/fstab
      mount -o remount /tmp || true
    fi

  # Restrict cron
  - chmod 600 /etc/crontab
  - chmod 700 /etc/cron.d /etc/cron.daily /etc/cron.hourly /etc/cron.monthly /etc/cron.weekly || true

  #---------------------------------------------------------------------------
  # SELINUX - Ensure enforcing mode
  #---------------------------------------------------------------------------
  - setenforce 1 || true
  - sed -i 's/SELINUX=permissive/SELINUX=enforcing/' /etc/selinux/config || true
  - setsebool -P container_manage_cgroup on || true

  #---------------------------------------------------------------------------
  # PREPARE FOR ORACLE APEX DEPLOYMENT
  #---------------------------------------------------------------------------
  # Create deployment directory
  - mkdir -p /opt/oracle-apex
  - chown ${admin_username}:${admin_username} /opt/oracle-apex

  # Create data directory for Oracle DB
  - mkdir -p /data/oracle
  - chown ${admin_username}:${admin_username} /data/oracle

  # Signal cloud-init complete
  - touch /var/lib/cloud/instance/boot-finished

#------------------------------------------------------------------------------
# FINAL MESSAGE
#------------------------------------------------------------------------------
final_message: |
  Oracle APEX VM initialization complete.

  Security hardening applied:
  - SSH: Key-only auth, no root login, rate limiting
  - Firewall: SSH only from internal network (${internal_network_cidr})
  - Fail2ban: SSH brute-force protection enabled
  - Auditd: Security event monitoring active
  - SELinux: Enforcing mode
  - Auto-updates: Security patches auto-applied

  Ready for Oracle APEX deployment.
  SSH as: ${admin_username}@${hostname}

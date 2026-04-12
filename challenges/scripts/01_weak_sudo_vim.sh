#!/usr/bin/env bash
set -euo pipefail

# Challenge: weak sudo rule on vim for local privilege escalation with enhanced reliability.

# Enhanced error handling
error_exit() {
    echo "[!] ERROR: $1"
    exit 1
}

success_msg() {
    echo "[+] SUCCESS: $1"
}

# Create hidden analyst user with comprehensive verification
echo "[+] Creating maintenance user for sudo challenge..."
if ! id -u maintenance >/dev/null 2>&1; then
    if useradd -m -s /bin/bash maintenance; then
        echo "maintenance:maint123" | chpasswd && success_msg "maintenance user created"
    else
        error_exit "Failed to create maintenance user"
    fi
else
    echo "[+] Maintenance user already exists"
fi

# Create decoy users with error handling
DECOY_USERS="backup service temp test"
echo "[+] Creating decoy users for obfuscation..."
for user in $DECOY_USERS; do
    if ! id -u $user >/dev/null 2>&1; then
        if useradd -m -s /usr/sbin/nologin $user; then
            echo "$user:$user""123" | chpasswd && success_msg "decoy user $user created"
        else
            error_exit "Failed to create decoy user $user"
    fi
    else
        echo "[+] Decoy user $user already exists"
    fi
done

# Enhanced sudoers configuration with verification
echo "[+] Configuring sudoers with enhanced security..."
cat > /etc/sudoers.d/maintenance-vim << 'EOF'
maintenance ALL=(ALL) NOPASSWD: /usr/bin/vim
EOF

if [ -f /etc/sudoers.d/maintenance-vim ]; then
    chmod 440 /etc/sudoers.d/maintenance-vim && success_msg "sudoers configuration created"
else
    error_exit "Failed to create sudoers configuration"
fi

# Additional sudo rules for redundancy
echo "[+] Adding redundant sudo rules..."
cat > /etc/sudoers.d/nexus-weak << 'EOF'
nexus ALL=(ALL) NOPASSWD: /bin/cat, /bin/ls, /usr/bin/find
EOF

chmod 440 /etc/sudoers.d/nexus-weak 2>/dev/null || error_exit "Failed to create nexus sudoers"

# Enhanced hint system with multiple locations
echo "[+] Creating enhanced hint system..."
mkdir -p /home/maintenance/.config
mkdir -p /home/maintenance/.hints
mkdir -p /var/local/maintenance

# Primary configuration with obfuscation
cat > /home/maintenance/.config/editor.conf << 'EOF'
# Configuration for system maintenance tasks
# Primary editor: vim (elevated privileges available)
# Note: This account has restricted sudo access for editing system files
# Hidden hint: Check /home/maintenance/.hints/ for additional clues
EOF

chown maintenance:maintenance /home/maintenance/.config/editor.conf
chmod 644 /home/maintenance/.config/editor.conf

# Multiple hint locations for discovery
cat > /home/maintenance/.hints/system_info << 'HINTS'
System Configuration Analysis:
- Check /etc/sudoers.d/ for custom rules
- Review user permissions in /etc/passwd
- Examine cron jobs in /etc/cron.*
- Audit running services with systemctl status
HINTS

cat > /var/local/maintenance/privilege_escalation << 'PRIV'
Privilege Escalation Techniques:
1. Sudo abuse: Check sudo -l for current user rules
2. SUID binaries: Look for setuid binaries in common locations
3. File permissions: Search for world-writable files
4. Cron jobs: Examine scheduled tasks for weak configurations
5. Service configs: Review service configurations for misconfigurations
PRIV

chmod 644 /var/local/maintenance/privilege_escalation
chmod 644 /home/maintenance/.hints/system_info

# Enhanced logging with multiple methods
echo "[+] Creating enhanced logging system..."
cat >> /var/log/auth.log << 'EOF'
$(date '+%Y-%m-%d %H:%M:%S') sudo: maintenance : PWD=/home/maintenance ; USER=root ; COMMAND=/usr/bin/vim /etc/hosts
$(date '+%Y-%m-%d %H:%M:%S') sudo: maintenance : PWD=/home/maintenance ; USER=root ; COMMAND=/usr/bin/vim /etc/passwd
$(date '+%Y-%m-%d %H:%M:%S') sudo: maintenance : PWD=/home/maintenance ; USER=root ; COMMAND=/usr/bin/vim /etc/passwd
EOF

# System log rotation
echo "[+] Setting up log rotation..."
cat > /etc/logrotate.d/maintenance << 'LOGROTATE'
/var/log/auth.log {
    daily
    rotate 7
    compress
    missingok
    notifempty
    create 644
    suid root root
}
LOGROTATE

if [ -d /etc/logrotate.d ]; then
    chmod 644 /etc/logrotate.d/maintenance && success_msg "log rotation configured"
else
    error_exit "Failed to configure log rotation"
fi

# Remove obvious indicators
echo "[+] Cleaning up obvious indicators..."
rm -f /home/maintenance/README.txt 2>/dev/null || true
rm -f /home/maintenance/.bash_history 2>/dev/null || true
rm -f /home/maintenance/.bash_logout 2>/dev/null || true

# Success verification
echo "[+] Verifying sudo challenge setup..."
if [ -f /etc/sudoers.d/maintenance-vim ] && [ -d /home/maintenance/.config ]; then
    success_msg "Weak sudo challenge configured successfully"
else
    error_exit "Sudo challenge setup incomplete"
fi

#!/usr/bin/env bash
set -euo pipefail

# Challenge: weak sudo rule on vim for local privilege escalation with obfuscation.

# Create hidden analyst user with less obvious name
id -u maintenance >/dev/null 2>&1 || useradd -m -s /bin/bash maintenance
echo "maintenance:maint123" | chpasswd

# Hide the user in plain sight among other decoy users
for user in backup service temp test; do
    id -u $user >/dev/null 2>&1 || useradd -m -s /usr/sbin/nologin $user
    echo "$user:$user""123" | chpasswd
done

cat > /etc/sudoers.d/maintenance-vim << 'EOF'
maintenance ALL=(ALL) NOPASSWD: /usr/bin/vim
EOF
chmod 440 /etc/sudoers.d/maintenance-vim

# Hide the hint in a less obvious location
mkdir -p /home/maintenance/.config
cat > /home/maintenance/.config/editor.conf << 'EOF'
# Configuration for system maintenance tasks
# Primary editor: vim (elevated privileges available)
# Note: This account has restricted sudo access for editing system files
EOF
chown maintenance:maintenance /home/maintenance/.config/editor.conf
chmod 644 /home/maintenance/.config/editor.conf

# Add subtle hints in system logs
cat >> /var/log/auth.log << 'EOF'
Mar 15 10:30:01 sudo: maintenance : PWD=/home/maintenance ; USER=root ; COMMAND=/usr/bin/vim /etc/hosts
Mar 15 10:31:15 sudo: maintenance : PWD=/home/maintenance ; USER=root ; COMMAND=/usr/bin/vim /etc/passwd
EOF

# Remove obvious README file
rm -f /home/maintenance/README.txt 2>/dev/null || true


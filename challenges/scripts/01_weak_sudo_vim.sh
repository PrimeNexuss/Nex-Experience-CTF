#!/usr/bin/env bash
set -euo pipefail

# Challenge: weak sudo rule on vim for local privilege escalation.

id -u analyst >/dev/null 2>&1 || useradd -m -s /bin/bash analyst
echo "analyst:analyst123" | chpasswd

cat > /etc/sudoers.d/analyst-vim << 'EOF'
analyst ALL=(ALL) NOPASSWD: /usr/bin/vim
EOF
chmod 440 /etc/sudoers.d/analyst-vim

cat > /home/analyst/README.txt << 'EOF'
Routine maintenance account.
Hint: You can run exactly one editor command via sudo.
EOF
chown analyst:analyst /home/analyst/README.txt
chmod 644 /home/analyst/README.txt


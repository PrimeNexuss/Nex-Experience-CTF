#!/usr/bin/env bash
set -euo pipefail

ok() { printf "[OK] %s\n" "$1"; }
warn() { printf "[WARN] %s\n" "$1"; }
fail() { printf "[FAIL] %s\n" "$1"; exit 1; }

echo "Nex-Experience VM validation"
echo "----------------------------"

# 1) DHCP / networking checks
if ip route | awk '/default/ {found=1} END{exit !found}'; then
  ok "Default route is present (DHCP likely succeeded)."
else
  fail "No default route found. DHCP may have failed."
fi

if ip -4 addr show | awk '/inet / && $2 !~ /^127\./ {found=1} END{exit !found}'; then
  ok "Non-loopback IPv4 address detected."
else
  fail "No non-loopback IPv4 address detected."
fi

# 2) Branding checks
if grep -q "Nex-Experience CTF" /etc/issue; then
  ok "/etc/issue contains Nex-Experience branding."
else
  fail "/etc/issue is missing Nex-Experience branding."
fi

if grep -q "Nex-Experience CTF" /etc/motd; then
  ok "/etc/motd contains Nex-Experience branding."
else
  fail "/etc/motd is missing Nex-Experience branding."
fi

# 3) Flag files + ASCII markers
if [ -f /home/nexus/user.txt ]; then
  ok "User flag file exists at /home/nexus/user.txt."
else
  fail "Missing /home/nexus/user.txt."
fi

if grep -q "N E X U S   F L A G" /home/nexus/user.txt; then
  ok "User flag ASCII heading found."
else
  fail "User flag ASCII heading not found."
fi

if grep -q "_   _" /home/nexus/user.txt; then
  ok "User flag ASCII art body detected."
else
  warn "User flag heading exists but ASCII body marker not detected."
fi

if [ "$(id -u)" -eq 0 ]; then
  if [ -f /root/root.txt ]; then
    ok "Root flag file exists at /root/root.txt."
  else
    fail "Missing /root/root.txt."
  fi

  if grep -q "R O O T   F L A G" /root/root.txt; then
    ok "Root flag ASCII heading found."
  else
    fail "Root flag ASCII heading not found."
  fi

  if grep -q "_____              _" /root/root.txt; then
    ok "Root flag ASCII art body detected."
  else
    warn "Root flag heading exists but ASCII body marker not detected."
  fi
else
  warn "Not running as root; skipping /root/root.txt checks."
fi

echo
ok "Validation complete."


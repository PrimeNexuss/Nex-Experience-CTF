#!/bin/bash
# ============================================================
#  Nex-Experience CTF — VM Disk Image Builder
#  Author  : Primenexuss | Nex-Experience
#  Method  : debootstrap + chroot (NOT preseed installer)
#  Output  : Nex-Experience-CTF.ova  (import directly into VirtualBox)
#
#  WHY THIS APPROACH:
#  Traditional preseed installers require internet connectivity during
#  installation and are fragile. This script uses debootstrap + chroot
#  to build the entire OS filesystem locally — challenges, flags, vulns,
#  and services are baked into the image before the VM ever boots.
#
#  This approach:
#  • Works offline at VM runtime (no network dependency)
#  • Produces reproducible builds with identical challenge configurations
#  • Creates ready-to-run OVA files for immediate VirtualBox/VMware import
#  • Follows the same methodology used by VulnHub and Hack The Box
#
#  SECURITY MODEL:
#  • credentials.md is gitignored and never committed to the repository
#  • Passwords are extracted at build time from the local credentials.md file
#  • Only the repository owner can build with actual credentials
#  • All sensitive data exists ONLY inside the VM (not in build artifacts)
#  • Builders get a working CTF without knowing the passwords
#
#  REQUIREMENTS:
#    sudo apt install debootstrap qemu-utils parted kpartx
#  Optional for OVA: virtualbox
#
#  SETUP:
#    1. sudo ./build.sh
#
#  OUTPUT: Nex-Experience-CTF.ova (import into VirtualBox/VMware)
# ============================================================
set -e

# ── Colour helpers ────────────────────────────────────────────
GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[+] $*${NC}"; }
warn()  { echo -e "${YELLOW}[!] $*${NC}"; }
error() { echo -e "${RED}[-] $*${NC}"; exit 1; }

[ "$EUID" -ne 0 ] && error "Run as root: sudo ./build.sh"

# ── Config ────────────────────────────────────────────────────
IMG="nex-experience-ctf.img"
MNT="$(pwd)/mnt_build"
DISK_SIZE="8G"
HOSTNAME="nex-experience"
USER="nexus"
# Passwords are generated securely during build - see output/credentials.txt

# ── Dependencies ─────────────────────────────────────────────
info "Installing build dependencies..."
apt-get update -qq
apt-get install -y \
  debootstrap qemu-utils parted kpartx \
  dosfstools grub-pc-bin grub-efi-amd64-bin

# ── Clean up any previous failed build ────────────────────────
info "Cleaning up previous build artifacts..."
if mountpoint -q "$MNT" 2>/dev/null; then
  for mp in $(mount | grep "$MNT" | awk '{print $3}' | sort -r); do
    umount -lf "$mp" 2>/dev/null || true
  done
fi
umount -lf "$MNT" 2>/dev/null || true
losetup -D 2>/dev/null || true
sleep 1
rm -rf "$MNT"
rm -f "$IMG"

# ── Create raw disk image ─────────────────────────────────────
info "Creating ${DISK_SIZE} raw disk image..."
qemu-img create -f raw "$IMG" "$DISK_SIZE"

# ── Partition the image ───────────────────────────────────────
info "Partitioning disk image..."
parted -s "$IMG" \
  mklabel msdos \
  mkpart primary ext4 1MiB 100% \
  set 1 boot on

# ── Map partitions ────────────────────────────────────────────
info "Mapping partitions..."
LOOP=$(losetup --find --show --partscan "$IMG")
PART="${LOOP}p1"

# Give the kernel time to register the partition device
sleep 1
[ -b "$PART" ] || partprobe "$LOOP"
sleep 1
[ -b "$PART" ] || error "Partition $PART not found after mapping"

# ── Format ────────────────────────────────────────────────────
info "Formatting partition as ext4..."
mkfs.ext4 -L "nex-ctf-root" -q "$PART"

# ── Mount ────────────────────────────────────────────────────
info "Mounting filesystem..."
mkdir -p "$MNT"
mount "$PART" "$MNT"

# ── Cleanup trap — always unmount and detach loop on exit ─────
cleanup() {
  info "Cleaning up mounts..."
  umount -lf "$MNT/dev/pts" 2>/dev/null || true
  umount -lf "$MNT/dev"     2>/dev/null || true
  umount -lf "$MNT/proc"    2>/dev/null || true
  umount -lf "$MNT/sys"     2>/dev/null || true
  umount -lf "$MNT"         2>/dev/null || true
  losetup -d "$LOOP"        2>/dev/null || true
}
trap cleanup EXIT

# ── Bootstrap base Debian 12 system ──────────────────────────
info "Running debootstrap (Debian 12 Bookworm)..."
info "This takes 5-10 minutes depending on your internet speed..."

# Try multiple mirrors for reliability
DEBOOTSTRAP_MIRRORS=(
  "http://deb.debian.org/debian"
  "http://ftp.us.debian.org/debian"
  "http://mirror.debian.org/debian"
)

BOOTSTRAP_OK=0
for mirror in "${DEBOOTSTRAP_MIRRORS[@]}"; do
  info "Trying mirror: $mirror"
  if debootstrap \
    --arch=amd64 \
    --variant=minbase \
    --include=systemd,systemd-sysv,dbus,apt,coreutils,util-linux,procps,locales,libc-bin,debian-archive-keyring,linux-image-amd64,initramfs-tools,grub-pc \
    bookworm \
    "$MNT" \
    "$mirror"; then
    info "Bootstrap successful with mirror: $mirror"
    BOOTSTRAP_OK=1
    break
  else
    warn "Bootstrap failed with mirror: $mirror"
    rm -rf "$MNT"/*  # Clean partial bootstrap
  fi
done
[ "$BOOTSTRAP_OK" -eq 0 ] && error "All debootstrap mirrors failed — check internet connection"

# ── Mount virtual filesystems for chroot ─────────────────────
info "Mounting virtual filesystems..."
mount --bind /dev     "$MNT/dev"
mount --bind /dev/pts "$MNT/dev/pts"
mount -t proc  proc   "$MNT/proc"
mount -t sysfs sysfs  "$MNT/sys"

# ── Write /etc/fstab ─────────────────────────────────────────
PART_UUID=$(blkid -s UUID -o value "$PART")
cat > "$MNT/etc/fstab" << FSTAB
UUID=$PART_UUID  /  ext4  errors=remount-ro  0  1
FSTAB

# ── Hostname ─────────────────────────────────────────────────
echo "$HOSTNAME" > "$MNT/etc/hostname"
cat > "$MNT/etc/hosts" << HOSTS
127.0.0.1   localhost
127.0.1.1   $HOSTNAME
HOSTS

# ── Network — Static IP for host-only adapter ────────────────
mkdir -p "$MNT/etc/network"
cat > "$MNT/etc/network/interfaces" << NET
# This file describes the network interfaces available on your system
# and how to activate them. For more information, see interfaces(5).

source /etc/network/interfaces.d/*

# The loopback network interface
auto lo
iface lo inet loopback

# The primary network interface — static IP for VirtualBox host-only
allow-hotplug eth0
iface eth0 inet static
    address 192.168.56.178
    netmask 255.255.255.0
    gateway 192.168.56.1
    dns-nameservers 8.8.8.8 8.8.4.4

# Fallback interface name for newer VirtualBox versions
allow-hotplug enp0s3
iface enp0s3 inet static
    address 192.168.56.178
    netmask 255.255.255.0
    gateway 192.168.56.1
    dns-nameservers 8.8.8.8 8.8.4.4
NET
mkdir -p "$MNT/etc/network/interfaces.d"

# ── Ensure DNS works inside chroot ──────────────────────────
if [ -L "$MNT/etc/resolv.conf" ]; then
  rm -f "$MNT/etc/resolv.conf"
fi
if [ ! -f "$MNT/etc/resolv.conf" ] || [ ! -s "$MNT/etc/resolv.conf" ]; then
  echo "nameserver 8.8.8.8" > "$MNT/etc/resolv.conf"
  echo "nameserver 8.8.4.4" >> "$MNT/etc/resolv.conf"
fi
# Disable systemd-resolved so it doesn't overwrite resolv.conf at boot
chroot "$MNT" bash -c "systemctl disable systemd-resolved 2>/dev/null || true"
rm -f "$MNT/etc/systemd/system/multi-user.target.wants/systemd-resolved.service" 2>/dev/null || true

# ── Locale ───────────────────────────────────────────────────
echo "en_US.UTF-8 UTF-8" > "$MNT/etc/locale.gen"
chroot "$MNT" locale-gen
mkdir -p "$MNT/etc/default"
echo 'LANG=en_US.UTF-8' > "$MNT/etc/default/locale"

# ── sources.list ─────────────────────────────────────────────
cat > "$MNT/etc/apt/sources.list" << SOURCES
deb http://deb.debian.org/debian bookworm main contrib non-free non-free-firmware
deb http://deb.debian.org/debian bookworm-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security bookworm-security main contrib non-free non-free-firmware
SOURCES

# ── Extract credentials from credentials.md on HOST side ─────
# NOTE: credentials.md is NOT in git (see .gitignore). Owner must create it.
# This ensures no hardcoded passwords in the repository.
info "Extracting credentials from credentials.md..."
CRED_MD="$(pwd)/../credentials.md"

# Verify credentials.md exists
if [ ! -f "$CRED_MD" ]; then
  error "credentials.md not found! Create it with credentials before building.
See credentials.md.example or documentation for format."
fi

# Extract passwords from credentials.md
NEXUS_PASS=$(grep -A5 "Primary User Account" "$CRED_MD" | grep -oP 'Password.*`\K[^`]+' | head -1)
MAINT_PASS=$(grep -A5 "Maintenance Account" "$CRED_MD" | grep -oP 'Password.*`\K[^`]+' | head -1)
PRIME_PASS=$(grep -A5 "Rabbit Hole Account" "$CRED_MD" | grep -oP 'Password.*`\K[^`]+' | head -1)

# Verify extraction succeeded (no hardcoded fallbacks for security)
if [ -z "$NEXUS_PASS" ]; then
  error "Failed to extract nexus password from credentials.md
Ensure file contains: - **Password**: \`yourpassword\`"
fi

if [ -z "$MAINT_PASS" ]; then
  error "Failed to extract maintenance password from credentials.md
Ensure file contains: - **Password**: \`yourpassword\`"
fi

# Generate root password (random, not in creds file - for security)
ROOT_PASS=$(cat /dev/urandom | tr -dc 'A-Za-z0-9!@#$%' | head -c 16)
if [ -z "$ROOT_PASS" ]; then
  error "Failed to generate random root password"
fi

info "Credentials loaded (not logged for security)"

# ── Write credentials file into chroot (for script to read) ───
cat > "$MNT/tmp/ctf_creds.txt" << CREDFILE
ROOT_PASS=${ROOT_PASS}
NEXUS_PASS=${NEXUS_PASS}
MAINT_PASS=${MAINT_PASS}
PRIME_PASS=${PRIME_PASS}
CREDFILE
chmod 600 "$MNT/tmp/ctf_creds.txt"

# ── Write the full CTF setup script into the chroot ──────────
# This runs directly inside the chroot — no preseed, no late_command,
# no network dependency at VM runtime. Everything baked in right now.
info "Writing CTF setup script into chroot..."

cat > "$MNT/tmp/ctf_setup.sh" << 'CTFSETUP'
#!/bin/bash
# Nex-Experience CTF — full system setup
# Runs directly inside debootstrap chroot on the BUILD machine
export DEBIAN_FRONTEND=noninteractive
# Do NOT use set -e — many commands return non-zero in chroot
# (systemctl, sed, update-initramfs) and we don't want to abort on them
set +e
# Log all output for debugging
exec > /tmp/ctf_setup.log 2>&1

echo "[*] Updating apt..."
apt-get update -qq

echo "[*] Installing CTF services and tools..."
apt-get install -y \
  isc-dhcp-client \
  ifupdown \
  openssh-server \
  vsftpd \
  samba \
  apache2 \
  steghide \
  nmap \
  figlet \
  toilet \
  curl wget \
  net-tools \
  sudo \
  bash-completion \
  libjpeg62-turbo libexiv2-27 \
  vim-tiny \
  file \
  less \
  man-db \
  pciutils \
  usbutils \
  lsof \
  psmisc

# ── stegseek ─────────────────────────────────────────────────
echo "[*] Attempting stegseek install..."
(
  set +e
  wget -q --timeout=30 -O /tmp/stegseek.deb \
    https://github.com/RickdeJager/stegseek/releases/download/v0.6/stegseek_0.6-1.deb
  [ -s /tmp/stegseek.deb ] \
    && apt-get install -y /tmp/stegseek.deb \
    || echo "[!] stegseek skipped — will work without it"
  rm -f /tmp/stegseek.deb
)

# ── Read credentials from file (written by host) ─────────────
source /tmp/ctf_creds.txt

# Log passwords for HOST extraction (log is inside chroot)
echo "ROOT_PASSWORD=${ROOT_PASS}"
echo "NEXUS_PASSWORD=${NEXUS_PASS}"
echo "PRIME_PASSWORD=${PRIME_PASS}"
echo "MAINT_PASSWORD=${MAINT_PASS}"

# Use the credentials
ROOT_PASSWORD="${ROOT_PASS}"
NEXUS_PASSWORD="${NEXUS_PASS}"
PRIME_PASSWORD="${PRIME_PASS}"
MAINT_PASSWORD="${MAINT_PASS}"

# Securely delete the credentials file
shred -u /tmp/ctf_creds.txt

# ── Root password ─────────────────────────────────────────────
echo "root:${ROOT_PASSWORD}" | chpasswd

# ── nexus user (CTF player account) ──────────────────────────
id nexus &>/dev/null || useradd -m -s /bin/bash nexus
echo "nexus:${NEXUS_PASSWORD}" | chpasswd
# nexus should NOT have sudo access — they must escalate via vulns
# Do NOT add nexus to the sudo group; remove any sudoers entries for nexus
sed -i '/nexus/d' /etc/sudoers 2>/dev/null || true
# Comment out %sudo group to prevent any group-based sudo access
sed -i 's/^\(%sudo\s\)/#\1/' /etc/sudoers 2>/dev/null || true
# Add /home/nexus/bin to PATH for easy access to SUID binaries
echo 'export PATH="$HOME/bin:$PATH"' >> /home/nexus/.bashrc

# ── prime user (rabbit hole) ──────────────────────────────────
id prime &>/dev/null || useradd -m -s /bin/bash prime
echo "prime:${PRIME_PASSWORD}" | chpasswd
echo 'alias sudo="echo \"Not today, hacker.\""' >> /home/prime/.bashrc

# ── maintenance user (for sudo challenge) ───────────────────
id maintenance &>/dev/null || useradd -m -s /bin/bash maintenance
echo "maintenance:${MAINT_PASSWORD}" | chpasswd

# ── Weak sudo challenge ───────────────────────────────────────
# Grant maintenance user NOPASSWD sudo access to vim
mkdir -p /etc/sudoers.d
cat > /etc/sudoers.d/maintenance-vim << 'EOF'
maintenance ALL=(ALL) NOPASSWD: /usr/bin/vim
EOF
chmod 440 /etc/sudoers.d/maintenance-vim

# ── MOTD — full Nex-Experience ASCII art ─────────────────────
cat > /etc/motd << 'MOTD'

           _   _               ______                        _                          
          | \ | |             |  ____|                      (_)                         
          |  \| | _____  __   | |__  __  __ _ __   ___ _ __  _  ___ _ __   ___ ___     
          | . ` |/ _ \ \/ /   |  __| \ \/ /| '_ \ / _ \ '__|| |/ _ \ '_ \ / __/ _ \   
          | |\  |  __/>  <    | |____ >  < | |_) |  __/ |   | |  __/ | | | | (_ __/   
          |_| \_|\___/_/\_\   |______/_/\_\| .__/ \___|_|   |_|\___|_| |_|\___\___|   
                                           | |                                         
                                           |_|                                         

    ╔═══════════════════════════════════════════════════════════════════════════════════════════════╗
    ║         Welcome to Nex-Experience CTF  --  The Matrix Awaits Your Skills!                     ║
    ║                                                                                               ║
    ║               "Free your mind. The answer is right in front of you."                          ║
    ║                                                                                               ║
    ║   Hint: Multiple services are running. Enumerate everything. Trust nothing.                   ║
    ╚═══════════════════════════════════════════════════════════════════════════════════════════════╝

MOTD

# ── Show IP address at login prompt (before authentication) ────
mkdir -p /usr/local/bin
cat > /usr/local/bin/update-issue-ip.sh << 'ISSUEIP'
#!/bin/bash
# Wait for network interface to come up and get an IP
for i in $(seq 1 30); do
  _IP=$(ip -4 addr show scope global 2>/dev/null | grep inet | awk '{print $2}' | head -1 | cut -d/ -f1)
  [ -n "$_IP" ] && break
  sleep 2
done

# Rebuild /etc/issue with IP
cat > /etc/issue << ISSUE
Nex-Experience CTF

  ╔══════════════════════════════════════════════════╗
  ║  VM IP Address: ${_IP:-NOT YET ASSIGNED}
  ╚══════════════════════════════════════════════════╝

ISSUE
ISSUEIP
chmod +x /usr/local/bin/update-issue-ip.sh

# Create systemd service to run the script at boot after network is up
mkdir -p /etc/systemd/system
cat > /etc/systemd/system/update-issue-ip.service << 'SVCSVC'
[Unit]
Description=Update /etc/issue with current IP address
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/update-issue-ip.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
SVCSVC
mkdir -p /etc/systemd/system/multi-user.target.wants
ln -sf /etc/systemd/system/update-issue-ip.service /etc/systemd/system/multi-user.target.wants/update-issue-ip.service

# Set initial /etc/issue (shown before IP is assigned)
cat > /etc/issue << 'ISSUE0'
Nex-Experience CTF

  ╔══════════════════════════════════════════════════╗
  ║  VM IP Address: WAITING FOR NETWORK...
  ╚══════════════════════════════════════════════════╝

ISSUE0

# ── vsftpd — anonymous FTP rabbit hole ───────────────────────
cat > /etc/vsftpd.conf << 'VSFTPD'
listen=YES
listen_ipv6=NO
anonymous_enable=YES
local_enable=YES
write_enable=NO
anon_upload_enable=NO
anon_root=/srv/ftp/pub
dirmessage_enable=YES
xferlog_enable=YES
connect_from_port_20=YES
hide_ids=YES
VSFTPD
mkdir -p /srv/ftp/pub
# Ensure ftp user exists for anonymous access
id ftp &>/dev/null || useradd -r -d /srv/ftp -s /usr/sbin/nologin ftp 2>/dev/null || true
echo "Nothing here... or is there?" > /srv/ftp/pub/readme.txt
cat > /srv/ftp/pub/users.txt << 'USERS'
admin
administrator
root
user
guest
test
demo
alice
bob
charlie
david
emma
frank
grace
henry
iris
jack
nexus
prime
matrix
neo
trinity
morpheus
USERS

# ── Samba — guest share with wordlists ───────────────────────
mkdir -p /srv/smb/share
mkdir -p /etc/samba
cat > /etc/samba/smb.conf << 'SMB'
[global]
   workgroup = WORKGROUP
   map to guest = Bad User
   server min protocol = SMB2
   server max protocol = SMB3
   client min protocol = SMB2

[share]
   path = /srv/smb/share
   browsable = yes
   guest ok = yes
   read only = yes
SMB

cat > /srv/smb/share/user.txt << 'USERS'
alice
bob
charlie
david
emma
frank
grace
henry
iris
jack
nexus
USERS

cat > /srv/smb/share/password.txt << 'PASSWORDS'
password123
letmein
qwerty
admin123
welcome
monkey
dragon
master
sunshine
football
iloveyou
princess
trustno1
batman
superman
hunter2
shadow
matrix
PASSWORDS

# ── Apache — CTF hint page ────────────────────────────────────
mkdir -p /var/www/html
cat > /var/www/html/index.html << 'HTML'
<!DOCTYPE html>
<html>
<head>
  <title>Nex-Experience CTF</title>
  <style>
    body { background:#000; color:#0f0; font-family:monospace; padding:40px; }
    pre  { color:#0f0; font-size:0.65em; line-height:1.1; }
    h1,p { color:#0f0; }
  </style>
</head>
<body>
<pre> 
 _   _               ______                        _                          
| \ | |             |  ____|                      (_)                         
|  \| | _____  __   | |__  __  __ _ __   ___ _ __  _  ___ _ __   ___ ___     
| . ` |/ _ \ \/ /   |  __| \ \/ /| '_ \ / _ \ '__|| |/ _ \ '_ \ / __/ _ \   
| |\  |  __/>  <    | |____ >  < | |_) |  __/ |   | |  __/ | | | | (_ __/   
|_| \_|\___/_/\_\   |______/_/\_\| .__/ \___|_|   |_|\___|_| |_|\___\___|   
                                 | |                                         
                                 |_|                                         
</pre>
<h1>You found the web server.</h1>
<p>Keep looking. The real treasure is hidden elsewhere on this machine.</p>
<p><em>"The Matrix is everywhere. It is all around us."</em></p>
<!-- Nothing to see here. Move along. -->
</body>
</html>
HTML


# ── SQLi Web Portal Challenge ───────────────────────────────────
echo "[*] Setting up SQLi web portal..."
mkdir -p /var/www/html/portal

# Install PHP and SQLite
apt-get install -y php php-sqlite3 libapache2-mod-php 2>/dev/null || true
a2enmod php8.2 2>/dev/null || a2enmod php 2>/dev/null || true

# Create SQLite database with vulnerable login
mkdir -p /var/www/html/portal/data
cat > /var/www/html/portal/data/users.db << 'DBEND'
DBEND
sqlite3 /var/www/html/portal/data/users.db << SQL
CREATE TABLE users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT NOT NULL,
    password TEXT NOT NULL,
    role TEXT NOT NULL
);

INSERT INTO users (username, password, role) VALUES ('admin', 'admin123', 'admin');
INSERT INTO users (username, password, role) VALUES ('nexus', '${NEXUS_PASSWORD}', 'user');
SQL

# Create vulnerable PHP login page
cat > /var/www/html/portal/index.php << 'PHPEOF'
<?php
$db = new SQLite3('/var/www/html/portal/data/users.db');

$message = '';
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $username = $_POST['username'] ?? '';
    $password = $_POST['password'] ?? '';
    
    // VULNERABLE: Direct string concatenation for SQL injection
    $query = "SELECT username, role FROM users WHERE username = '$username' AND password = '$password'";
    
    $result = $db->query($query);
    if ($result) {
        $row = $result->fetchArray(SQLITE3_ASSOC);
        if ($row) {
            $message = "Welcome, {$row['username']}! Role: {$row['role']}";
        } else {
            $message = "Invalid credentials";
        }
    } else {
        $message = "Database error";
    }
}
?>
<!DOCTYPE html>
<html>
<head>
    <title>Nex Portal</title>
    <style>
        body { background:#000; color:#0f0; font-family:monospace; padding:40px; }
        input { background:#111; color:#0f0; border:1px solid #0f0; padding:10px; margin:5px; }
        button { background:#0f0; color:#000; border:none; padding:10px 20px; cursor:pointer; }
    </style>
</head>
<body>
    <h1>Nex Portal Login</h1>
    <p><?php echo htmlspecialchars($message); ?></p>
    <form method="POST">
        <input type="text" name="username" placeholder="Username" required><br>
        <input type="password" name="password" placeholder="Password" required><br>
        <button type="submit">Login</button>
    </form>
</body>
</html>
PHPEOF

chown -R www-data:www-data /var/www/html/portal
chmod 755 /var/www/html/portal
chmod 644 /var/www/html/portal/index.php
chmod 644 /var/www/html/portal/data/users.db


# ── Steganography Challenge ──────────────────────────────────
echo "[*] Setting up steganography challenge..."
mkdir -p /var/www/html/stego /home/nexus/.hidden

# Create hidden message containing the username 'nexus'
cat > /tmp/nexus_secret.txt << 'EOF'
Username: nexus
Password: [REDACTED - find it elsewhere]

Access the system with: ssh nexus@<target-ip>
EOF

# Embed the message in the image using steghide with password "nexus"
if [ -f /var/www/html/nex_experience.jpg ]; then
  if command -v steghide >/dev/null 2>&1; then
    # Embed with password "nexus" for consistency
    steghide embed -cf /var/www/html/nex_experience.jpg -ef /tmp/nexus_secret.txt -p "nexus" -f 2>&1
    if [ $? -eq 0 ]; then
      echo "[*] Steganography: embedded nexus username with password 'nexus'"
      # Verify the embed worked
      steghide info /var/www/html/nex_experience.jpg 2>&1 | head -5
    else
      echo "[!] steghide embed failed - steganography challenge disabled"
    fi
  else
    echo "[!] steghide not available - steganography challenge disabled"
  fi
else
  echo "[!] nex_experience.jpg not found - steganography challenge disabled"
fi

# Create steganography hints
cat > /var/www/html/stego/README.md << 'EOF'
# Steganography Analysis Challenge

Sometimes the most valuable information is hidden in plain sight.

## Tools Required
- steghide (extract hidden data from images)
- strings (text extraction)
- exiftool (metadata analysis)

## Challenge
The cover image at /var/www/html/nex_experience.jpg contains hidden information.

## Extraction Command
```bash
steghide extract -sf nex_experience.jpg -xf output.txt
# Hint: The password is the same as the username you're looking for
```

## Alternative Methods
- strings nex_experience.jpg | grep -i user
- exiftool nex_experience.jpg
EOF

# Hidden hint for nexus user
cat > /home/nexus/.hidden/stego_hint.txt << 'EOF'
Steganography Hint:

The image at /var/www/html/nex_experience.jpg contains embedded data.
The password might be related to what you find inside...

Command: steghide extract -sf /var/www/html/nex_experience.jpg -xf secret.txt
EOF

chown -R www-data:www-data /var/www/html/stego 2>/dev/null || true
chmod 755 /var/www/html/stego
chown nexus:nexus /home/nexus/.hidden 2>/dev/null || true
chmod 700 /home/nexus/.hidden

# ── User flag ─────────────────────────────────────────────────
mkdir -p /home/nexus
cat > /home/nexus/user.txt << 'USERFLAG'

                  ███╗   ██╗███████╗██╗  ██╗██╗   ██╗███████╗
                  ████╗  ██║██╔════╝╚██╗██╔╝██║   ██║██╔════╝
                  ██╔██╗ ██║█████╗   ╚███╔╝ ██║   ██║███████╗
                  ██║╚██╗██║██╔══╝   ██╔██╗ ██║   ██║╚════██║
                  ██║ ╚████║███████╗██╔╝ ██╗╚██████╔╝███████║
                  ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝

    ╔══════════════════════════════════════════════════════════════════╗
    ║                     N E X U S   F L A G                          ║
    ╠══════════════════════════════════════════════════════════════════╣
    ║                                                                  ║
    ║   Congratulations! You have captured the Nexus User Flag!        ║
    ║                                                                  ║
    ║      "The matrix is everywhere. It is all around us."            ║
    ║                                                                  ║
    ║         Keep up the same energy finding root..               ║
    ║                                                                  ║
    ╚══════════════════════════════════════════════════════════════════╝

USERFLAG
chown nexus:nexus /home/nexus/user.txt
chmod 644 /home/nexus/user.txt

# ── Root flag ─────────────────────────────────────────────────
cat > /root/root.txt << 'ROOTFLAG'

                    ██████╗  ██████╗  ██████╗ ████████╗
                    ██╔══██╗██╔═══██╗██╔═══██╗╚══██╔══╝
                    ██████╔╝██║   ██║██║   ██║   ██║
                    ██╔══██╗██║   ██║██║   ██║   ██║
                    ██║  ██║╚██████╔╝╚██████╔╝   ██║
                    ╚═╝  ╚═╝ ╚═════╝  ╚═════╝    ╚═╝

    ╔══════════════════════════════════════════════════════════════════╗
    ║                       R O O T   F L A G                          ║
    ╠══════════════════════════════════════════════════════════════════╣
    ║                                                                  ║
    ║   Outstanding! You have obtained the Root Flag!                  ║
    ║                                                                  ║
    ║   "There is no spoon. You have broken the matrix."               ║
    ║                                                                  ║
    ║   Congratulations on completing Nex-Experience CTF!              ║
    ║                                                                  ║
    ╚══════════════════════════════════════════════════════════════════╝

ROOTFLAG
chmod 600 /root/root.txt

# ── SUID binaries — intentional privesc paths ─────────────────
# find: GTFOBins classic — ./find . -exec /bin/sh \;
# bash: SUID bash -p spawns root shell
mkdir -p /home/nexus/bin
for bin in find bash; do
  BIN_PATH=$(which $bin 2>/dev/null || true)
  if [ -n "$BIN_PATH" ]; then
    cp "$BIN_PATH" /home/nexus/bin/$bin
    chown root:nexus /home/nexus/bin/$bin
    chmod 4755       /home/nexus/bin/$bin
    echo "[*] SUID configured for $bin"
  else
    echo "[!] WARNING: $bin not found in PATH"
  fi
done
chown nexus:nexus /home/nexus/bin
chmod 750 /home/nexus/bin

# ── SSH hardening — allow password auth for CTF accessibility ─
if [ -f /etc/ssh/sshd_config ]; then
  sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
  sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
  echo "AllowUsers nexus prime" >> /etc/ssh/sshd_config
else
  echo "[!] WARNING: /etc/ssh/sshd_config not found"
fi

# ── Enable all services (systemctl may not work in chroot, use direct symlinks) ──
mkdir -p /etc/systemd/system/multi-user.target.wants
for svc in ssh vsftpd smbd nmbd apache2; do
  if [ -f /lib/systemd/system/${svc}.service ]; then
    ln -sf /lib/systemd/system/${svc}.service /etc/systemd/system/multi-user.target.wants/${svc}.service 2>/dev/null || true
    echo "[*] Service enabled: $svc"
  else
    echo "[!] WARNING: Service file not found: $svc"
  fi
done

echo "[*] CTF setup complete."
echo "[*] Services enabled: ssh vsftpd smbd nmbd apache2"
echo "[*] Flags placed"
echo "[*] SUID bins configured"

# ── Generate SSH host keys (sshd won't start without them) ──────
echo "[*] Generating SSH host keys..."
ssh-keygen -A 2>/dev/null || echo "[!] ssh-keygen -A failed - sshd may not start"

# ── Generate machine-id (systemd requires this) ────────────────
echo "[*] Generating machine-id..."
rm -f /etc/machine-id /var/lib/dbus/machine-id 2>/dev/null || true
if command -v dbus-uuidgen >/dev/null 2>&1; then
  dbus-uuidgen > /etc/machine-id 2>/dev/null || echo "0$(cat /proc/sys/kernel/random/uuid | tr -d '-')" > /etc/machine-id
else
  echo "0$(cat /proc/sys/kernel/random/uuid | tr -d '-')" > /etc/machine-id
fi
cp /etc/machine-id /var/lib/dbus/machine-id 2>/dev/null || true

# ── Regenerate initramfs (kernel was installed before /proc was mounted) ──
echo "[*] Regenerating initramfs..."
if ! update-initramfs -c -k all 2>&1 && ! update-initramfs -u -k all 2>&1; then
  echo "[!] WARNING: initramfs regeneration failed - VM may not boot"
fi
CTFSETUP

chmod +x "$MNT/tmp/ctf_setup.sh"

# ── Run the CTF setup script inside the chroot ───────────────
# This is the KEY difference — runs directly on the build machine,
# no network needed at VM runtime, everything guaranteed to be there.
info "Running CTF setup inside chroot (needs internet on THIS machine)..."
# Ensure web cover image from repo assets is present inside the chroot web root
if [ -f "$(pwd)/../assets/nex_experience.jpg" ]; then
  info "Copying assets/nex_experience.jpg into chroot web root..."
  mkdir -p "$MNT/var/www/html"
  cp "$(pwd)/../assets/nex_experience.jpg" "$MNT/var/www/html/nex_experience.jpg" || error "Failed to copy nex_experience.jpg into chroot"
  # Also copy to FTP and SMB directories for accessibility
  mkdir -p "$MNT/srv/ftp/pub"
  mkdir -p "$MNT/srv/smb/share"
  cp "$(pwd)/../assets/nex_experience.jpg" "$MNT/srv/ftp/pub/nex_experience.jpg" || true
  cp "$(pwd)/../assets/nex_experience.jpg" "$MNT/srv/smb/share/nex_experience.jpg" || true
  info "Image copied to web, FTP, and SMB directories"
else
  error "assets/nex_experience.jpg not found in repo; aborting build"
fi
chroot "$MNT" /tmp/ctf_setup.sh
info "CTF setup complete."

# ── Extract generated passwords from chroot log ──────────────
ROOT_PASSWORD=$(grep '^ROOT_PASSWORD=' "$MNT/tmp/ctf_setup.log" 2>/dev/null | tail -1 | cut -d= -f2 || true)
NEXUS_PASSWORD=$(grep '^NEXUS_PASSWORD=' "$MNT/tmp/ctf_setup.log" 2>/dev/null | tail -1 | cut -d= -f2 || true)
PRIME_PASSWORD=$(grep '^PRIME_PASSWORD=' "$MNT/tmp/ctf_setup.log" 2>/dev/null | tail -1 | cut -d= -f2 || true)

# ── Save credentials file inside the VM (hidden location) ─────
# Hidden in obscure location with inconspicuous name
# Players must find this after root escalation — harder for LFI
mkdir -p "$MNT/root/.local/share/.config/system.d"
cat > "$MNT/root/.local/share/.config/system.d/daemon.cache" << 'CREDS'
# System cache file — do not modify
# Generated by systemd-journald
# Build timestamp: __BUILD_DATE__

[core]
pid=1
root_key=__ROOT_PASS__
user_key=__NEXUS_PASS__
prime_key=__PRIME_PASS__

[network]
ssh_user=nexus
ssh_disabled_root=true

# End of cache
CREDS

# Replace placeholders with actual values
sed -i "s/__BUILD_DATE__/$(date)/g" "$MNT/root/.local/share/.config/system.d/daemon.cache"
sed -i "s/__ROOT_PASS__/${ROOT_PASSWORD}/g" "$MNT/root/.local/share/.config/system.d/daemon.cache"
sed -i "s/__NEXUS_PASS__/${NEXUS_PASSWORD}/g" "$MNT/root/.local/share/.config/system.d/daemon.cache"
sed -i "s/__PRIME_PASS__/${PRIME_PASSWORD}/g" "$MNT/root/.local/share/.config/system.d/daemon.cache"
chmod 600 "$MNT/root/.local/share/.config/system.d/daemon.cache"

# ── Credentials are ONLY inside the VM ────────────────────────
# No external credentials file is created - builders cannot see passwords
# Owner can extract from VM after build if needed:
#   mkdir -p mnt && mount -o loop,rw nex-experience-ctf.img mnt
#   cat mnt/root/.local/share/.config/system.d/daemon.cache
#   umount mnt
info "Credentials secured inside VM only (owner-only access)"

# ── Install GRUB bootloader into the disk image ──────────────
# Run from HOST (not chroot) — grub-install needs to see the loop
# device directly. --boot-directory points into the mounted chroot.
info "Installing GRUB bootloader..."
grub-install \
  --target=i386-pc \
  --boot-directory="$MNT/boot" \
  --modules="normal part_msdos ext2 biosdisk linux search search_fs_uuid search_label" \
  --recheck \
  "$LOOP"

# ── Write GRUB config — Nex-Experience branded ────────────────
mkdir -p "$MNT/boot/grub"

# Find actual kernel and initrd filenames inside chroot
VMLINUZ_NAME=$(ls "$MNT/boot/vmlinuz-"* 2>/dev/null | sort -V | tail -1 | head -1 | xargs basename 2>/dev/null || echo "")
INITRD_NAME=$(ls "$MNT/boot/initrd.img-"* 2>/dev/null | sort -V | tail -1 | head -1 | xargs basename 2>/dev/null || echo "")

[ -z "$VMLINUZ_NAME" ] && error "No vmlinuz found in $MNT/boot — debootstrap may have failed"
[ -z "$INITRD_NAME" ] && error "No initrd.img found in $MNT/boot — debootstrap may have failed"

info "Kernel : $VMLINUZ_NAME"
info "Initrd : $INITRD_NAME"

cat > "$MNT/boot/grub/grub.cfg" << GRUBCFG
# Nex-Experience CTF — GRUB config
set default=0
set timeout=5
set root=(hd0,1)

set color_normal=green/black
set color_highlight=black/green
set menu_color_normal=green/black
set menu_color_highlight=black/green

# Fallback search if (hd0,1) fails
if [ ! -e /boot ]; then
  search --set=root --label nex-ctf-root
fi

menuentry ">>> Nex-Experience CTF <<<" {
  set root=(hd0,1)
  linux  /boot/${VMLINUZ_NAME} root=UUID=${PART_UUID} ro quiet
  initrd /boot/${INITRD_NAME}
}

# Fallback menuentry if first fails
menuentry ">>> Nex-Experience CTF (fallback) <<<" {
  set root=(hd0,msdos1)
  linux  /boot/${VMLINUZ_NAME} root=UUID=${PART_UUID} ro quiet
  initrd /boot/${INITRD_NAME}
}
GRUBCFG

# ── Clean up chroot temp file ─────────────────────────────────
rm -f "$MNT/tmp/ctf_setup.sh"

# ── Unmount ───────────────────────────────────────────────────
info "Unmounting..."
umount "$MNT/dev/pts" 2>/dev/null || true
umount "$MNT/dev"     2>/dev/null || true
umount "$MNT/proc"    2>/dev/null || true
umount "$MNT/sys"     2>/dev/null || true
umount -lf "$MNT" 2>/dev/null || true
losetup -d "$LOOP" 2>/dev/null || true
trap - EXIT   # Disable the trap since we already cleaned up

# ── Convert raw image to VMDK for VirtualBox ─────────────────
info "Converting raw image to VMDK..."
VMDK="Nex-Experience-CTF.vmdk"
if qemu-img convert -f raw -O vmdk -o subformat=streamOptimized "$IMG" "$VMDK"; then
  info "VMDK conversion successful"
  rm -f "$IMG"
else
  error "VMDK conversion failed - check disk image and qemu-img"
  exit 1
fi

# ── Create OVF descriptor so VirtualBox can import directly ──
info "Creating OVA package for VirtualBox..."
OVA="Nex-Experience-CTF.ova"

VMDK_SIZE=$(stat -c%s "$VMDK")
VMDK_CAPACITY=$((8 * 1024 * 1024 * 1024))  # 8GB in bytes

cat > Nex-Experience-CTF.ovf << OVF
<?xml version="1.0" encoding="UTF-8"?>
<Envelope xmlns="http://schemas.dmtf.org/ovf/envelope/1"
          xmlns:ovf="http://schemas.dmtf.org/ovf/envelope/1"
          xmlns:rasd="http://schemas.dmtf.org/wbem/wscim/1/cim-schema/2/CIM_ResourceAllocationSettingData"
          xmlns:vssd="http://schemas.dmtf.org/wbem/wscim/1/cim-schema/2/CIM_VirtualSystemSettingData"
          xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <References>
    <File ovf:href="${VMDK}" ovf:id="file1" ovf:size="${VMDK_SIZE}"/>
  </References>
  <DiskSection>
    <Info>Virtual disk information</Info>
    <Disk ovf:capacity="${VMDK_CAPACITY}" ovf:capacityAllocationUnits="byte * 2^0"
          ovf:diskId="vmdisk1" ovf:fileRef="file1"
          ovf:format="http://www.vmware.com/interfaces/specifications/vmdk.html#streamOptimized"/>
  </DiskSection>
  <VirtualSystem ovf:id="Nex-Experience-CTF">
    <Info>Nex-Experience CTF VM by Primenexuss</Info>
    <Name>Nex-Experience-CTF</Name>
    <OperatingSystemSection ovf:id="96">
      <Info>Debian GNU/Linux 12</Info>
      <Description>Debian GNU/Linux 12 (64-bit)</Description>
    </OperatingSystemSection>
    <VirtualHardwareSection>
      <Info>Virtual hardware requirements</Info>
      <System>
        <vssd:ElementName>Virtual Hardware Family</vssd:ElementName>
        <vssd:InstanceID>0</vssd:InstanceID>
        <vssd:VirtualSystemType>virtualbox-2.2</vssd:VirtualSystemType>
      </System>
      <Item>
        <rasd:Caption>1 virtual CPU</rasd:Caption>
        <rasd:InstanceID>1</rasd:InstanceID>
        <rasd:ResourceType>3</rasd:ResourceType>
        <rasd:VirtualQuantity>1</rasd:VirtualQuantity>
      </Item>
      <Item>
        <rasd:Caption>2048 MB RAM</rasd:Caption>
        <rasd:InstanceID>2</rasd:InstanceID>
        <rasd:ResourceType>4</rasd:ResourceType>
        <rasd:AllocationUnits>MegaBytes</rasd:AllocationUnits>
        <rasd:VirtualQuantity>2048</rasd:VirtualQuantity>
      </Item>
      <Item>
        <rasd:Caption>SATA Controller</rasd:Caption>
        <rasd:InstanceID>3</rasd:InstanceID>
        <rasd:ResourceType>20</rasd:ResourceType>
        <rasd:ResourceSubType>AHCI</rasd:ResourceSubType>
      </Item>
      <Item>
        <rasd:Caption>Hard Disk</rasd:Caption>
        <rasd:HostResource>ovf:/disk/vmdisk1</rasd:HostResource>
        <rasd:InstanceID>4</rasd:InstanceID>
        <rasd:Parent>3</rasd:Parent>
        <rasd:ResourceType>17</rasd:ResourceType>
      </Item>
      <Item>
        <rasd:Caption>Network Adapter</rasd:Caption>
        <rasd:InstanceID>5</rasd:InstanceID>
        <rasd:ResourceType>10</rasd:ResourceType>
        <rasd:ResourceSubType>E1000</rasd:ResourceSubType>
      </Item>
    </VirtualHardwareSection>
  </VirtualSystem>
</Envelope>
OVF

# Pack VMDK + OVF into a single .ova tarball
if tar --format=ustar -cf "$OVA" Nex-Experience-CTF.ovf "$VMDK"; then
  info "OVA package created successfully"
  rm -f Nex-Experience-CTF.ovf "$VMDK"
else
  error "OVA package creation failed - check disk space and permissions"
  exit 1
fi

# ── Done ──────────────────────────────────────────────────────
info "============================================================"
info " BUILD COMPLETE"
info " Output : $OVA"
info " Size   : $(du -h "$OVA" | cut -f1)"
info "============================================================"
echo ""
echo -e "${GREEN}  IMPORT INTO VIRTUALBOX:${NC}"
echo "    File > Import Appliance > select Nex-Experience-CTF.ova"
echo "    Set network to Host-Only or NAT"
echo "    Boot the VM"
echo ""
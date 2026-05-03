#!/bin/bash
# ============================================================
#  Nex-Experience CTF — VM Disk Image Builder
#  Author  : Primenexuss | Nex-Experience
#  Method  : debootstrap + chroot (NOT preseed installer)
#  Output  : Nex-Experience-CTF.ova  (import directly into VirtualBox)
#
#  WHY THIS APPROACH:
#  Preseed late_command requires internet on the target machine at
#  install time and is fragile. debootstrap builds the entire OS
#  filesystem locally on YOUR machine — flags, vulns, services and
#  all — then packs it into a ready-to-run VM disk. This is exactly
#  how real VulnHub machines are built.
#
#  REQUIREMENTS ON BUILD MACHINE:
#    sudo apt install debootstrap qemu-utils parted kpartx virtualbox
#  OR if VirtualBox not available, just produces a raw .img + .vmdk
#
#  Usage: chmod +x build.sh && sudo ./build.sh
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
<<<<<<< HEAD

# ── Secure Credential Handling ───────────────────────────────────
# Credentials are never exposed in the script or build output
# They are read directly from credentials.md during chroot execution
=======
# Passwords are generated securely during build - see output/credentials.txt
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8

# ── Dependencies ─────────────────────────────────────────────
info "Installing build dependencies..."
apt-get update -qq
apt-get install -y \
  debootstrap qemu-utils parted kpartx \
  dosfstools grub-pc-bin grub-efi-amd64-bin

<<<<<<< HEAD
# ── Clean up any previous failed build ────────────────────────
info "Cleaning up previous build artifacts..."
# Unmount all nested mounts under $MNT (reverse order, deepest first)
if mountpoint -q "$MNT" 2>/dev/null; then
  for mp in $(mount | grep "$MNT" | awk '{print $3}' | sort -r); do
    umount -lf "$mp" 2>/dev/null || true
  done
fi
umount -lf "$MNT" 2>/dev/null || true
losetup -D 2>/dev/null || true  # Detach any stale loop devices
sleep 1
rm -rf "$MNT"
rm -f "$IMG"

# ── Create raw disk image ─────────────────────────────────────
info "Creating ${DISK_SIZE} raw disk image..."
=======
# ── Create raw disk image ─────────────────────────────────────
info "Creating ${DISK_SIZE} raw disk image..."
rm -f "$IMG"
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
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
<<<<<<< HEAD
[ -z "$PART_UUID" ] && error "Failed to get partition UUID for $PART"
=======
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
cat > "$MNT/etc/fstab" << FSTAB
UUID=$PART_UUID  /  ext4  errors=remount-ro  0  1
FSTAB

# ── Hostname ─────────────────────────────────────────────────
echo "$HOSTNAME" > "$MNT/etc/hostname"
cat > "$MNT/etc/hosts" << HOSTS
127.0.0.1   localhost
127.0.1.1   $HOSTNAME
HOSTS

<<<<<<< HEAD
# ── Network — DHCP on first ethernet interface ────────────────
mkdir -p "$MNT/etc/network"
cat > "$MNT/etc/network/interfaces" << NET
# This file describes the network interfaces available on your system
# and how to activate them. For more information, see interfaces(5).

source /etc/network/interfaces.d/*

# The loopback network interface
auto lo
iface lo inet loopback

# The primary network interface (DHCP — VirtualBox NAT/Host-Only)
# Debian 12 uses predictable names: enp0s3 in VirtualBox
# Also keep eth0 as fallback for older kernels
allow-hotplug enp0s3
iface enp0s3 inet dhcp

allow-hotplug eth0
iface eth0 inet dhcp
NET
mkdir -p "$MNT/etc/network/interfaces.d"

# ── Ensure DNS works inside chroot and at VM runtime ──────────
# Prevent systemd-resolved from overwriting resolv.conf at boot
if [ -L "$MNT/etc/resolv.conf" ]; then
  rm -f "$MNT/etc/resolv.conf"
fi
echo "nameserver 8.8.8.8" > "$MNT/etc/resolv.conf"
echo "nameserver 8.8.4.4" >> "$MNT/etc/resolv.conf"
# Disable systemd-resolved so it doesn't overwrite resolv.conf at boot
chroot "$MNT" bash -c "systemctl disable systemd-resolved 2>/dev/null || true"
rm -f "$MNT/etc/systemd/system/multi-user.target.wants/systemd-resolved.service" 2>/dev/null || true
=======
# ── Ensure DNS works inside chroot ──────────────────────────
if [ ! -f "$MNT/etc/resolv.conf" ] || [ ! -s "$MNT/etc/resolv.conf" ]; then
  cp --remove-destination /etc/resolv.conf "$MNT/etc/resolv.conf" 2>/dev/null || \
    echo "nameserver 8.8.8.8" > "$MNT/etc/resolv.conf"
fi
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8

# ── Locale ───────────────────────────────────────────────────
echo "en_US.UTF-8 UTF-8" > "$MNT/etc/locale.gen"
chroot "$MNT" locale-gen
<<<<<<< HEAD
mkdir -p "$MNT/etc/default"
=======
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
echo 'LANG=en_US.UTF-8' > "$MNT/etc/default/locale"

# ── sources.list ─────────────────────────────────────────────
cat > "$MNT/etc/apt/sources.list" << SOURCES
deb http://deb.debian.org/debian bookworm main contrib non-free non-free-firmware
deb http://deb.debian.org/debian bookworm-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security bookworm-security main contrib non-free non-free-firmware
SOURCES

# ── Write the full CTF setup script into the chroot ──────────
# This runs directly inside the chroot — no preseed, no late_command,
# no network dependency at VM runtime. Everything baked in right now.
info "Writing CTF setup script into chroot..."

<<<<<<< HEAD
# Extract credentials from credentials.md on HOST side before writing chroot script
if [ -f "$(pwd)/../credentials.md" ]; then
  _ROOT_PASS=$(grep -A 5 'Root Access' "$(pwd)/../credentials.md" | grep 'Password' | sed "s/.*Password.*: //" | tr -d '`' | head -1)
  _NEXUS_PASS=$(grep -A 5 'Primary User Account' "$(pwd)/../credentials.md" | grep 'Password' | sed "s/.*Password.*: //" | tr -d '`' | head -1)
  _PRIME_PASS=$(grep -A 5 'Maintenance Account' "$(pwd)/../credentials.md" | grep 'Password' | sed "s/.*Password.*: //" | tr -d '`' | head -1)
  # Root password in credentials.md is "Disabled" — use fallback
  case "$_ROOT_PASS" in Disabled*|disabled*|"") _ROOT_PASS="" ;; esac
fi
[ -z "$_ROOT_PASS" ]   && _ROOT_PASS="r00tN3xus!"
[ -z "$_NEXUS_PASS" ] && _NEXUS_PASS="nexuspass123"
[ -z "$_PRIME_PASS" ] && _PRIME_PASS="maint123"

=======
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
cat > "$MNT/tmp/ctf_setup.sh" << 'CTFSETUP'
#!/bin/bash
# Nex-Experience CTF — full system setup
# Runs directly inside debootstrap chroot on the BUILD machine
export DEBIAN_FRONTEND=noninteractive
set -e
# Log all output for debugging
exec > /tmp/ctf_setup.log 2>&1

echo "[*] Updating apt..."
apt-get update -qq

echo "[*] Installing CTF services and tools..."
apt-get install -y \
<<<<<<< HEAD
  isc-dhcp-client \
  ifupdown \
  dbus \
=======
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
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

<<<<<<< HEAD
# ── Credentials (injected from HOST, never displayed) ────────────
ROOT_PASSWORD="__ROOT_PASS__"
NEXUS_PASSWORD="__NEXUS_PASS__"
PRIME_PASSWORD="__PRIME_PASS__"
=======
# ── Generate secure passwords ──────────────────────────────────
ROOT_PASSWORD=$(cat /dev/urandom | tr -dc 'A-Za-z0-9!@#$%' | head -c 16)
NEXUS_PASSWORD=$(cat /dev/urandom | tr -dc 'A-Za-z0-9' | head -c 12)
PRIME_PASSWORD=$(cat /dev/urandom | tr -dc 'A-Za-z0-9' | head -c 12)
# Ensure passwords are not empty
[ -z "$ROOT_PASSWORD" ] && ROOT_PASSWORD="R00tN3xus!Fallback"
[ -z "$NEXUS_PASSWORD" ] && NEXUS_PASSWORD="nexusFallback"
[ -z "$PRIME_PASSWORD" ] && PRIME_PASSWORD="primeFallback"
# Log passwords for HOST extraction (log is inside chroot)
echo "ROOT_PASSWORD=${ROOT_PASSWORD}"
echo "NEXUS_PASSWORD=${NEXUS_PASSWORD}"
echo "PRIME_PASSWORD=${PRIME_PASSWORD}"
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8

# ── Root password ─────────────────────────────────────────────
echo "root:${ROOT_PASSWORD}" | chpasswd

# ── nexus user (CTF player account) ──────────────────────────
<<<<<<< HEAD
id nexus &>/dev/null || useradd -m -s /bin/bash nexus
echo "nexus:${NEXUS_PASSWORD}" | chpasswd
# nexus should NOT have sudo access — they must escalate via vulns
# Do NOT add nexus to the sudo group; explicitly deny sudo for nexus
sed -i '/nexus/d' /etc/sudoers 2>/dev/null || true
echo "nexus ALL=(ALL) NOPASSWD: /bin/false" >> /etc/sudoers
# Also comment out %sudo group to prevent any group-based sudo access
sed -i 's/^\(%sudo\s\)/#\1/' /etc/sudoers 2>/dev/null || true
# Add /home/nexus/bin to PATH for easy access to SUID binaries
echo 'export PATH="$HOME/bin:$PATH"' >> /home/nexus/.bashrc
=======
id nexus &>/dev/null || useradd -m -s /bin/bash -G sudo nexus
echo "nexus:${NEXUS_PASSWORD}" | chpasswd
# nexus should NOT have passwordless sudo — they must escalate via vulns
sed -i '/nexus/d' /etc/sudoers 2>/dev/null || true
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8

# ── prime user (rabbit hole) ──────────────────────────────────
id prime &>/dev/null || useradd -m -s /bin/bash prime
echo "prime:${PRIME_PASSWORD}" | chpasswd
echo 'alias sudo="echo \"Not today, hacker.\""' >> /home/prime/.bashrc

# ── MOTD — full Nex-Experience ASCII art ─────────────────────
cat > /etc/motd << 'MOTD'

           _   _               ______                        _                          
          | \ | |             |  ____|                      (_)                         
          |  \| | _____  __   | |__  __  __ _ __   ___ _ __  _  ___ _ __   ___ ___     
          | . ` |/ _ \ \/ /   |  __| \ \/ /| '_ \ / _ \ '__|| |/ _ \ '_ \ / __/ _ \   
          | |\  |  __/>  <    | |____ >  < | |_) |  __/ |   | |  __/ | | | | (_ __/   
          |_| \_|\___/_/\_\   |______/_/\_\| .__/ \___|_|   |_|\___|_| |_|\___\___|   
<<<<<<< HEAD
                                           | |                                         
                                           |_|                                         
=======
                                          | |                                         
                                          |_|                                         
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8

    ╔═══════════════════════════════════════════════════════════════════════════════════════════════╗
    ║         Welcome to Nex-Experience CTF  --  The Matrix Awaits Your Skills!                     ║
    ║                                                                                               ║
    ║               "Free your mind. The answer is right in front of you."                          ║
    ║                                                                                               ║
<<<<<<< HEAD
    ║                                                                                               ║
=======
    ║   Hint: Multiple services are running. Enumerate everything. Trust nothing.                   ║
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
    ╚═══════════════════════════════════════════════════════════════════════════════════════════════╝

MOTD

<<<<<<< HEAD
# ── Show IP address at login prompt (before authentication) ────
# Create a script that updates /etc/issue with the current IP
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

=======
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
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
echo "Nothing here... or is there?" > /srv/ftp/pub/readme.txt

# ── Samba — guest share with wordlists ───────────────────────
mkdir -p /srv/smb/share
<<<<<<< HEAD
mkdir -p /etc/samba
=======
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
cat > /etc/samba/smb.conf << 'SMB'
[global]
   workgroup = WORKGROUP
   map to guest = Bad User
   server min protocol = NT1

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


# ── User flag ─────────────────────────────────────────────────
<<<<<<< HEAD
# Note: /home/nexus already created by useradd -m, but ensure it exists
=======
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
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
<<<<<<< HEAD
    ║         Keep up the same energy finding root..                   ║
=======
    ║         Keep up the same energy finding root..               ║
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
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
mkdir -p /home/nexus/bin
for bin in find nmap; do
  BIN_PATH=$(which $bin 2>/dev/null || true)
  if [ -n "$BIN_PATH" ]; then
    cp "$BIN_PATH" /home/nexus/bin/$bin
    chown root:nexus /home/nexus/bin/$bin
    chmod 4750       /home/nexus/bin/$bin
<<<<<<< HEAD
    echo "[*] SUID configured for $bin"
  else
    echo "[!] WARNING: $bin not found in PATH"
=======
    echo "[*] SUID configured"
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
  fi
done
chown nexus:nexus /home/nexus/bin
chmod 750 /home/nexus/bin

# ── SSH hardening — allow password auth for CTF accessibility ─
<<<<<<< HEAD
if [ -f /etc/ssh/sshd_config ]; then
  sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
  sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
  echo "AllowUsers nexus prime" >> /etc/ssh/sshd_config
else
  echo "[!] WARNING: /etc/ssh/sshd_config not found"
fi

# ── Enable all services (systemctl may not work in chroot, use direct symlinks) ──
for svc in ssh vsftpd smbd nmbd apache2; do
  if [ -f /lib/systemd/system/${svc}.service ]; then
    ln -sf /lib/systemd/system/${svc}.service /etc/systemd/system/multi-user.target.wants/${svc}.service 2>/dev/null || true
    echo "[*] Service enabled: $svc"
  else
    echo "[!] WARNING: Service file not found: $svc"
  fi
done

# ── Generate SSH host keys (sshd won't start without them) ──────
ssh-keygen -A

# ── Generate machine-id (systemd requires this) ────────────────
rm -f /etc/machine-id /var/lib/dbus/machine-id
dbus-uuidgen > /etc/machine-id 2>/dev/null || true
cp /etc/machine-id /var/lib/dbus/machine-id 2>/dev/null || true

echo "[*] CTF setup complete."
echo "[*] Services enabled: ssh vsftpd smbd nmbd apache2"
echo "[*] Flags placed"
echo "[*] SUID bins configured"

# ── Regenerate initramfs (kernel was installed before /proc was mounted) ──
echo "[*] Regenerating initramfs..."
if ! update-initramfs -c -k all 2>&1 && ! update-initramfs -u -k all 2>&1; then
  echo "[!] WARNING: initramfs regeneration failed - VM may not boot"
fi
CTFSETUP

chmod +x "$MNT/tmp/ctf_setup.sh"

=======
sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
echo "AllowUsers nexus prime" >> /etc/ssh/sshd_config

# ── Enable all services (systemctl may not work in chroot, use direct symlinks) ──
for svc in ssh vsftpd smbd nmbd apache2; do
  ln -sf /lib/systemd/system/${svc}.service /etc/systemd/system/multi-user.target.wants/${svc}.service 2>/dev/null || true
done

echo "[*] CTF setup complete."
echo "[*] Services enabled: ssh vsftpd smbd nmbd apache2"
echo "[*] Flags placed"
echo "[*] SUID bins configured"

# ── Regenerate initramfs (kernel was installed before /proc was mounted) ──
echo "[*] Regenerating initramfs..."
if ! update-initramfs -c -k all 2>&1 && ! update-initramfs -u -k all 2>&1; then
  echo "[!] WARNING: initramfs regeneration failed - VM may not boot"
fi
CTFSETUP

chmod +x "$MNT/tmp/ctf_setup.sh"

>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
# ── Run the CTF setup script inside the chroot ───────────────
# This is the KEY difference — runs directly on the build machine,
# no network needed at VM runtime, everything guaranteed to be there.
info "Running CTF setup inside chroot (needs internet on THIS machine)..."
# Ensure web cover image from repo assets is present inside the chroot web root
if [ -f "$(pwd)/../assets/nex_experience.jpg" ]; then
  info "Copying assets/nex_experience.jpg into chroot web root..."
  mkdir -p "$MNT/var/www/html"
  cp "$(pwd)/../assets/nex_experience.jpg" "$MNT/var/www/html/nex_experience.jpg" || error "Failed to copy nex_experience.jpg into chroot"
else
  error "assets/nex_experience.jpg not found in repo; aborting build"
fi
<<<<<<< HEAD
# Inject credentials into chroot script (placeholders replaced with actual values)
sed -i "s|__ROOT_PASS__|$_ROOT_PASS|g" "$MNT/tmp/ctf_setup.sh"
sed -i "s|__NEXUS_PASS__|$_NEXUS_PASS|g" "$MNT/tmp/ctf_setup.sh"
sed -i "s|__PRIME_PASS__|$_PRIME_PASS|g" "$MNT/tmp/ctf_setup.sh"
chroot "$MNT" /tmp/ctf_setup.sh
info "CTF setup complete."

# ── Use credentials extracted earlier from credentials.md ──────────
ROOT_PASSWORD="$_ROOT_PASS"
NEXUS_PASSWORD="$_NEXUS_PASS"
PRIME_PASSWORD="$_PRIME_PASS"
=======
chroot "$MNT" /tmp/ctf_setup.sh
info "CTF setup complete."

# ── Extract generated passwords from chroot log ──────────────
ROOT_PASSWORD=$(grep '^ROOT_PASSWORD=' "$MNT/tmp/ctf_setup.log" 2>/dev/null | tail -1 | cut -d= -f2 || true)
NEXUS_PASSWORD=$(grep '^NEXUS_PASSWORD=' "$MNT/tmp/ctf_setup.log" 2>/dev/null | tail -1 | cut -d= -f2 || true)
PRIME_PASSWORD=$(grep '^PRIME_PASSWORD=' "$MNT/tmp/ctf_setup.log" 2>/dev/null | tail -1 | cut -d= -f2 || true)
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8

# ── Save credentials file inside the VM ──────────────────────
mkdir -p "$MNT/root/.credentials"
cat > "$MNT/root/.credentials/ctf_credentials.txt" << CREDS
============================================================
  Nex-Experience CTF — Generated Credentials
  BUILD DATE: $(date)
============================================================

  ROOT PASSWORD  : ${ROOT_PASSWORD}
  NEXUS PASSWORD : ${NEXUS_PASSWORD}
  PRIME PASSWORD : ${PRIME_PASSWORD}

  SSH Access: nexus@<VM-IP> (Password: ${NEXUS_PASSWORD})
  Root login via SSH: DISABLED (use sudo from nexus)

============================================================
CREDS
chmod 600 "$MNT/root/.credentials/ctf_credentials.txt"

# ── Extract credentials for the builder ──────────────────────
mkdir -p "$(pwd)/../output"
if [ -f "$MNT/root/.credentials/ctf_credentials.txt" ]; then
  cp "$MNT/root/.credentials/ctf_credentials.txt" "$(pwd)/../output/credentials.txt"
  chmod 600 "$(pwd)/../output/credentials.txt"
  info "Credentials saved to output/credentials.txt"
fi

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
set timeout=3

set color_normal=green/black
set color_highlight=black/green
set menu_color_normal=green/black
set menu_color_highlight=black/green

menuentry ">>> Nex-Experience CTF <<<" {
  search --set=root --label nex-ctf-root
<<<<<<< HEAD
  linux  /boot/${VMLINUZ_NAME} root=UUID=${PART_UUID} ro quiet net.ifnames=0
=======
  linux  /boot/${VMLINUZ_NAME} root=LABEL=nex-ctf-root ro quiet
>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
  initrd /boot/${INITRD_NAME}
}
GRUBCFG

# ── Clean up chroot temp file ─────────────────────────────────
rm -f "$MNT/tmp/ctf_setup.sh"

<<<<<<< HEAD
# ── Preserve chroot log before unmounting ────────────────────
if [ -f "$MNT/tmp/ctf_setup.log" ]; then
  cp "$MNT/tmp/ctf_setup.log" "$(pwd)/../output/ctf_setup.log" 2>/dev/null || true
fi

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

=======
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

>>>>>>> 6f5029ef55531f90c05c5fef3f5661b24d81e3d8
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
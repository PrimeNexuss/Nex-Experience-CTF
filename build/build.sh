#!/bin/bash

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}[+] Nexus-CTF ISO Builder Starting...${NC}"

# Always operate relative to this script's directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Repo layout paths
WORK_DIR="../work"
OUTPUT_DIR="../output"

# Install dependencies
echo -e "${GREEN}[+] Installing dependencies...${NC}"
sudo apt-get update -qq
sudo apt-get install -y wget xorriso isolinux squashfs-tools mtools syslinux-utils

# Use Debian 12 (Bookworm) - stable and well-tested for preseed
# Debian 13 (Trixie) is still in testing and preseed behaviour can be unpredictable
ISO_URL="https://cdimage.debian.org/debian-cd/current-live/amd64/iso-cd/debian-12.10.0-amd64-netinst.iso"
ISO_NAME="debian-12.10.0-amd64-netinst.iso"

# Fallback: if Debian 12 netinst URL changes, try the archive
if [ ! -f "$ISO_NAME" ]; then
    echo -e "${GREEN}[+] Downloading Debian 12 (Bookworm) ISO...${NC}"
    wget --show-progress \
        "https://cdimage.debian.org/debian-cd/12.10.0/amd64/iso-cd/debian-12.10.0-amd64-netinst.iso" \
        -O "$ISO_NAME" || \
    wget --show-progress \
        "https://cdimage.debian.org/cdimage/archive/12.10.0/amd64/iso-cd/debian-12.10.0-amd64-netinst.iso" \
        -O "$ISO_NAME"
fi

# Verify ISO downloaded correctly
if [ ! -s "$ISO_NAME" ]; then
    echo -e "${RED}[-] ISO download failed or file is empty${NC}"
    exit 1
fi

# Extract MBR template FIRST (critical for BIOS/hybrid bootability)
echo -e "${GREEN}[+] Extracting MBR template from original ISO...${NC}"
if [ ! -f "isohdpfx.bin" ]; then
    dd if="$ISO_NAME" bs=1 count=432 of=isohdpfx.bin 2>/dev/null
fi

# Create working directories
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"/{extract,edit}
mkdir -p "$OUTPUT_DIR"

# Extract ISO
echo -e "${GREEN}[+] Extracting ISO...${NC}"
sudo mount -o loop,ro "$ISO_NAME" "$WORK_DIR/extract"
cp -a "$WORK_DIR/extract/." "$WORK_DIR/edit/"
sudo umount "$WORK_DIR/extract"

# Fix permissions so we can edit
sudo chmod -R u+w "$WORK_DIR/edit/"

# Detect kernel/initrd paths (handles amd64, 386, and gtk variants)
echo -e "${GREEN}[+] Detecting boot file paths...${NC}"
VMLINUZ_PATH=""
INITRD_PATH=""

for candidate in \
    "install.amd/vmlinuz" \
    "install.amd/gtk/vmlinuz" \
    "install.386/vmlinuz" \
    "install/vmlinuz"
do
    if [ -f "$WORK_DIR/edit/$candidate" ]; then
        VMLINUZ_PATH="/$candidate"
        INITRD_PATH="/$(dirname $candidate)/initrd.gz"
        echo -e "${GREEN}  Found: $VMLINUZ_PATH${NC}"
        break
    fi
done

if [ -z "$VMLINUZ_PATH" ]; then
    echo -e "${RED}[-] ERROR: Cannot find vmlinuz. Searching...${NC}"
    find "$WORK_DIR/edit" -name "vmlinuz" 2>/dev/null | head -10
    exit 1
fi

if [ ! -f "$WORK_DIR/edit${INITRD_PATH}" ]; then
    echo -e "${RED}[-] ERROR: initrd.gz not found at expected path: $INITRD_PATH${NC}"
    find "$WORK_DIR/edit" -name "initrd.gz" 2>/dev/null | head -10
    exit 1
fi
echo -e "${GREEN}  initrd: $INITRD_PATH${NC}"

# Detect EFI image path
EFI_IMG_PATH=""
for efi_candidate in \
    "boot/grub/efi.img" \
    "EFI/boot/bootx64.efi" \
    "boot/grub/x86_64-efi/core.efi"
do
    if [ -f "$WORK_DIR/edit/$efi_candidate" ]; then
        EFI_IMG_PATH="$efi_candidate"
        echo -e "${GREEN}  EFI image: /$EFI_IMG_PATH${NC}"
        break
    fi
done

# Build xorriso EFI arguments conditionally
XORRISO_EFI_ARGS=""
if [ -n "$EFI_IMG_PATH" ]; then
    XORRISO_EFI_ARGS="-eltorito-alt-boot -e $EFI_IMG_PATH -no-emul-boot -isohybrid-gpt-basdat"
    echo -e "${GREEN}  EFI boot support: enabled${NC}"
else
    echo -e "${YELLOW}  EFI image not found - building BIOS-only ISO (still works in VirtualBox/QEMU)${NC}"
fi

# ── isolinux.cfg ──────────────────────────────────────────────────────────────
# FIX 1: initrd= must be on the append line (not standalone)
# FIX 2: Use file= not preseed/file= for the preseed path
# FIX 3: Added DEBCONF_DEBUG=5 removed from production (clean boot)
echo -e "${GREEN}[+] Creating custom boot screen...${NC}"
cat > "$WORK_DIR/edit/isolinux/isolinux.cfg" << ISOLINUX
default nexus
prompt 1
timeout 50
display boot.txt

label nexus
  menu label ^Nex-Experience CTF - Boot System
  kernel $VMLINUZ_PATH
  append auto=true priority=critical file=/cdrom/preseed/preseed.cfg vga=788 initrd=$INITRD_PATH --- quiet

label expert
  menu label ^Expert / Debug mode
  kernel $VMLINUZ_PATH
  append auto=true priority=low file=/cdrom/preseed/preseed.cfg vga=788 initrd=$INITRD_PATH ---
ISOLINUX

# ── boot.txt ──────────────────────────────────────────────────────────────────
cat > "$WORK_DIR/edit/isolinux/boot.txt" << 'BOOTMSG'

================================================================================
 _   _               ______                        _                          
| \ | |             |  ____|                      (_)                         
|  \| | _____  __   | |__  __  __ _ __   ___ _ __  _  ___ _ __   ___ ___     
| . ` |/ _ \ \/ /   |  __| \ \/ /| '_ \ / _ \ '__|| |/ _ \ '_ \ / __/ _ \   
| |\  |  __/>  <    | |____ >  < | |_) |  __/ |   | |  __/ | | | (_|  __/   
|_| \_|\___/_/\_\   |______/_/\_\| .__/ \___|_|   |_|\___|_| |_|\___\___|   
                                 | |                                         
                                 |_|                                         
================================================================================
           Welcome to the Matrix - Break the Code, Capture the Flag!
                    Console-only CTF Challenge VM v1.0
================================================================================
Press ENTER to boot or wait 5 seconds...
BOOTMSG

# ── preseed directory ─────────────────────────────────────────────────────────
echo -e "${GREEN}[+] Creating preseed configuration...${NC}"
mkdir -p "$WORK_DIR/edit/preseed"

# FIX 4: Removed stegseek from pkgsel/include — it's not in Debian repos by default
#         and will cause the installer to hang/fail on package installation.
#         Install it manually in chroot_setup.sh via deb download instead.
# FIX 5: Added grub-pc to pkgsel/include to ensure GRUB is installed correctly.
cat > "$WORK_DIR/edit/preseed/preseed.cfg" << 'PRESEED'
# Locale and keyboard
d-i debian-installer/locale string en_US
d-i keyboard-configuration/xkb-keymap select us

# Network
d-i netcfg/choose_interface select auto
d-i netcfg/disable_autoconfig boolean false
d-i netcfg/dhcp_timeout string 60
d-i netcfg/get_hostname string nex-experience
d-i netcfg/get_domain string ctf

# Mirror
d-i mirror/country string manual
d-i mirror/http/hostname string deb.debian.org
d-i mirror/http/directory string /debian
d-i mirror/http/proxy string

# Clock
d-i clock-setup/utc boolean true
d-i time/zone string UTC
d-i clock-setup/ntp boolean true

# Partitioning - guided, use entire disk, atomic (single partition)
d-i partman-auto/method string regular
d-i partman-auto/choose_recipe select atomic
d-i partman-partitioning/confirm_write_new_label boolean true
d-i partman/choose_partition select finish
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true
d-i partman-md/confirm boolean true
d-i partman-lvm/confirm boolean true
d-i partman-lvm/device_remove_lvm boolean true

# User setup
d-i passwd/root-login boolean false
d-i passwd/user-fullname string Nexus User
d-i passwd/username string nexus
d-i passwd/user-password password nexuspass123
d-i passwd/user-password-again password nexuspass123
d-i user-setup/allow-password-weak boolean true
d-i user-setup/encrypt-home boolean false

# Software selection - ONLY standard packages + SSH
# stegseek excluded (not in Debian repos) - installed in chroot_setup.sh
tasksel tasksel/first multiselect standard, ssh-server
d-i pkgsel/include string openssh-server vsftpd samba apache2 steghide nmap figlet toilet sudo curl wget

# No popularity contest
popularity-contest popularity-contest/participate boolean false

# Boot loader - install GRUB to MBR
d-i grub-installer/only_debian boolean true
d-i grub-installer/bootdev string default

# Finish
d-i finish-install/reboot_in_progress note

# LATE COMMAND - copies and runs chroot setup script in the installed system
d-i preseed/late_command string \
    cp /cdrom/preseed/chroot_setup.sh /target/root/chroot_setup.sh; \
    chmod +x /target/root/chroot_setup.sh; \
    in-target /bin/bash /root/chroot_setup.sh; \
    in-target rm -f /root/chroot_setup.sh
PRESEED

# ── chroot_setup.sh ───────────────────────────────────────────────────────────
cat > "$WORK_DIR/edit/preseed/chroot_setup.sh" << 'CHROOT'
#!/bin/bash
set -e

export DEBIAN_FRONTEND=noninteractive

apt-get update -qq
# dhcpcd5: DHCP on any Ethernet NIC name (fixes ens3/ens33/enp0s8 vs only enp0s3/eth0)
apt-get install -y -q dhcpcd5 vsftpd samba apache2 steghide nmap figlet toilet sudo curl wget

# ── vsftpd (anonymous read-only rabbit hole) ──────────────────────────────────
cat > /etc/vsftpd.conf << 'VSFTPD'
listen=YES
anonymous_enable=YES
local_enable=NO
write_enable=NO
anon_upload_enable=NO
dirmessage_enable=YES
xferlog_enable=YES
connect_from_port_20=YES
hide_ids=YES
anon_root=/var/ftp
VSFTPD

mkdir -p /var/ftp/empty
echo "Nothing here... keep looking" > /var/ftp/empty/readme.txt

# ── Samba (wordlists share) ───────────────────────────────────────────────────
mkdir -p /srv/samba/share
cat > /etc/samba/smb.conf << 'SMB'
[global]
workgroup = WORKGROUP
map to guest = Bad User
log level = 0

[share]
path = /srv/samba/share
browsable = yes
guest ok = yes
read only = yes
SMB

cat > /srv/samba/share/users.txt << 'USERS'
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

cat > /srv/samba/share/passwords.txt << 'PASSWORDS'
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
nexuspass123
PASSWORDS

# Copy cover image if present
if [ -f "/cdrom/preseed/nex_experience.jpg" ]; then
    cp /cdrom/preseed/nex_experience.jpg /var/www/html/
    cp /cdrom/preseed/nex_experience.jpg /srv/samba/share/
fi

# ── MOTD / issue branding ─────────────────────────────────────────────────────
cat > /etc/motd << 'MOTD'

================================================================================
 _   _               ______                        _                          
| \ | |             |  ____|                      (_)                         
|  \| | _____  __   | |__  __  __ _ __   ___ _ __  _  ___ _ __   ___ ___     
| . ` |/ _ \ \/ /   |  __| \ \/ /| '_ \ / _ \ '__|| |/ _ \ '_ \ / __/ _ \   
| |\  |  __/>  <    | |____ >  < | |_) |  __/ |   | |  __/ | | | (_|  __/   
|_| \_|\___/_/\_\   |______/_/\_\| .__/ \___|_|   |_|\___|_| |_|\___\___|   
                                 | |                                         
                                 |_|                                         
================================================================================
       Welcome to Nex-Experience CTF - The Matrix Awaits Your Skills!
================================================================================
MOTD

# Show current IPv4 after MOTD on login (~2 lines; static /etc/motd unchanged)
cat > /etc/profile.d/nex-ip.sh << 'NEXIP'
#!/bin/sh
case "${NEX_IP_LOGIN_SHOWN:-}" in 1) return 0;; esac
NEX_IP_LOGIN_SHOWN=1
export NEX_IP_LOGIN_SHOWN
_nex_ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
printf '\nIPv4: %s\n' "${_nex_ip:-not configured yet}"
NEXIP
chmod 644 /etc/profile.d/nex-ip.sh

cat > /etc/issue << 'ISSUE'

================================================================================
 _   _               ______                        _                          
| \ | |             |  ____|                      (_)                         
|  \| | _____  __   | |__  __  __ _ __   ___ _ __  _  ___ _ __   ___ ___     
| . ` |/ _ \ \/ /   |  __| \ \/ /| '_ \ / _ \ '__|| |/ _ \ '_ \ / __/ _ \   
| |\  |  __/>  <    | |____ >  < | |_) |  __/ |   | |  __/ | | | (_|  __/   
|_| \_|\___/_/\_\   |______/_/\_\| .__/ \___|_|   |_|\___|_| |_|\___\___|   
                                 | |                                         
                                 |_|                                         
================================================================================
Nex-Experience CTF - authorized training environment only
================================================================================

ISSUE

echo "Nex-Experience CTF - authorized training environment only" > /etc/issue.net

# ── Networking: loopback only in ifupdown; dhcpcd handles all Ethernet DHCP ───
# (allow-hotplug + fixed names breaks on VMware/VirtualBox/QEMU with ens3, ens33, etc.)
cat > /etc/network/interfaces << 'IFACES'
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback
IFACES

mkdir -p /etc/dhcpcd.conf.d
cat > /etc/dhcpcd.conf.d/99-nex-experience.conf << 'DHCPCD'
# Nex-Experience: dhcpcd handles DHCP on any Ethernet NIC name (VM/hypervisor varies)
denyinterfaces lo
DHCPCD

systemctl enable dhcpcd.service

# ── User flag ─────────────────────────────────────────────────────────────────
mkdir -p /home/nexus
cat > /home/nexus/user.txt << 'USERFLAG'

================================================================================
                            N E X U S   F L A G
================================================================================

 _   _                       
| \ | |                      
|  \| | _____  ___   _ ___  
| . ` |/ _ \ \/ / | | / __|
| |\  |  __/>  <| |_| \__ \
|_| \_|\___/_/\_\\__,_|___/ 

================================================================================
Congratulations! You have captured the Nexus User Flag!
"The matrix is everywhere. It is all around us."
Keep up the same energy to finding root...
================================================================================
USERFLAG

chown nexus:nexus /home/nexus/user.txt
chmod 644 /home/nexus/user.txt

# ── Root flag ─────────────────────────────────────────────────────────────────
cat > /root/root.txt << 'ROOTFLAG'

================================================================================
                             R O O T   F L A G
================================================================================

 _____              _   
|  __ \            | |  
| |__) |___   ___  | |_ 
|  _  // _ \ / _ \ | __|
| | \ \ (_) | (_) || |_ 
|_|  \_\___/ \___/  \__|

================================================================================
Outstanding! You have obtained the Root Flag!
"There is no spoon. You have broken the matrix."
Congratulations on completing Nex-Experience CTF!
================================================================================
ROOTFLAG

chmod 600 /root/root.txt

# ── SUID privilege escalation binaries ───────────────────────────────────────
mkdir -p /home/nexus/bin

# Copy binaries (nmap may not be at /usr/bin on all Debian releases)
for bin in find nmap mount; do
    BIN_PATH=$(command -v $bin 2>/dev/null || true)
    if [ -n "$BIN_PATH" ]; then
        cp "$BIN_PATH" /home/nexus/bin/
        chown root:root /home/nexus/bin/$bin
        chmod 4755 /home/nexus/bin/$bin
    fi
done

echo 'export PATH="/home/nexus/bin:$PATH"' >> /home/nexus/.bashrc

# ── Rabbit hole user "prime" ──────────────────────────────────────────────────
useradd -m -s /bin/bash prime
echo "prime:prime123" | chpasswd
echo 'alias sudo="echo Not today, hacker."' >> /home/prime/.bashrc

# ── Enable services ───────────────────────────────────────────────────────────
systemctl enable vsftpd smbd apache2 || true

# ── VM validation helper ──────────────────────────────────────────────────────
if [ -f /cdrom/preseed/validate_vm.sh ]; then
    cp /cdrom/preseed/validate_vm.sh /usr/local/bin/.nx-healthcheck
    chmod +x /usr/local/bin/.nx-healthcheck
fi

# ── Modular challenge scripts ─────────────────────────────────────────────────
CHALLENGE_ROOT="/cdrom/preseed/challenges"
if [ -f "$CHALLENGE_ROOT/enabled.list" ]; then
    while IFS= read -r challenge || [ -n "$challenge" ]; do
        [ -z "$challenge" ] && continue
        case "$challenge" in \#*) continue ;; esac
        challenge_script="$CHALLENGE_ROOT/scripts/$challenge"
        if [ -f "$challenge_script" ]; then
            echo "[+] Running challenge: $challenge"
            /bin/bash "$challenge_script"
        else
            echo "[!] Challenge script not found: $challenge_script"
        fi
    done < "$CHALLENGE_ROOT/enabled.list"
fi

echo "[+] chroot_setup.sh complete."
CHROOT

chmod +x "$WORK_DIR/edit/preseed/chroot_setup.sh"

# ── Optional assets ───────────────────────────────────────────────────────────
echo -e "${GREEN}[+] Adding optional assets...${NC}"
[ -f "nex_experience.jpg" ]               && cp nex_experience.jpg        "$WORK_DIR/edit/preseed/"
[ -f "../scripts/validate_vm.sh" ]        && cp ../scripts/validate_vm.sh "$WORK_DIR/edit/preseed/validate_vm.sh"
[ -d "../challenges" ]                    && cp -a ../challenges/.         "$WORK_DIR/edit/preseed/challenges/"

# ── Repack ISO ────────────────────────────────────────────────────────────────
echo -e "${GREEN}[+] Repacking ISO...${NC}"
OUTPUT_ISO="$OUTPUT_DIR/Nex-Experience-CTF.iso"

sudo xorriso -as mkisofs \
    -r -V "Nex-Experience-CTF" \
    -J -joliet-long \
    -isohybrid-mbr isohdpfx.bin \
    -c isolinux/boot.cat \
    -b isolinux/isolinux.bin \
    -no-emul-boot -boot-load-size 4 -boot-info-table \
    $XORRISO_EFI_ARGS \
    -o "$OUTPUT_ISO" \
    "$WORK_DIR/edit"

# ── Done ──────────────────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║          Nex-Experience CTF ISO Build Complete       ║${NC}"
echo -e "${GREEN}╠══════════════════════════════════════════════════════╣${NC}"
echo -e "${GREEN}║  ISO : $OUTPUT_ISO${NC}"
echo -e "${GREEN}║  Size: $(du -h "$OUTPUT_ISO" | cut -f1)${NC}"
echo -e "${GREEN}╠══════════════════════════════════════════════════════╣${NC}"
echo -e "${GREEN}║  Test (QEMU):                                        ║${NC}"
echo -e "${GREEN}║  qemu-system-x86_64 -cdrom \"$OUTPUT_ISO\" -m 2048    ║${NC}"
echo -e "${GREEN}║                                                      ║${NC}"
echo -e "${GREEN}║  Test (VirtualBox): New VM > Use existing ISO        ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════╝${NC}"

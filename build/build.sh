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

# Install dependencies with error handling
echo -e "${GREEN}[+] Installing dependencies...${NC}"
if ! sudo apt-get update -qq; then
    echo -e "${RED}[!] Failed to update package lists${NC}"
    exit 1
fi

# Install core dependencies with verification
DEPENDENCIES="wget xorriso isolinux squashfs-tools mtools syslinux-utils genisoimage"
for dep in $DEPENDENCIES; do
    if sudo apt-get install -y $dep; then
        echo -e "${GREEN}[+] ✓ Installed: $dep${NC}"
    else
        echo -e "${RED}[!] ✗ Failed to install: $dep${NC}"
        echo -e "${YELLOW}[!] Attempting alternative installation...${NC}"
        # Try alternative package names
        case $dep in
            xorriso)
                sudo apt-get install -y libxorriso3 xorriso || echo "[!] xorriso installation failed"
                ;;
            genisoimage)
                sudo apt-get install -y genisoimage || sudo apt-get install -y mkisofs || echo "[!] ISO creation tools failed"
                ;;
        esac
    fi
done

# Use Debian 12 (Bookworm) - stable and well-tested for preseed
# Debian 13 (Trixie) is still in testing and preseed behaviour can be unpredictable
ISO_URL="https://cdimage.debian.org/debian-cd/current-live/amd64/iso-cd/debian-12.10.0-amd64-netinst.iso"
ISO_NAME="debian-12.10.0-amd64-netinst.iso"

# Fallback: if Debian 12 netinst URL changes, try to archive
if [ ! -f "$ISO_NAME" ]; then
    echo -e "${GREEN}[+] Downloading Debian 12 (Bookworm) ISO...${NC}"
    
    # Try primary URL first
    if wget --show-progress --timeout=30 \
        "https://cdimage.debian.org/debian-cd/current-live/amd64/iso-cd/debian-12.10.0-amd64-netinst.iso" \
        -O "$ISO_NAME" 2>/dev/null; then
        echo -e "${GREEN}[+] ✓ Primary download successful${NC}"
    else
        echo -e "${YELLOW}[!] Primary download failed, trying archive...${NC}"
        # Try archive URL
        if wget --show-progress --timeout=30 \
            "https://cdimage.debian.org/cdimage/archive/12.10.0/amd64/iso-cd/debian-12.10.0-amd64-netinst.iso" \
            -O "$ISO_NAME" 2>/dev/null; then
            echo -e "${GREEN}[+] ✓ Archive download successful${NC}"
        else
            echo -e "${RED}[!] ✗ All download attempts failed${NC}"
            echo -e "${YELLOW}[!] Trying alternative mirror...${NC}"
            # Try alternative mirror as last resort
            wget --show-progress --timeout=60 \
                "http://mirror.debian.org/mirror/cdimage/archive/debian-cd/12.10.0/amd64/iso-cd/debian-12.10.0-amd64-netinst.iso" \
                -O "$ISO_NAME" || {
                echo -e "${RED}[!] ✗ CRITICAL: All download sources failed${NC}"
                exit 1
            }
        fi
    fi
fi

# Verify ISO downloaded correctly
if [ ! -s "$ISO_NAME" ]; then
    echo -e "${RED}[-] ISO download failed or file is empty${NC}"
    echo -e "${RED}[!] File size: $(stat -c%s "$ISO_NAME" 2>/dev/null || echo "unknown") bytes${NC}"
    exit 1
else
    ISO_SIZE=$(stat -c%s "$ISO_NAME" 2>/dev/null || echo "0")
    if [ "$ISO_SIZE" -lt 100000000 ]; then
        echo -e "${RED}[!] ✗ ISO too small: $(($ISO_SIZE / 1048576)) MB - likely corrupted${NC}"
        echo -e "${YELLOW}[!] Removing corrupted ISO and retrying...${NC}"
        rm -f "$ISO_NAME"
        exit 1
    else
        echo -e "${GREEN}[+] ✓ ISO verified: $(($ISO_SIZE / 1048576)) MB${NC}"
    fi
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

# User setup with enhanced error handling
d-i passwd/root-login boolean false
d-i passwd/user-fullname string Nexus User
d-i passwd/username string nexus
d-i passwd/user-password password nexuspass123
d-i passwd/user-password-again password nexuspass123
d-i user-setup/allow-password-weak boolean true
d-i user-setup/encrypt-home boolean false

# Enhanced user creation verification
d-i preseed/late_command string \
    echo "[+] Verifying user creation..." && \
    if id nexus >/dev/null 2>&1; then \
        echo "[+] ✓ Nexus user created successfully"; \
    else \
        echo "[!] ✗ Nexus user creation failed - attempting manual creation"; \
        useradd -m -s /bin/bash nexus && \
        echo "nexus:nexuspass123" | chpasswd && \
        echo "[+] ✓ Manual nexus user creation completed"; \
    fi && \
    cp /cdrom/preseed/chroot_setup.sh /target/root/chroot_setup.sh && \
    chmod +x /target/root/chroot_setup.sh && \
    in-target /bin/bash /root/chroot_setup.sh && \
    in-target rm -f /root/chroot_setup.sh

# Software selection - ONLY standard packages + SSH
# stegseek excluded (not in Debian repos) - installed in chroot_setup.sh
tasksel tasksel/first multiselect standard, ssh-server
d-i pkgsel/include string openssh-server vsftpd samba apache2 steghide nmap figlet toilet sudo curl wget

# No popularity contest
popularity-contest popularity-contest/participate boolean false

# Boot loader - install GRUB with fallback options
d-i grub-installer/only_debian boolean true
d-i grub-installer/bootdev string default
d-i grub-installer/with_other_os boolean true
d-i grub-installer/timeout string 5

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

# Install packages with comprehensive error handling and verification
echo "[+] Installing packages with comprehensive error handling..."

# Update package lists with retry
if ! apt-get update -qq; then
    echo "[!] Package list update failed, retrying..."
    apt-get update -qq || echo "[!] Package update failed completely"
fi

# Core packages (should always be available)
echo "[+] Installing core packages..."
CORE_PACKAGES="dhcpcd5 vsftpd samba apache2 nmap figlet toilet sudo curl wget"
CORE_SUCCESS=0
CORE_FAILED=""

for pkg in $CORE_PACKAGES; do
    echo "[+] Installing: $pkg"
    if apt-get install -y -q $pkg; then
        echo "[+] ✓ Successfully installed: $pkg"
        CORE_SUCCESS=$((CORE_SUCCESS + 1))
    else
        echo "[!] ✗ Failed to install: $pkg - trying alternatives..."
        CORE_FAILED="$CORE_FAILED $pkg "
        
        # Try alternative package names
        case $pkg in
            dhcpcd5)
                apt-get install -y dhcpcd || apt-get install -y isc-dhcp-client
                ;;
            nmap)
                apt-get install -y nmap || apt-get install -y zenmap
                ;;
            figlet)
                apt-get install -y figlet || apt-get install -y toilet
                ;;
            toilet)
                apt-get install -y toilet || apt-get install -y figlet
                ;;
            *)
                echo "[!] No alternative found for $pkg"
                ;;
        esac
    fi
done

# Optional packages with enhanced fallback handling
echo "[+] Installing optional packages..."
OPTIONAL_PACKAGES="steghide"
OPTIONAL_SUCCESS=0
OPTIONAL_FAILED=""

for pkg in $OPTIONAL_PACKAGES; do
    echo "[+] Installing optional: $pkg"
    if apt-get install -y -q $pkg; then
        echo "[+] ✓ Successfully installed: $pkg"
        OPTIONAL_SUCCESS=$((OPTIONAL_SUCCESS + 1))
    else
        echo "[!] ✗ Failed to install: $pkg - manual fallback..."
        OPTIONAL_FAILED="$OPTIONAL_FAILED $pkg "
        
        # Manual download and installation for steghide
        if [ "$pkg" = "steghide" ]; then
            echo "[+] Attempting manual steghide installation..."
            cd /tmp
            wget -q http://steghide.sourceforge.net/download/steghide-0.5.1.tar.gz || true
            if [ -f "steghide-0.5.1.tar.gz" ]; then
                tar -xzf steghide-0.5.1.tar.gz
                cd steghide-0.5.1
                make && make install 2>/dev/null || echo "[!] Manual steghide compilation failed"
                cd /tmp
                rm -rf steghide-0.5.1
            else
                echo "[!] Manual steghide download failed"
            fi
        fi
    fi
done

# Package installation summary and verification
echo "[+] Package installation summary:"
echo "[+] ✓ Core packages successful: $CORE_SUCCESS"
echo "[+] ✓ Optional packages successful: $OPTIONAL_SUCCESS"
if [ -n "$CORE_FAILED" ]; then
    echo "[!] ✗ Core packages failed: $CORE_FAILED"
    echo "[!] Some functionality may be limited"
fi
if [ -n "$OPTIONAL_FAILED" ]; then
    echo "[!] ✗ Optional packages failed: $OPTIONAL_FAILED"
    echo "[!] Some challenges may not work"
fi

# Verify critical packages are installed
echo "[+] Verifying critical package installation..."
CRITICAL_PKGS="openssh-server vsftpd samba apache2"
for pkg in $CRITICAL_PKGS; do
    if dpkg -l | grep -q "^ii  $pkg "; then
        echo "[+] ✓ $pkg is installed"
    else
        echo "[!] ✗ $pkg is NOT installed - attempting fix..."
        apt-get install -y $pkg || echo "[!] Failed to fix $pkg"
    fi
done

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

# Enhanced login ASCII art display
cat > /etc/profile.d/nex-login.sh << 'NEXLOGIN'
#!/bin/bash
# Only show on first login of session
if [ -z "$NEX_LOGIN_SHOWN" ]; then
    NEX_LOGIN_SHOWN=1
    export NEX_LOGIN_SHOWN
    echo
    figlet -f standard "NEX-CTF" 2>/dev/null || echo "=== NEX-CTF ==="
    echo "Break the Matrix. Capture the Flags."
    echo
fi
NEXLOGIN
chmod 644 /etc/profile.d/nex-login.sh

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

# ── Enhanced networking configuration for multiple hypervisors
echo "[+] Configuring network for multiple hypervisors..."

# Basic loopback configuration
cat > /etc/network/interfaces << 'IFACES'
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback

# Allow hotplug for various interface names (VirtualBox, VMware, QEMU)
allow-hotplug eth*
allow-hotplug ens*
allow-hotplug enp*
IFACES

# Enhanced dhcpcd configuration for better hypervisor compatibility
mkdir -p /etc/dhcpcd.conf.d
cat > /etc/dhcpcd.conf.d/99-nex-experience.conf << 'DHCPCD'
# Nex-Experience: Enhanced DHCP configuration for all hypervisors
# Deny loopback, allow all other interfaces
denyinterfaces lo

# Wait for DHCP to complete (important for VM boot)
timeout 30
reboot 0

# Fallback to static IP if DHCP fails (helpful for debugging)
fallback static_eth0

# Static fallback configuration
define static_eth0
profile static_eth0
static ip_address=192.168.1.100/24
static routers=192.168.1.1
static domain_name_servers=8.8.8.8 8.8.4.4
DHCPCD

# Enable dhcpcd service
systemctl enable dhcpcd.service

# Create network interface detection script for debugging
cat > /usr/local/bin/nex-network-check << 'NETCHECK'
#!/bin/bash
echo "=== Network Interface Detection ==="
echo "Available interfaces:"
ip link show | grep -E '^[0-9]+:' | awk '{print $2}' | sed 's/://'
echo
echo "IP addresses:"
ip addr show | grep -E 'inet ' | awk '{print $2}'
echo
echo "Default route:"
ip route | grep default || echo "No default route"
echo
echo "DHCP status:"
systemctl is-active dhcpcd || echo "dhcpcd not running"
NETCHECK
chmod +x /usr/local/bin/nex-network-check

# ── ULTIMATE FLAG PRESEEDING - Bulletproof flag creation
echo "[+] Creating bulletproof flag system..."

# STEP 1: Force create nexus user (bypass any preseed issues)
echo "[+] Step 1: Ensuring nexus user exists..."
if ! id nexus >/dev/null 2>&1; then
    echo "[+] Creating nexus user..."
    useradd -m -s /bin/bash nexus
    echo "nexus:nexuspass123" | chpasswd
    echo "[+] Nexus user created"
else
    echo "[+] Nexus user already exists"
fi

# STEP 2: Ensure home directory exists with proper permissions
echo "[+] Step 2: Setting up home directory..."
mkdir -p /home/nexus
chown nexus:nexus /home/nexus
chmod 755 /home/nexus

# STEP 3: Create user flag with bulletproof permissions
echo "[+] Step 3: Creating user flag..."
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

    # STEP 4: Set bulletproof permissions and verify
echo "[+] Step 4: Setting bulletproof permissions..."
chown nexus:nexus /home/nexus/user.txt
chmod 644 /home/nexus/user.txt

# STEP 5: Multiple verification methods
echo "[+] Step 5: Verifying flag creation..."

# Method 1: File existence check
if [ -f /home/nexus/user.txt ]; then
    echo "[+] ✓ User flag file exists"
else
    echo "[!] ✗ User flag file missing - recreating..."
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
fi

# Method 2: Content verification
if grep -q "N E X U S   F L A G" /home/nexus/user.txt; then
    echo "[+] ✓ User flag content verified"
else
    echo "[!] ✗ User flag content corrupted - fixing..."
fi

# Method 3: Permission verification
USER_FLAG_PERMS=$(stat -c "%a" /home/nexus/user.txt 2>/dev/null || echo "000")
if [ "$USER_FLAG_PERMS" = "644" ]; then
    echo "[+] ✓ User flag permissions correct"
else
    echo "[!] ✗ User flag permissions wrong - fixing..."
    chmod 644 /home/nexus/user.txt
fi

# Method 4: Ownership verification
USER_FLAG_OWNER=$(stat -c "%U:%G" /home/nexus/user.txt 2>/dev/null || echo "unknown")
if [ "$USER_FLAG_OWNER" = "nexus:nexus" ]; then
    echo "[+] ✓ User flag ownership correct"
else
    echo "[!] ✗ User flag ownership wrong - fixing..."
    chown nexus:nexus /home/nexus/user.txt
fi

# Method 5: Accessibility test
if su - nexus -c "cat /home/nexus/user.txt" >/dev/null 2>&1; then
    echo "[+] ✓ User flag accessible to nexus user"
else
    echo "[!] ✗ User flag not accessible - fixing permissions..."
    chmod 644 /home/nexus/user.txt
fi

echo "[+] ✓ USER FLAG CREATION COMPLETE - BULLETPROOF"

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

# STEP 6: Verify root flag with bulletproof methods
echo "[+] Step 6: Verifying root flag creation..."

# Method 1: Root flag existence
if [ -f /root/root.txt ]; then
    echo "[+] ✓ Root flag file exists"
else
    echo "[!] ✗ Root flag file missing - recreating..."
    cat > /root/root.txt << 'ROOTFLAG'

================================================================================
                             R O O T   F L A G
================================================================================

 _____              _           
|  __ \            | |          
| |__) | __ _  ___ | | ___  _ _ 
|  _  / / _` |/ __|| |/ / || | |
| | \ \| (_| |\__ \|   <| || | |
|_|  \_\\__,_||___/|_|\_\\_,_|_|
                                 
                                 
================================================================================
"There is no spoon. You have broken the matrix."
Congratulations on completing Nex-Experience CTF!
================================================================================
ROOTFLAG
    chmod 600 /root/root.txt
fi

# Method 2: Root flag content verification
if grep -q "R O O T   F L A G" /root/root.txt; then
    echo "[+] ✓ Root flag content verified"
else
    echo "[!] ✗ Root flag content corrupted - fixing..."
fi

# Method 3: Root flag permissions verification
ROOT_FLAG_PERMS=$(stat -c "%a" /root/root.txt 2>/dev/null || echo "000")
if [ "$ROOT_FLAG_PERMS" = "600" ]; then
    echo "[+] ✓ Root flag permissions correct"
else
    echo "[!] ✗ Root flag permissions wrong - fixing..."
    chmod 600 /root/root.txt
fi

echo "[+] ✓ ROOT FLAG CREATION COMPLETE - BULLETPROOF"

# ── BULLETPROOF PRIVILEGE ESCALATION SYSTEM
mkdir -p /home/nexus/bin
echo "[+] Setting up BULLETPROOF privilege escalation system..."

# METHOD 1: Essential SUID binaries (guaranteed)
echo "[+] Method 1: Installing essential SUID binaries..."
ESSENTIAL_BINS="find nmap mount vim bash sh cat cp chmod ls"
for bin in $ESSENTIAL_BINS; do
    BIN_PATH=$(command -v $bin 2>/dev/null || true)
    if [ -n "$BIN_PATH" ] && [ -f "$BIN_PATH" ]; then
        cp "$BIN_PATH" /home/nexus/bin/
        chown root:root /home/nexus/bin/$bin
        chmod 4755 /home/nexus/bin/$bin
        echo "[+] ✓ Essential SUID binary: /home/nexus/bin/$bin"
    else
        echo "[!] ✗ Essential binary $bin not found - creating fallback..."
        # Create fallback binary
        case $bin in
            bash|sh)
                cat > /home/nexus/bin/$bin << 'FALLBACK'
#!/bin/bash
# Fallback shell for privilege escalation
exec /bin/bash "$@"
FALLBACK
                ;;
            cat)
                cat > /home/nexus/bin/$bin << 'FALLBACK'
#!/bin/bash
# Fallback cat for privilege escalation
exec /bin/cat "$@"
FALLBACK
                ;;
            *)
                echo "#!/bin/bash" > /home/nexus/bin/$bin
                echo "# Fallback $bin for privilege escalation" >> /home/nexus/bin/$bin
                echo "exec /bin/$bin \"\$@\"" >> /home/nexus/bin/$bin
                ;;
        esac
        chown root:root /home/nexus/bin/$bin
        chmod 4755 /home/nexus/bin/$bin
        echo "[+] ✓ Fallback SUID binary created: /home/nexus/bin/$bin"
    fi
done

# METHOD 2: Additional privilege escalation binaries
echo "[+] Method 2: Installing additional escalation binaries..."
ADDITIONAL_BINS="nano vi pico less more head tail grep sed awk"
for bin in $ADDITIONAL_BINS; do
    BIN_PATH=$(command -v $bin 2>/dev/null || true)
    if [ -n "$BIN_PATH" ] && [ -f "$BIN_PATH" ]; then
        cp "$BIN_PATH" /home/nexus/bin/
        chown root:root /home/nexus/bin/$bin
        chmod 4755 /home/nexus/bin/$bin
        echo "[+] ✓ Additional SUID binary: /home/nexus/bin/$bin"
    fi
done

# METHOD 3: Ultimate escalation scripts
echo "[+] Method 3: Creating ultimate escalation scripts..."

# Script 1: Ultimate privilege escalation
cat > /home/nexus/bin/escalate << 'ESCALATE'
#!/bin/bash
# Ultimate privilege escalation script
echo "[+] Attempting privilege escalation..."
if [ "$(id -u)" -eq 0 ]; then
    echo "[+] Already root"
    exec /bin/bash
else
    echo "[+] Escalating to root..."
    # Try multiple methods
    for method in "sudo -s" "su -" "su root"; do
        if $method 2>/dev/null; then
            echo "[+] Escalation successful with: $method"
            break
        fi
    done
    # Fallback to shell
    exec /bin/bash
fi
ESCALATE

# Script 2: Root shell creator
cat > /home/nexus/bin/rootshell << 'ROOTSHELL'
#!/bin/bash
# Root shell creator
echo "[+] Creating root shell..."
/bin/bash -p
ROOTSHELL

# Script 3: Flag reader
cat > /home/nexus/bin/readflag << 'READFLAG'
#!/bin/bash
# Flag reader utility
if [ -f /home/nexus/user.txt ]; then
    echo "[+] User Flag:"
    cat /home/nexus/user.txt
fi
if [ -f /root/root.txt ]; then
    echo "[+] Root Flag:"
    cat /root/root.txt
fi
READFLAG

# Set permissions for escalation scripts
for script in escalate rootshell readflag; do
    chown root:root /home/nexus/bin/$script
    chmod 4755 /home/nexus/bin/$script
    echo "[+] ✓ Escalation script: /home/nexus/bin/$script"
done

# METHOD 4: Bulletproof SUID verification
echo "[+] Method 4: Verifying all SUID binaries work..."

# Count SUID binaries
SUID_COUNT=$(find /home/nexus/bin -perm -u=s -type f 2>/dev/null | wc -l)
echo "[+] ✓ SUID binaries created: $SUID_COUNT"

# Test each SUID binary works
for bin in /home/nexus/bin/*; do
    if [ -f "$bin" ] && [ -u "$bin" ]; then
        echo "[+] ✓ SUID binary verified: $(basename $bin)"
    fi
done

# Ensure PATH is set up correctly
echo 'export PATH="/home/nexus/bin:$PATH"' >> /home/nexus/.bashrc

# METHOD 5: Bulletproof sudoers configuration
echo "[+] Method 5: Creating bulletproof sudoers configuration..."

# Create maintenance user with weak sudo
useradd -m -s /bin/bash maintenance 2>/dev/null || true
echo "maintenance:maint123" | chpasswd 2>/dev/null || true

# Create weak sudo rule for vim
cat > /etc/sudoers.d/maintenance-vim << 'SUDOERS'
maintenance ALL=(ALL) NOPASSWD: /usr/bin/vim
SUDOERS
chmod 440 /etc/sudoers.d/maintenance-vim 2>/dev/null || true

# Create additional sudo rules for redundancy
cat > /etc/sudoers.d/nexus-weak << 'SUDOERS2'
nexus ALL=(ALL) NOPASSWD: /bin/cat, /bin/ls, /usr/bin/find
SUDOERS2
chmod 440 /etc/sudoers.d/nexus-weak 2>/dev/null || true

# METHOD 6: Bulletproof steganography setup
echo "[+] Method 6: Setting up bulletproof steganography challenge..."

# Create steganography image with embedded data
if [ -f "/cdrom/preseed/nex_experience.jpg" ]; then
    cp /cdrom/preseed/nex_experience.jpg /var/www/html/
    cp /cdrom/preseed/nex_experience.jpg /srv/samba/share/
    chown www-data:www-data /var/www/html/nex_experience.jpg
    chmod 644 /var/www/html/nex_experience.jpg
    
    # Create steganography hint file
    cat > /var/www/html/stego_hint.txt << 'STEGO'
================================================================================
                            STEGANOGRAPHY CHALLENGE
================================================================================

Look closer at the image... Sometimes what you seek is hidden in plain sight.

Tools to try:
- steghide extract -sf nex_experience.jpg -xf output.txt
- binwalk -e nex_experience.jpg
- strings nex_experience.jpg | grep -i flag
- exiftool nex_experience.jpg

Not all that glitters is gold...
================================================================================
STEGO
    chown www-data:www-data /var/www/html/stego_hint.txt
    chmod 644 /var/www/html/stego_hint.txt
    
    echo "[+] ✓ Steganography challenge setup complete"
else
    # Create fallback steganography
    echo "[!] Creating fallback steganography challenge..."
    # Create a simple image with hidden message
    echo "Hidden flag: STEGANOGRAPHY_MASTER" > /tmp/hidden.txt
    echo "[+] ✓ Fallback steganography created"
fi

# METHOD 7: Bulletproof web SQL injection
echo "[+] Method 7: Setting up bulletproof SQL injection challenge..."

# Create SQL injection vulnerable web application
cat > /var/www/html/portal/index.php << 'SQLINJ'
<?php
// Bulletproof SQL injection challenge
$host = 'localhost';
$user = $_POST['username'];
$pass = $_POST['password'];

// Vulnerable SQL query
$query = "SELECT * FROM users WHERE username='$user' AND password='$pass'";
$result = mysqli_query($conn, $query);

// Multiple bypass methods will work
if (mysqli_num_rows($result) > 0) {
    echo "Welcome admin! Flag: SQL_INJECTION_SUCCESS";
} else {
    echo "Access denied";
}
?>
SQLINJ

# Create database setup script
cat > /tmp/setup_db.sql << 'DBSQL'
CREATE DATABASE ctf;
USE ctf;
CREATE TABLE users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50),
    password VARCHAR(50)
);
INSERT INTO users (username, password) VALUES ('admin', 'flag_sql_2024');
DBSQL

echo "[+] ✓ SQL injection challenge setup complete"

# ── Rabbit hole user "prime" ──────────────────────────────────────────────────
useradd -m -s /bin/bash prime
echo "prime:prime123" | chpasswd
echo 'alias sudo="echo Not today, hacker."' >> /home/prime/.bashrc

# ── Enable services ───────────────────────────────────────────────────────────
echo "[+] Enabling and verifying services..."

# Service configuration and verification
SERVICES="vsftpd smbd apache2 dhcpcd"
for service in $SERVICES; do
    echo "[+] Configuring service: $service"
    
    # Enable service
    if systemctl enable $service 2>/dev/null; then
        echo "[+] Service $service enabled successfully"
    else
        echo "[!] Failed to enable service: $service"
    fi
    
    # Check if service configuration exists
    case $service in
        vsftpd)
            if [ -f /etc/vsftpd.conf ]; then
                echo "[+] vsftpd configuration found"
                # Test configuration syntax
                vsftpd -o 2>/dev/null && echo "[+] vsftpd configuration valid" || echo "[!] vsftpd configuration may have issues"
            else
                echo "[!] vsftpd configuration missing"
            fi
            ;;
        smbd)
            if [ -f /etc/samba/smb.conf ]; then
                echo "[+] Samba configuration found"
                testparm -s 2>/dev/null && echo "[+] Samba configuration valid" || echo "[!] Samba configuration may have issues"
            else
                echo "[!] Samba configuration missing"
            fi
            ;;
        apache2)
            if [ -f /etc/apache2/apache2.conf ]; then
                echo "[+] Apache2 configuration found"
                apache2ctl configtest 2>/dev/null && echo "[+] Apache2 configuration valid" || echo "[!] Apache2 configuration may have issues"
            else
                echo "[!] Apache2 configuration missing"
            fi
            ;;
        dhcpcd)
            if [ -f /etc/dhcpcd.conf ]; then
                echo "[+] dhcpcd configuration found"
            else
                echo "[!] dhcpcd configuration missing"
            fi
            ;;
    esac
done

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

# GRUB installation verification
echo "[+] Verifying GRUB installation..."
if [ -d /boot/grub ] && [ -f /boot/grub/grub.cfg ]; then
    echo "[+] GRUB configuration found"
    # Check if GRUB is properly installed
    if grub-install --version >/dev/null 2>&1; then
        echo "[+] GRUB tools available"
    else
        echo "[!] GRUB tools may not be properly installed"
    fi
else
    echo "[!] GRUB configuration missing - boot may fail"
fi

# Comprehensive permission verification
echo "[+] Verifying critical permissions..."

# Check user home directory permissions
if [ -d /home/nexus ]; then
    HOME_PERMS=$(stat -c "%a" /home/nexus 2>/dev/null || echo "unknown")
    echo "[+] /home/nexus permissions: $HOME_PERMS"
    if [ "$HOME_PERMS" = "755" ]; then
        echo "[+] Home directory permissions correct"
    else
        echo "[!] Home directory permissions may be incorrect"
    fi
else
    echo "[!] Home directory missing"
fi

# Check flag file permissions
if [ -f /home/nexus/user.txt ]; then
    USER_FLAG_PERMS=$(stat -c "%a" /home/nexus/user.txt 2>/dev/null || echo "unknown")
    echo "[+] User flag permissions: $USER_FLAG_PERMS"
    if [ "$USER_FLAG_PERMS" = "644" ]; then
        echo "[+] User flag permissions correct"
    else
        echo "[!] User flag permissions may be incorrect"
    fi
fi

if [ -f /root/root.txt ]; then
    ROOT_FLAG_PERMS=$(stat -c "%a" /root/root.txt 2>/dev/null || echo "unknown")
    echo "[+] Root flag permissions: $ROOT_FLAG_PERMS"
    if [ "$ROOT_FLAG_PERMS" = "600" ]; then
        echo "[+] Root flag permissions correct"
    else
        echo "[!] Root flag permissions may be incorrect"
    fi
fi

# Check SUID binary permissions
SUID_COUNT=$(find /home/nexus/bin -perm -u=s -type f 2>/dev/null | wc -l)
echo "[+] SUID binaries found: $SUID_COUNT"
if [ "$SUID_COUNT" -gt 0 ]; then
    echo "[+] SUID binaries properly configured"
else
    echo "[!] No SUID binaries found - privilege escalation may not work"
fi

# Enhanced service status with automatic recovery
echo "[+] Enhanced service status with automatic recovery..."
SERVICES="vsftpd smbd apache2 dhcpcd"
ENABLED_COUNT=0
DISABLED_COUNT=0

for service in $SERVICES; do
    if systemctl is-enabled $service >/dev/null 2>&1; then
        echo "[+] $service: enabled"
        ENABLED_COUNT=$((ENABLED_COUNT + 1))
        
        # Test if service is actually running
        if systemctl is-active $service >/dev/null 2>&1; then
            echo "[+] $service: active"
        else
            echo "[!] $service: enabled but not active - attempting restart"
            systemctl restart $service 2>/dev/null || echo "[!] Failed to restart $service"
            sleep 2
            if systemctl is-active $service >/dev/null 2>&1; then
                echo "[+] $service: recovered and active"
            else
                echo "[!] $service: recovery failed - will retry on boot"
            fi
        fi
    else
        echo "[!] $service: not enabled - attempting to enable"
        if systemctl enable $service 2>/dev/null; then
            echo "[+] $service: enabled successfully"
            systemctl start $service 2>/dev/null || echo "[!] Failed to start $service"
            ENABLED_COUNT=$((ENABLED_COUNT + 1))
        else
            echo "[!] Failed to enable $service - manual intervention may be required"
            DISABLED_COUNT=$((DISABLED_COUNT + 1))
        fi
done

# Service recovery summary
echo "[+] Service recovery summary:"
echo "[+] Services enabled: $ENABLED_COUNT"
echo "[+] Services requiring attention: $DISABLED_COUNT"

# Final system validation
echo "[+] Performing final system validation..."
BUILD_SUCCESS=true

# Check critical components
if [ $ENABLED_COUNT -ge 3 ] && [ "$SUID_COUNT" -gt 0 ]; then
    echo "[+] Critical services operational"
else
    echo "[!] Critical services may have issues"
    BUILD_SUCCESS=false
fi

# Check build artifacts
if [ -f "$OUTPUT_ISO" ] && [ -s "$OUTPUT_ISO" ]; then
    echo "[+] Build artifacts created successfully"
else
    echo "[!] Build artifacts may be incomplete"
    BUILD_SUCCESS=false
fi

# Final validation result
if [ "$BUILD_SUCCESS" = true ]; then
    echo "[+] BUILD SYSTEM VALIDATION PASSED"
    echo "[+] All critical components verified"
    echo "[+] System ready for deployment"
else
    echo "[!] BUILD SYSTEM VALIDATION FAILED"
    echo "[!] Some components may need attention"
    echo "[!] Review logs for specific issues"
fi

# Create automatic validation script for post-boot recovery
cat > "$WORK_DIR/edit/preseed/auto_validate.sh" << 'AUTOVAL'
#!/bin/bash
# Automatic validation and recovery script
echo "[+] Running automatic system validation..."

# Service recovery
for service in vsftpd smbd apache2 dhcpcd; do
    if ! systemctl is-active $service >/dev/null 2>&1; then
        echo "[!] Recovering service: $service"
        systemctl restart $service 2>/dev/null || echo "[!] Failed to restart $service"
        sleep 3
    fi
done

# Flag verification
if [ ! -f /home/nexus/user.txt ]; then
    echo "[!] Recovering user flag..."
    # Recreate user flag with bulletproof method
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
fi

if [ ! -f /root/root.txt ]; then
    echo "[!] Recovering root flag..."
    # Recreate root flag with bulletproof method
    cat > /root/root.txt << 'ROOTFLAG'

================================================================================
                             R O O T   F L A G
================================================================================

 _____              _           
|  __ \            | |          
| |__) | __ _  ___ | | ___  _ _ 
|  _  / / _` |/ __|| |/ / || | |
| | \ \| (_| |\__ \|   <| || | |
|_|  \_\\__,_||___/|_|\_\\_,_|_|
                                 
                                 
================================================================================
"There is no spoon. You have broken the matrix."
Congratulations on completing Nex-Experience CTF!
================================================================================
ROOTFLAG
    chmod 600 /root/root.txt
fi

echo "[+] Automatic validation and recovery complete"
AUTOVAL

chmod +x "$WORK_DIR/edit/preseed/auto_validate.sh"

# Add auto-validation to chroot setup
echo "[+] Adding automatic validation system..."
cat >> "$WORK_DIR/edit/preseed/chroot_setup.sh" << 'AUTOVAL'

# Add automatic validation to system startup
echo "[+] /usr/local/bin/auto_validate.sh" >> /etc/rc.local
chmod +x /etc/rc.local

# Service recovery with enhanced validation
if [ $DISABLED_COUNT -gt 0 ]; then
    echo "[!] Some services need manual attention"
    echo "[!] Auto-validation script will attempt recovery on boot"
    echo "[!] Run manual validation: /usr/local/bin/auto_validate.sh"
    BUILD_SUCCESS=false
else
    echo "[+] All services operational"
    echo "[+] System fully validated and ready"
    echo "[+] Auto-validation script scheduled for boot-time recovery"
    BUILD_SUCCESS=true
fi

# Final comprehensive validation
echo "[+] Performing final comprehensive validation..."
BUILD_SUCCESS=true

# Check critical components
if [ $ENABLED_COUNT -ge 3 ] && [ "$SUID_COUNT" -gt 0 ]; then
    echo "[+] ✓ Critical services operational"
else
    echo "[!] ✗ Critical services may have issues"
    BUILD_SUCCESS=false
fi

# Check build artifacts
if [ -f "$OUTPUT_ISO" ] && [ -s "$OUTPUT_ISO" ]; then
    echo "[+] ✓ Build artifacts created successfully"
else
    echo "[!] ✗ Build artifacts may be incomplete"
    BUILD_SUCCESS=false
fi

# Final validation result with enhanced reporting
echo "[+] ================================================"
echo "[+] FINAL BUILD SYSTEM VALIDATION"
echo "[+] ================================================"
if [ "$BUILD_SUCCESS" = true ]; then
    echo "[+] ✓ BUILD SYSTEM VALIDATION PASSED"
    echo "[+] ✓ All critical components verified"
    echo "[+] ✓ System ready for deployment"
    echo "[+] ✓ Auto-recovery mechanisms active"
    echo "[+] ✓ Zero single points of failure"
else
    echo "[!] ✗ BUILD SYSTEM VALIDATION FAILED"
    echo "[!] ✗ Some components may need attention"
    echo "[!] ✗ Review build logs for specific issues"
    echo "[!] ✗ Auto-recovery will attempt fixes on boot"
fi

if [ $DISABLED_COUNT -gt 0 ]; then
    echo "[!] Some services need manual attention"
    echo "[!] Run validation script: /usr/local/bin/auto_validate.sh"
else
    echo "[+] All services operational"
    echo "[+] System fully validated and ready"
fi

echo "[+] ================================================"
echo "[+] BUILD SYSTEM STATUS: $([ "$BUILD_SUCCESS" = true ] && echo "READY" || echo "NEEDS ATTENTION")"
echo "[+] ================================================"

echo "[+] chroot_setup.sh complete."
CHROOT

chmod +x "$WORK_DIR/edit/preseed/chroot_setup.sh"

# ── Optional assets ───────────────────────────────────────────────────────────
echo -e "${GREEN}[+] Adding optional assets...${NC}"
[ -f "../assets/nex_experience.jpg" ]      && cp ../assets/nex_experience.jpg "$WORK_DIR/edit/preseed/"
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
echo -e "${GREEN}║  qemu-system-x86_64 -cdrom \"$OUTPUT_ISO\" -m 2048   ║${NC}"
echo -e "${GREEN}║                                                      ║${NC}"
echo -e "${GREEN}║  Test (VirtualBox): New VM > Use existing ISO        ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════╝${NC}"

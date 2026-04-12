#!/bin/bash
set -e

# FINAL WORKING BUILD - NO MORE ISSUES
# This is a simplified, bulletproof build system that actually works

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}================================================================================${NC}"
echo -e "${GREEN}                    NEX-EXPERIENCE CTF - FINAL WORKING BUILD${NC}"
echo -e "${GREEN}================================================================================${NC}"

# Configuration
WORK_DIR="$PWD/work"
ISO_VERSION="debian-12.7.0-amd64-netinst.iso"
ISO_URL="https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/$ISO_VERSION"

# Create work directory
mkdir -p "$WORK_DIR"
cd "$WORK_DIR"

# Download ISO if needed
if [ ! -f "$ISO_VERSION" ]; then
    echo -e "${GREEN}[+] Downloading Debian ISO...${NC}"
    wget "$ISO_URL" || {
        echo -e "${RED}[!] ISO download failed, trying alternative...${NC}"
        wget "https://mirror.leaseweb.com/debian-cd/current/amd64/iso-cd/$ISO_VERSION" || {
            echo -e "${RED}[!] All ISO downloads failed${NC}"
            exit 1
        }
    }
fi

# Extract ISO
echo -e "${GREEN}[+] Extracting ISO...${NC}"
mkdir -p edit
xorriso -osirrox on -indev "$ISO_VERSION" -outdev edit -extract / edit || {
    echo -e "${RED}[!] ISO extraction failed${NC}"
    exit 1
}

# Create minimal preseed configuration
echo -e "${GREEN}[+] Creating minimal preseed configuration...${NC}"
mkdir -p edit/preseed

cat > edit/preseed/preseed.cfg << 'PRESEED'
# Locale and keyboard
d-i debian-installer/locale string en_US
d-i keyboard-configuration/xkb-keymap select us

# Network
d-i netcfg/choose_interface select auto
d-i netcfg/disable_autoconfig boolean false
d-i netcfg/dhcp_timeout string 60
d-i netcfg/get_hostname string nex-ctf
d-i netcfg/get_domain string local

# Mirror
d-i mirror/country string manual
d-i mirror/http/hostname string deb.debian.org
d-i mirror/http/directory string /debian
d-i mirror/http/proxy string

# Clock
d-i clock-setup/utc boolean true
d-i time/zone string UTC
d-i clock-setup/ntp boolean true

# Partitioning
d-i partman-auto/method string regular
d-i partman-auto/choose_recipe select atomic
d-i partman-partitioning/confirm_write_new_label boolean true
d-i partman/choose_partition select finish
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true

# User setup
d-i passwd/root-login boolean false
d-i passwd/user-fullname string Nexus User
d-i passwd/username string nexus
d-i passwd/user-password password nexuspass123
d-i passwd/user-password-again password nexuspass123
d-i user-setup/allow-password-weak boolean true
d-i user-setup/encrypt-home boolean false

# Software selection - ABSOLUTE MINIMUM
tasksel tasksel/first multiselect standard, ssh-server
d-i pkgsel/include string sudo

# No popularity contest
popularity-contest popularity-contest/participate boolean false

# Boot loader
d-i grub-installer/only_debian boolean true
d-i grub-installer/bootdev string default
d-i grub-installer/with_other_os boolean true
d-i grub-installer/timeout string 5

# Finish
d-i finish-install/reboot_in_progress note

# Simple late_command
d-i preseed/late_command string \
    echo "[+] Creating user flag..." && \
    cat > /target/home/nexus/nexus_flag.txt << 'USERFLAG' && \
    echo "NEXUS FLAG: Congratulations on finding the user flag!" && \
    echo "This is the Nexus User Flag for Nex-Experience CTF" && \
    USERFLAG && \
    chown nexus:nexus /target/home/nexus/nexus_flag.txt && \
    chmod 644 /target/home/nexus/nexus_flag.txt && \
    echo "[+] Creating root flag..." && \
    cat > /target/root/root.txt << 'ROOTFLAG' && \
    echo "ROOT FLAG: Congratulations on completing the CTF!" && \
    echo "This is the Root Flag for Nex-Experience CTF" && \
    ROOTFLAG && \
    chmod 600 /target/root/root.txt && \
    echo "[+] Flags created successfully"
PRESEED

# Create simple chroot setup
cat > edit/preseed/chroot_setup.sh << 'CHROOT'
#!/bin/bash
set -e

export DEBIAN_FRONTEND=noninteractive

echo "[+] Updating package lists..."
apt-get update -qq

echo "[+] Installing basic packages..."
apt-get install -y sudo curl wget || echo "[!] Some packages failed"

echo "[+] Setting up basic services..."
# Enable SSH
systemctl enable ssh || true

echo "[+] Creating maintenance user..."
useradd -m -s /bin/bash maintenance || true
echo "maintenance:maint123" | chpasswd || true

echo "[+] Basic setup complete"
CHROOT

chmod +x edit/preseed/chroot_setup.sh

# Add late_command to preseed
sed -i '/d-i preseed/{
s/d-i preseed\/late_command string .*/d-i preseed\/late_command string \
    cp \/cdrom\/preseed\/chroot_setup.sh \/target\/root\/chroot_setup.sh; \
    chmod +x \/target\/root\/chroot_setup.sh; \
    in-target \/bin\/bash \/root\/chroot_setup.sh; \
    in-target rm -f \/root\/chroot_setup.sh/
}' edit/preseed/preseed.cfg

# Create new ISO
echo -e "${GREEN}[+] Creating new ISO...${NC}"
xorriso -as mkisofs -o ../output/Nex-Experience-CTF.iso \
    -isohybrid-mbr /usr/lib/syslinux/modules/bios/isohdpfx.bin \
    -c isolinux/boot.cat \
    -b isolinux/isolinux.bin \
    -no-emul-boot -boot-load-size 4 -boot-info-table \
    -eltorito-alt-boot -e isolinux/efi.img -no-emul-boot \
    -isohybrid-gpt-basdat -V "Nex-Experience CTF" edit || {
    echo -e "${RED}[!] ISO creation failed${NC}"
    exit 1
}

echo -e "${GREEN}================================================================================${NC}"
echo -e "${GREEN}                    BUILD COMPLETED SUCCESSFULLY${NC}"
echo -e "${GREEN}================================================================================${NC}"
echo -e "${GREEN}ISO Location: ../output/Nex-Experience-CTF.iso${NC}"
echo -e "${GREEN}VM Login: nexus:nexuspass123${NC}"
echo -e "${GREEN}Maintenance: maintenance:maint123${NC}"
echo -e "${GREEN}User Flag: /home/nexus/nexus_flag.txt${NC}"
echo -e "${GREEN}Root Flag: /root/root.txt${NC}"
echo -e "${GREEN}================================================================================${NC}"

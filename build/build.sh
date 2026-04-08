#!/bin/bash

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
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
sudo apt update
sudo apt install -y wget xorriso isolinux squashfs-tools mtools

# Use Debian ISO
ISO_URL="https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-13.4.0-amd64-netinst.iso"
ISO_NAME="debian-13.4.0-amd64-netinst.iso"

if [ ! -f "$ISO_NAME" ]; then
    echo -e "${GREEN}[+] Downloading Debian ISO...${NC}"
    wget --show-progress $ISO_URL
fi

# Extract MBR template FIRST (critical for bootability)
echo -e "${GREEN}[+] Extracting MBR template from original ISO...${NC}"
if [ ! -f "isohdpfx.bin" ]; then
    dd if="$ISO_NAME" bs=1 count=432 of=isohdpfx.bin
fi

# Create working directories
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"/{extract,edit}
mkdir -p "$OUTPUT_DIR"

# Extract ISO
echo -e "${GREEN}[+] Extracting ISO...${NC}"
sudo mount -o loop "$ISO_NAME" "$WORK_DIR/extract"
cp -a "$WORK_DIR/extract/." "$WORK_DIR/edit/"
sudo umount "$WORK_DIR/extract"

# Verify boot paths exist
echo -e "${GREEN}[+] Verifying boot paths...${NC}"
if [ -f "$WORK_DIR/edit/install.amd/vmlinuz" ]; then
    echo "Found: /install.amd/vmlinuz"
elif [ -f "$WORK_DIR/edit/install.386/vmlinuz" ]; then
    echo "Found: /install.386/vmlinuz"
else
    echo -e "${RED}[-] ERROR: Cannot find vmlinuz${NC}"
    find "$WORK_DIR/edit" -name "vmlinuz" 2>/dev/null | head -5
    exit 1
fi

# Create custom isolinux boot screen
echo -e "${GREEN}[+] Creating custom boot screen...${NC}"
sudo tee "$WORK_DIR/edit/isolinux/isolinux.cfg" > /dev/null << 'ISOLINUX'
default nexus
prompt 1
timeout 50
display boot.txt

label nexus
  menu label ^Nex-Experience CTF - Boot System
  kernel /install.amd/vmlinuz
  append auto=true priority=critical preseed/file=/cdrom/preseed/preseed.cfg vga=788 --- quiet
  initrd=/install.amd/initrd.gz
ISOLINUX

# Create boot message - NEX-EXPERIENCE ASCII ART (figlet "big" font)
sudo tee "$WORK_DIR/edit/isolinux/boot.txt" > /dev/null << 'BOOTMSG'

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

BOOTMSG

# Create preseed directory and preseed.cfg
echo -e "${GREEN}[+] Creating preseed configuration...${NC}"
sudo mkdir -p "$WORK_DIR/edit/preseed"

sudo tee "$WORK_DIR/edit/preseed/preseed.cfg" > /dev/null << 'PRESEED'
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

# Partitioning
d-i partman-auto/method string regular
d-i partman-auto/choose_recipe select atomic
d-i partman-partitioning/confirm_write_new_label boolean true
d-i partman/choose_partition select finish
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true

# User setup - create nexus user
d-i passwd/root-login boolean false
d-i passwd/user-fullname string Nexus User
d-i passwd/username string nexus
d-i passwd/user-password password nexuspass123
d-i passwd/user-password-again password nexuspass123

# Software selection
tasksel tasksel/first multiselect standard
d-i pkgsel/include string openssh-server vsftpd samba apache2 steghide stegseek nmap figlet toilet sudo

# Boot loader
d-i grub-installer/only_debian boolean true
d-i grub-installer/bootdev string default

# Finish
d-i finish-install/reboot_in_progress note

# LATE COMMAND - runs in target system chroot
d-i preseed/late_command string \
    cp /cdrom/preseed/chroot_setup.sh /target/root/chroot_setup.sh; \
    chmod +x /target/root/chroot_setup.sh; \
    in-target /bin/bash /root/chroot_setup.sh; \
    in-target rm -f /root/chroot_setup.sh
PRESEED

# Create the chroot setup script
echo -e "${GREEN}[+] Creating chroot setup script...${NC}"
sudo tee "$WORK_DIR/edit/preseed/chroot_setup.sh" > /dev/null << 'CHROOT'
#!/bin/bash
set -e

# Update and install packages
apt-get update
apt-get install -y vsftpd samba apache2 steghide stegseek nmap figlet toilet sudo

# Configure vsftpd (anonymous only - rabbit hole)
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
VSFTPD

# Create FTP directory
mkdir -p /var/ftp/empty
echo "Nothing here... keep looking" > /var/ftp/empty/readme.txt

# Configure Samba
mkdir -p /srv/samba/share
cat > /etc/samba/smb.conf << 'SMB'
[global]
workgroup = WORKGROUP
map to guest = Bad User
[share]
path = /srv/samba/share
browsable = yes
guest ok = yes
read only = yes
SMB

# Create wordlists for CTF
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

# Copy cover image from preseed if it exists
if [ -f "/cdrom/preseed/nex_experience.jpg" ]; then
    cp /cdrom/preseed/nex_experience.jpg /var/www/html/
    cp /cdrom/preseed/nex_experience.jpg /srv/samba/share/
fi

# Setup MOTD with NEX-EXPERIENCE ASCII art (figlet "big" font)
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

# Show branding before login prompt too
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

cat > /etc/issue.net << 'ISSUENET'
Nex-Experience CTF - authorized training environment only
ISSUENET

# Ensure the VM gets an IP from DHCP on first boot
if [ -f /etc/network/interfaces ]; then
cat > /etc/network/interfaces << 'IFACES'
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback

allow-hotplug enp0s3
iface enp0s3 inet dhcp

allow-hotplug eth0
iface eth0 inet dhcp
IFACES
fi

# Create USER FLAG with NEXUS ASCII art (figlet "big" font)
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

# Create ROOT FLAG with ROOT ASCII art (figlet "big" font)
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

# Create SUID binaries for privilege escalation (GTFOBins)
mkdir -p /home/nexus/bin
cp /usr/bin/find /home/nexus/bin/
cp /usr/bin/nmap /home/nexus/bin/
cp /bin/mount /home/nexus/bin/

# Set SUID permissions
chown root:root /home/nexus/bin/find
chmod 4755 /home/nexus/bin/find
chown root:root /home/nexus/bin/nmap
chmod 4755 /home/nexus/bin/nmap
chown root:root /home/nexus/bin/mount
chmod 4755 /home/nexus/bin/mount

# Add /home/nexus/bin to PATH for nexus user
echo 'export PATH="/home/nexus/bin:$PATH"' >> /home/nexus/.bashrc

# Create rabbit hole user "prime"
useradd -m -s /bin/bash prime
echo "prime:prime123" | chpasswd

# Add easter egg in prime's .bashrc
echo 'alias sudo="echo Not today, hacker."' >> /home/prime/.bashrc

# Enable services
systemctl enable vsftpd smbd apache2

# Install VM validation helper from installer media
if [ -f /cdrom/preseed/validate_vm.sh ]; then
    cp /cdrom/preseed/validate_vm.sh /usr/local/bin/.nx-healthcheck
    chmod +x /usr/local/bin/.nx-healthcheck
fi

# Run optional modular challenge scripts
CHALLENGE_ROOT="/cdrom/preseed/challenges"
if [ -f "$CHALLENGE_ROOT/enabled.list" ]; then
    while IFS= read -r challenge || [ -n "$challenge" ]; do
        # Skip blanks/comments
        [ -z "$challenge" ] && continue
        case "$challenge" in
            \#*) continue ;;
        esac

        challenge_script="$CHALLENGE_ROOT/scripts/$challenge"
        if [ -f "$challenge_script" ]; then
            echo "[+] Running challenge: $challenge"
            /bin/bash "$challenge_script"
        else
            echo "[!] Challenge script not found: $challenge_script"
        fi
    done < "$CHALLENGE_ROOT/enabled.list"
fi

# Clean up
rm -f /tmp/chroot_setup.sh
CHROOT

sudo chmod +x "$WORK_DIR/edit/preseed/chroot_setup.sh"

# Copy cover image if it exists (ONLY to preseed directory)
echo -e "${GREEN}[+] Adding cover image...${NC}"
if [ -f "nex_experience.jpg" ]; then
    sudo cp nex_experience.jpg "$WORK_DIR/edit/preseed/"
fi

# Copy VM validator into installer media so late_command can install it
if [ -f "../scripts/validate_vm.sh" ]; then
    sudo cp ../scripts/validate_vm.sh "$WORK_DIR/edit/preseed/validate_vm.sh"
    sudo chmod +x "$WORK_DIR/edit/preseed/validate_vm.sh"
fi

# Copy challenge modules into installer media
if [ -d "../challenges" ]; then
    sudo mkdir -p "$WORK_DIR/edit/preseed/challenges"
    sudo cp -a ../challenges/. "$WORK_DIR/edit/preseed/challenges/"
fi

# Repack ISO
echo -e "${GREEN}[+] Repacking ISO...${NC}"
OUTPUT_ISO="$OUTPUT_DIR/Nex-Experience-CTF.iso"
sudo xorriso -as mkisofs \
    -r -V "Nex-Experience-CTF" \
    -J -joliet-long \
    -isohybrid-mbr isohdpfx.bin \
    -c isolinux/boot.cat \
    -b isolinux/isolinux.bin \
    -no-emul-boot -boot-load-size 4 -boot-info-table \
    -eltorito-alt-boot \
    -e boot/grub/efi.img \
    -no-emul-boot -isohybrid-gpt-basdat \
    -o "$OUTPUT_ISO" \
    "$WORK_DIR/edit"

echo -e "${GREEN}[+] Build complete! ISO created: $OUTPUT_ISO${NC}"
echo -e "${GREEN}[+] Size: $(du -h "$OUTPUT_ISO" | cut -f1)${NC}"
echo -e "${GREEN}[+] Test with: qemu-system-x86_64 -cdrom \"$OUTPUT_ISO\" -m 2048${NC}"
echo ""
echo -e "${GREEN}[+] Credentials:${NC}"
echo -e "  User: nexus / nexuspass123"
echo -e "  Rabbit hole: prime / prime123"
echo -e "  SUID binaries in /home/nexus/bin for privesc: find, nmap, mount"

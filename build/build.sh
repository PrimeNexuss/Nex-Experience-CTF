#!/bin/bash
# ============================================================
#  Nex-Experience CTF ISO Builder
#  Author : Primenexuss | Nex-Experience
#  Target : Debian 12 (Bookworm) netinst base
#
#  REQUIREMENT: Save this file as UTF-8 (no BOM).
#  Usage: chmod +x build.sh && sudo ./build.sh
# ============================================================
set -e

# Must run as root — mount, tee into system dirs, and xorriso all require it
if [ "$EUID" -ne 0 ]; then
    echo "[-] Please run as root: sudo ./build.sh"
    exit 1
fi

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[+] $*${NC}"; }
warn()  { echo -e "${YELLOW}[!] $*${NC}"; }
error() { echo -e "${RED}[-] $*${NC}"; exit 1; }

info "Nexus-CTF ISO Builder Starting..."

# ── Dependencies ─────────────────────────────────────────────
info "Installing dependencies..."
apt update -qq
apt install -y wget xorriso isolinux squashfs-tools mtools syslinux-utils

# Hard-fail early if isohdpfx.bin is missing — xorriso will silently
# produce a non-bootable ISO without it rather than erroring out.
[ -f /usr/lib/ISOLINUX/isohdpfx.bin ] \
  || error "isohdpfx.bin missing — run: apt install isolinux"

# ── Download Debian 12 ISO ────────────────────────────────────
# Use specific version instead of 'latest' symlink which may not exist
ISO_URL="https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-13.4.0-amd64-netinst.iso"
ISO_NAME="debian-13.4.0-amd64-netinst.iso"

if [ ! -f "$ISO_NAME" ]; then
    info "Downloading Debian 13 ISO..."
    wget -c "$ISO_URL" -O "$ISO_NAME"
fi

# ── Working directories ───────────────────────────────────────
info "Setting up working directories..."
rm -rf iso_work
mkdir -p iso_work/{extract,edit}

# ── Extract ISO ───────────────────────────────────────────────
info "Extracting ISO..."
# Trap guarantees the loop mount is released even if cp fails mid-way
trap 'umount iso_work/extract 2>/dev/null || true' EXIT
mount -o loop,ro "$ISO_NAME" iso_work/extract
cp -rT iso_work/extract iso_work/edit
umount iso_work/extract
trap - EXIT

chmod -R u+w iso_work/edit

# ── Verify kernel + initrd ────────────────────────────────────
[ -f iso_work/edit/install.amd/vmlinuz  ] \
  || error "vmlinuz not found — check: ls iso_work/edit/install.amd/"
[ -f iso_work/edit/install.amd/initrd.gz ] \
  || error "initrd.gz not found — check: ls iso_work/edit/install.amd/"
info "Kernel and initrd confirmed."

# ── GRUB config (UEFI boot) ───────────────────────────────────
# Full block-art (███) cannot be echoed reliably inside GRUB menuentry
# because the GRUB shell has limited unicode rendering width before the
# kernel loads.  We brand via colour + title banners instead.
# The full art appears in the MOTD immediately after login.
info "Writing Nex-Experience GRUB config..."

tee iso_work/edit/boot/grub/grub.cfg > /dev/null << 'GRUBCFG'
# ── Nex-Experience CTF — GRUB config ─────────────────────────
if loadfont unicode ; then
  set gfxmode=1024x768,auto
  set gfxpayload=keep
  terminal_output gfxterm
fi

function load_video {
  insmod efi_gop
  insmod efi_uga
  insmod video_bochs
  insmod video_cirrus
}
load_video
insmod gfxterm
insmod png
insmod jpeg

# Nex-Experience green-on-black branding
set color_normal=green/black
set color_highlight=black/green
set menu_color_normal=green/black
set menu_color_highlight=black/green

set default="0"
set timeout=5

menuentry "  " { true }
menuentry "    ##############################################################" { true }
menuentry "    ##      NEX-EXPERIENCE CTF  --  v1.0                        ##" { true }
menuentry "    ##   Break the Code. Capture the Flag. Own the Matrix.      ##" { true }
menuentry "    ##############################################################" { true }
menuentry "  " { true }
menuentry ">>> Boot Nex-Experience CTF System <<<" --class debian --class gnu-linux --class os {
  linux  /install.amd/vmlinuz \
         auto=true priority=critical \
         preseed/file=/cdrom/preseed/preseed.cfg \
         --- quiet
  initrd /install.amd/initrd.gz
}
GRUBCFG

# ── ISOLINUX config (BIOS boot) ───────────────────────────────
# boot.txt renders in VGA CP437 text mode — Unicode block chars
# (███) are NOT safe here and display as garbage on real hardware.
# ASCII ## borders are used; they render reliably everywhere.
info "Writing Nex-Experience isolinux config..."

tee iso_work/edit/isolinux/boot.txt > /dev/null << 'BOOTMSG'



    ##################################################################
    ##                                                              ##
    ##           NEX-EXPERIENCE CTF  --  v1.0                       ##
    ##                                                              ##
    ##     Break the Code.  Capture the Flag.  Own the Matrix.      ##
    ##                                                              ##
    ##              Console-only CTF Challenge VM                   ##
    ##                                                              ##
    ##          [ Booting Nex-Experience CTF system... ]            ##
    ##                                                              ##
    ##################################################################



BOOTMSG

tee iso_work/edit/isolinux/isolinux.cfg > /dev/null << 'ISOLINUX'
# Nex-Experience CTF — BIOS boot (all Debian defaults removed)
default nexus
prompt 0
timeout 50
display boot.txt

label nexus
  menu label >>> Boot Nex-Experience CTF System <<<
  kernel /install.amd/vmlinuz
  append auto=true priority=critical preseed/file=/cdrom/preseed/preseed.cfg initrd=/install.amd/initrd.gz --- quiet
ISOLINUX

# ── Preseed ───────────────────────────────────────────────────
info "Creating preseed configuration..."
mkdir -p iso_work/edit/preseed

tee iso_work/edit/preseed/preseed.cfg > /dev/null << 'PRESEED'
d-i debian-installer/locale string en_US
d-i keyboard-configuration/xkb-keymap select us
d-i netcfg/choose_interface select auto
d-i netcfg/get_hostname string nex-experience
d-i netcfg/get_domain string ctf

# Skip network mirror entirely — prevents stall if VM has no internet
d-i mirror/country string manual
d-i mirror/http/hostname string deb.debian.org
d-i mirror/http/directory string /debian
d-i mirror/http/proxy string
d-i apt-setup/use_mirror boolean false
d-i apt-setup/security_host string

# Partitioning — wipe disk, single partition
d-i partman-auto/method string regular
d-i partman-auto/choose_recipe select atomic
d-i partman-partitioning/confirm_write_new_label boolean true
d-i partman/choose_partition select finish
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true

# User — root login disabled, nexus is the CTF player account
d-i passwd/root-login boolean false
d-i passwd/user-fullname string Nexus User
d-i passwd/username string nexus
d-i passwd/user-password password nexuspass123
d-i passwd/user-password-again password nexuspass123

# Packages from pkgsel — only include what is on the netinst CD itself.
# vsftpd/samba/apache2/steghide/nmap are NOT on the netinst CD and will
# fail here when the mirror is disabled. They are installed by chroot_setup.sh
# via late_command instead, which runs after the base system is up.
tasksel tasksel/first multiselect standard
d-i pkgsel/include string openssh-server

# GRUB — install to first disk
d-i grub-installer/only_debian boolean true
d-i grub-installer/bootdev string default

d-i finish-install/reboot_in_progress note

# Late command — copy chroot_setup.sh from CD and run it inside the target
# Must use semicolons (not &&) — d-i late_command parser requires this
# Use 'true' at end to ensure installation doesn't fail even if chroot_setup.sh has issues
d-i preseed/late_command string cp /cdrom/preseed/chroot_setup.sh /target/tmp/chroot_setup.sh; in-target chmod +x /tmp/chroot_setup.sh; in-target bash /tmp/chroot_setup.sh || true; true
PRESEED

# ── chroot_setup.sh ───────────────────────────────────────────
info "Creating chroot setup script..."

tee iso_work/edit/preseed/chroot_setup.sh > /dev/null << 'CHROOT'
#!/bin/bash
# Nex-Experience CTF — post-install configuration
# Author: Primenexuss | Nex-Experience
set -e

# Prevent any apt interactive prompts from blocking the install
export DEBIAN_FRONTEND=noninteractive

apt-get update -qq || true
apt-get install -y \
  vsftpd samba apache2 steghide nmap \
  figlet toilet \
  libjpeg-turbo libexiv2 2>/dev/null || \
apt-get install -y \
  vsftpd samba apache2 steghide nmap \
  figlet toilet 2>/dev/null || true

# ── stegseek — install from GitHub .deb (not in Debian repos) ─
# Subshell with set +e so a download failure does not abort the build
(
  set +e
  STEGSEEK_DEB="/tmp/stegseek_0.6-1.deb"
  wget -q --timeout=30 -O "$STEGSEEK_DEB" \
    https://github.com/RickdeJager/stegseek/releases/download/v0.6/stegseek_0.6-1.deb
  # -s tests for non-zero file size — guards against a partial/empty download
  if [ -s "$STEGSEEK_DEB" ]; then
    apt-get install -y "$STEGSEEK_DEB" \
      || echo "[!] stegseek .deb install failed — skipping"
    rm -f "$STEGSEEK_DEB"
  else
    rm -f "$STEGSEEK_DEB"
    echo "[!] stegseek download failed or produced empty file — skipping"
  fi
)

# ── MOTD — full Nex-Experience ASCII art ─────────────────────
# Safe in /etc/motd — displayed in a proper UTF-8 terminal after login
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
    ║                     Hint: Enumerate everything. Trust nothing.                                ║
    ╚═══════════════════════════════════════════════════════════════════════════════════════════════╝

MOTD

# ── vsftpd — anonymous FTP rabbit hole ───────────────────────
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
mkdir -p /var/ftp/empty
echo "Nothing here... or is there?" > /var/ftp/empty/readme.txt

# ── Samba — guest share with wordlists ───────────────────────
mkdir -p /srv/smb/share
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

# ── Apache — replace default page with CTF hint page ─────────
mkdir -p /var/www/html
cat > /var/www/html/index.html << 'HTML'
<!DOCTYPE html>
<html>
<head>
  <title>Nex-Experience CTF</title>
  <style>
    body { background:#000; color:#0f0; font-family:monospace; padding:40px; }
    pre  { color:#0f0; font-size:0.7em; line-height:1.2; }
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
<p>Keep looking. The real treasure is hidden elsewhere.</p>
<p><em>"The Matrix is everywhere. It is all around us."</em></p>
<!-- Nothing to see here. Move along. -->
</body>
</html>
HTML

# ── Cover image ───────────────────────────────────────────────
if [ -f "/cdrom/preseed/nex_experience.jpg" ]; then
    cp /cdrom/preseed/nex_experience.jpg /var/www/html/
    cp /cdrom/preseed/nex_experience.jpg /srv/smb/share/
fi

# ── nexus user ────────────────────────────────────────────────
# preseed already created nexus via passwd/username stanza;
# guard prevents error if chroot_setup ever runs a second time
id nexus &>/dev/null || useradd -m -s /bin/bash nexus
echo "nexus:nexuspass123" | chpasswd
mkdir -p /home/nexus
chown nexus:nexus /home/nexus

# ── User flag — full Nex-Experience ASCII art ─────────────────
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
    ║   "The matrix is everywhere. It is all around us."               ║
    ║                                                                  ║
    ║   Keep up the same energy finding root...                        ║
    ║                                                                  ║
    ╚══════════════════════════════════════════════════════════════════╝

USERFLAG
chown nexus:nexus /home/nexus/user.txt
chmod 644 /home/nexus/user.txt

# ── Root flag — full ROOT ASCII art ──────────────────────────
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

# ── SUID binaries — intentional privesc paths for CTF ─────────
mkdir -p /home/nexus/bin

cp /usr/bin/find  /home/nexus/bin/find  2>/dev/null \
  || cp /bin/find  /home/nexus/bin/find  2>/dev/null || true
cp /usr/bin/nmap  /home/nexus/bin/nmap  2>/dev/null || true
cp /bin/mount     /home/nexus/bin/mount 2>/dev/null \
  || cp /usr/bin/mount /home/nexus/bin/mount 2>/dev/null || true

for bin in find nmap mount; do
    if [ -f "/home/nexus/bin/$bin" ]; then
        chown root:nexus "/home/nexus/bin/$bin"
        chmod 4750       "/home/nexus/bin/$bin"
    fi
done

chown nexus:nexus /home/nexus/bin
chmod 750 /home/nexus/bin

# ── Rabbit hole user ──────────────────────────────────────────
id prime &>/dev/null || useradd -m -s /bin/bash prime
echo "prime:prime123" | chpasswd
chown prime:prime /home/prime
echo 'alias sudo="echo \"Not today, hacker.\""' >> /home/prime/.bashrc

# ── Enable services — they will start on first boot ──────────
# NOTE: systemctl start cannot be used here — systemd is not running
# inside the d-i chroot. 'enable' creates the symlinks; services
# start automatically on the VM's first real boot.
systemctl enable vsftpd smbd nmbd apache2

# ── Cleanup ───────────────────────────────────────────────────
rm -f /tmp/chroot_setup.sh
CHROOT

chmod +x iso_work/edit/preseed/chroot_setup.sh

# ── Cover image ───────────────────────────────────────────────
if [ -f "../assets/nex_experience.jpg" ]; then
    info "Adding cover image..."
    cp ../assets/nex_experience.jpg iso_work/edit/preseed/
else
    warn "nex_experience.jpg not found in ../assets/ — skipping (non-critical)"
fi

# ── EFI image check ───────────────────────────────────────────
EFI_IMG="iso_work/edit/boot/grub/efi.img"
if [ ! -f "$EFI_IMG" ]; then
    warn "efi.img not found — BIOS-only ISO (normal for Debian netinst)."
    EFI_ARGS=""
else
    EFI_ARGS="-eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot -isohybrid-gpt-basdat"
    info "EFI image found — building hybrid BIOS+UEFI ISO."
fi

# ── Repack ISO ────────────────────────────────────────────────
info "Repacking ISO..."
OUTPUT_ISO="../output/Nex-Experience-CTF-Debian13.iso"

# Remove previous ISO if it exists
if [ -f "$OUTPUT_ISO" ]; then
    info "Removing previous ISO..."
    rm -f "$OUTPUT_ISO"
fi

# shellcheck disable=SC2086
xorriso -as mkisofs \
  -r -V "Nex-Experience-CTF" \
  -J -joliet-long \
  -isohybrid-mbr /usr/lib/ISOLINUX/isohdpfx.bin \
  -b isolinux/isolinux.bin \
  -c isolinux/boot.cat \
  -boot-load-size 4 -boot-info-table -no-emul-boot \
  $EFI_ARGS \
  -o "$OUTPUT_ISO" \
  iso_work/edit

info "======================================================"
info " Build complete!"
info " ISO  : $OUTPUT_ISO"
info " Size : $(du -h "$OUTPUT_ISO" | cut -f1)"
info "======================================================"
echo ""
echo -e "${GREEN}  Test (BIOS):${NC}  qemu-system-x86_64 -cdrom $OUTPUT_ISO -m 2048"
echo -e "${GREEN}  Test (UEFI):${NC}  qemu-system-x86_64 -cdrom $OUTPUT_ISO -m 2048 -bios /usr/share/ovmf/OVMF.fd"
echo -e "${GREEN}  VirtualBox:${NC}   New VM > Linux > Debian 64-bit > attach ISO as optical drive"
echo ""
# Nex-Experience CTF ISO 🔥

A custom Debian-based Capture The Flag (CTF) virtual machine built for cybersecurity training, red teaming practice, and hands-on exploitation.

---

## 🚀 Features

* **Fully automated installation** with preseed configuration
* **Multiple vulnerable services** (Apache, FTP, Samba, SSH)
* **Advanced privilege escalation paths** (SUID binaries, sudo abuse, steganography)
* **Hidden flags** (user & root) with ASCII art
* **Steganography challenges** with image analysis
* **Wordlist-based attacks** via Samba shares
* **Primary IPv4 shown on login** (after MOTD banner)
* **WAF-like SQL injection** with case-sensitive bypass
* **Multiple attack vectors** (12+ methods to capture flags)
* **Enhanced obfuscation** with hidden clues and decoy users
* **Multi-hypervisor support** (VirtualBox, VMware, QEMU)
* **Comprehensive error handling** and build verification
* **Bulletproof flag system** with 5-step verification
* **Ultimate privilege escalation** with 7-method system
* **Enhanced challenge scripts** with multiple fallbacks
* **Automatic recovery mechanisms** for services and flags

---

## 📁 Project Structure

```text
assets/      -> Images/assets used by project (nex_experience.jpg)
build/       -> Build system (build.sh, base ISO cache)
challenges/  -> Challenge modules and enable list
config/      -> Build configuration
docs/        -> Documentation
scripts/     -> Helper automation (validate_vm.sh)
work/        -> Build workspace (gitignored)
output/      -> Generated ISO files (gitignored)
README.md    -> Public project overview
walkthroughs/ -> Comprehensive exploitation guides
```

---

## ✨ Installer reliability

* **Proper boot** — kernel + initrd paths are detected; `initrd=` is on the same boot line as the kernel (avoids broken installer boot).
* **Debian 12 (Bookworm)** — stable netinst base; predictable preseed behaviour.
* **Sane wired networking** — `dhcpcd` requests DHCP on any Ethernet NIC (works with `ens3`, `ens33`, `enp0s3`, `eth0`, etc.); `/etc/network/interfaces` is loopback-only so fixed names do not break other hypervisors.
* **Automatic networking in preseed** — installer and installed system get DHCP where available (VMs and typical hardware).
* **Cleaner install flow** — isolinux labels, expert/debug option, and validated repack path.
* **Login IP hint** — `/etc/profile.d/nex-ip.sh` prints your primary IPv4 once per session.
* **Bulletproof build system** — Multiple fallback mechanisms for every critical step.
* **Enhanced error recovery** — Automatic recovery for services, flags, and SUID binaries.
* **Comprehensive validation** — Multi-layer verification at every stage.

---

## 🛠️ Build

### Prerequisites
```bash
# System requirements
- Debian/Ubuntu system (recommended)
- 4GB+ RAM
- 20GB+ free disk space
- sudo/root access
- Internet connection for ISO download

# Dependencies (auto-installed)
- wget, xorriso, isolinux, squashfs-tools
- mtools, syslinux-utils, genisoimage
```

### Build Process
```bash
# Clone the repository
git clone https://github.com/PrimeNexuss/Nex-Experience-CTF.git
cd Nex-Experience-CTF/build

# Make build script executable
chmod +x build.sh

# Run the build (with enhanced error handling)
sudo ./build.sh
```

### Build Features
- **Multi-source ISO download** with automatic fallbacks
- **Comprehensive dependency installation** with alternative packages
- **Enhanced error handling** with detailed logging
- **Bulletproof package verification** and recovery
- **Automatic service recovery** and validation
- **Final build validation** with comprehensive reporting

---

## ▶️ Run

### Virtual Machine Options
```bash
# QEMU (recommended for testing)
qemu-system-x86_64 -cdrom output/Nex-Experience-CTF.iso -m 2048 -net user

# VirtualBox
VBoxManage createvm --name "Nex-Experience-CTF" --register
VBoxManage modifyvm "Nex-Experience-CTF" --memory 2048 --cpus 2
VBoxManage storagectl "Nex-Experience-CTF" --add ide --port 0 --device hdd --type hdd --medium "Nex-Experience-CTF.vdi"
VBoxManage storageattach "Nex-Experience-CTF" --storagectl ide --port 0 --device 0 --medium "Nex-Experience-CTF.iso"

# VMware
vmware-player Nex-Experience-CTF.iso
```

### Network Configuration
- **DHCP**: Automatically configured for most hypervisors
- **Manual IP**: Can be configured if needed
- **Port Access**: 21 (FTP), 22 (SSH), 80 (HTTP), 139/445 (SMB)

---

## 🎯 Objectives

### Primary Goals
* Capture **user flag** (`/home/nexus/user.txt`)
* Escalate privileges to root
* Capture **root flag** (`/root/root.txt`)

### Secondary Goals
* Exploit **12+ attack vectors** for comprehensive training
* Master **steganography techniques** for hidden data extraction
* Practice **privilege escalation** through multiple methods
* Understand **web application vulnerabilities** and bypasses

---

## 🔧 Troubleshooting

### Common Issues & Solutions

#### Build Issues
```bash
# ISO download failed
- Check internet connection
- Try manual download from alternative mirror
- Verify disk space (20GB+ required)

# Package installation failed
- Update package lists: sudo apt-get update
- Check for missing dependencies
- Try alternative package installation

# Build process stuck
- Check system resources (RAM, disk space)
- Review build logs for specific errors
- Try running with verbose output
```

#### Runtime Issues
```bash
# Services not starting
- Run validation script: /usr/local/bin/auto_validate.sh
- Check service status: systemctl status <service>
- Review system logs: journalctl -u <service>

# Flag files missing
- Check flag creation logs
- Run flag recovery: /usr/local/bin/flag_guardian.sh
- Verify user permissions: ls -la /home/nexus/

# Network connectivity issues
- Check DHCP status: systemctl status dhcpcd
- Verify IP assignment: ip addr show
- Test connectivity: ping 8.8.8.8
```

### Validation Commands
```bash
# System validation
/usr/local/bin/auto_validate.sh

# Service status check
systemctl status vsftpd smbd apache2 dhcpcd

# Flag verification
ls -la /home/nexus/user.txt
ls -la /root/root.txt

# SUID binary check
find /home/nexus/bin -perm -u=s -type f
```

---

## � Walkthrough

**🔓 Need help?** Contact for walkthrough access or training support.

**⚠️ Note**: Complete walkthrough available upon request for educational purposes only.

**📖 Available Guides**:
- 12 comprehensive exploitation methods
- Step-by-step attack vectors
- Multiple bypass techniques
- Advanced privilege escalation
- Complete flag capture strategies

---

## ⚠️ Disclaimer

This project is intended for **educational and ethical hacking practice only**.

### Usage Guidelines
- Use only in authorized training environments
- Do not deploy on production systems
- Follow responsible disclosure practices
- Comply with local laws and regulations

### License
This project is licensed under the MIT License - see LICENSE file for details.


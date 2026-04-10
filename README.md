# Nex-Experience CTF ISO 🔥

A custom Debian-based Capture The Flag (CTF) virtual machine built for cybersecurity training, red teaming practice, and hands-on exploitation.

---

## 🚀 Features

<<<<<<< HEAD
* Fully automated installation
* Vulnerable services
* Privilege escalation paths
* Hidden flags (user & root)
* Steganography challenges
* Wordlist-based attacks
* Primary **IPv4 shown on login**
=======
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
>>>>>>> 5997332 (build complete)

---

## 📁 Project Structure

```text
assets/      -> Images/assets used by project (nex_experience.jpg)
build/       -> Build system (build.sh, base ISO cache)
challenges/  -> Challenge modules and enable list
config/      -> Build configuration
docs/        -> Documentation
<<<<<<< HEAD
scripts/     -> Helper automation (`validate_vm.sh`)
work/        -> Temporary build workspace
output/      -> Generated ISO (should go in here)
README.md    -> Public project overview
=======
scripts/     -> Helper automation (validate_vm.sh)
work/        -> Build workspace (gitignored)
output/      -> Generated ISO files (gitignored)
>>>>>>> 5997332 (build complete)
```
## ✨ Installer reliability

* **Proper boot** — kernel + initrd paths are detected; `initrd=` is on the same boot line as the kernel (avoids broken installer boot).
* **Debian 12 (Bookworm)** — stable netinst base; predictable preseed behaviour.
* **Sane wired networking** — `dhcpcd` requests DHCP on any Ethernet NIC (works with `ens3`, `ens33`, `enp0s3`, `eth0`, etc.); `/etc/network/interfaces` is loopback-only so fixed names do not break other hypervisors.
* **Automatic networking in preseed** — installer and installed system get DHCP where available (VMs and typical hardware).
* **Cleaner install flow** — isolinux labels, expert/debug option, and validated repack path.
* **Login IP hint** — `/etc/profile.d/nex-ip.sh` prints your primary IPv4 once per session.

---

## 🛠️ Build

```bash
git clone https://github.com/PrimeNexuss/Nex-Experience-CTF.git
cd Nex-Experience-CTF/build
chmod +x build.sh
sudo ./build.sh
```

---

## ▶️ Run

```bash
qemu-system-x86_64 -cdrom output/Nex-Experience-CTF.iso -m 2048
```

---

## 🎯 Objectives

* Capture **user flag**
* Escalate privileges
* Capture **root flag**

---

## 📋 Walkthrough

**📄 Complete walkthrough available in [WALKTHROUGH.md](WALKTHROUGH.md)**

The comprehensive guide includes:
- **Phase 1**: Initial reconnaissance and service discovery
- **Phase 2**: Web SQL injection with WAF bypass techniques  
- **Phase 3**: Steganography analysis and password extraction
- **Phase 4**: Local privilege escalation via sudo abuse
- **Phase 5**: Alternative SUID binary exploitation
- **Phase 6**: Flag capture and completion

**⚠️ Note**: WALKTHROUGH.md contains complete solutions and spoilers. For educational purposes only.

**📧 Need help?** Contact for walkthrough access or training support.

---

## ⚠️ Disclaimer

This project is intended for **educational and ethical hacking practice only**.


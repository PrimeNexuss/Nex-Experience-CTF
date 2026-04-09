# Nex-Experience CTF ISO 🔥

A custom Debian-based Capture The Flag (CTF) virtual machine built for cybersecurity training, red teaming practice, and hands-on exploitation.

---

## 🚀 Features

* Fully automated installation
* Vulnerable services
* Privilege escalation paths
* Hidden flags (user & root)
* Steganography challenges
* Wordlist-based attacks
* Primary **IPv4 shown on login** (after the MOTD banner)

---

## 📁 Project Structure

```text
assets/      -> Images/assets used by the project
build/       -> Build system (`build.sh`, base ISO cache)
challenges/  -> Challenge modules and enable list
config/      -> Build configuration
docs/        -> Documentation
scripts/     -> Helper automation (`validate_vm.sh`)
work/        -> Temporary build workspace
output/      -> Generated ISO (ignored)
README.md    -> Public project overview
```

---

## ✨ Installer reliability

* **Proper boot** — kernel + initrd paths are detected; `initrd=` is on the same boot line as the kernel (avoids broken installer boot).
* **Debian 12 (Bookworm)** — stable netinst base; predictable preseed behaviour.
* **Sane wired networking** — `dhcpcd` requests DHCP on any Ethernet NIC (works with `ens3`, `ens33`, `enp0s3`, `eth0`, etc.); `/etc/network/interfaces` is loopback-only so fixed names do not break other hypervisors.
* **Automatic networking in preseed** — installer and installed system get DHCP where available (VMs and typical hardware).
* **Cleaner install flow** — isolinux labels, expert/debug option, and validated repack path.
* **Login IP hint** — `/etc/profile.d/nex-ip.sh` prints your primary IPv4 once per session (ASCII MOTD unchanged).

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

## ⚠️ Disclaimer

This project is intended for **educational and ethical hacking practice only**.


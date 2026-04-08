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


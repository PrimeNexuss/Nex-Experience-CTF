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

- `build/`: ISO builder (and cached inputs)
  - `build/build.sh`: main build script
  - `build/debian-13.4.0-amd64-netinst.iso`: upstream Debian installer ISO (cached)
  - `build/isohdpfx.bin`: extracted isohybrid MBR template (cached; can be regenerated)
- `config/`: build/config inputs (e.g. `iso_config`)
- `docs/`: project documentation
- `work/`: build working directory (auto-generated; safe to delete; re-created on build)
- `output/`: final build artifacts (the custom ISO lands here)
- `assets/`: images for documentation/UI (e.g. `assets/nex-experience.png`)
- `scripts/`: reserved for helper scripts (currently empty)

---

## 🛠️ Build

```bash
git clone https://github.com/primenexuss/Nex-Experience-CTF.git
cd Nex-Experience-CTF/build
chmod +x build.sh
./build.sh
```

The output ISO will be written to:

- `output/Nex-Experience-CTF.iso`

---

## ▶️ Run

```bash
qemu-system-x86_64 -cdrom "output/Nex-Experience-CTF.iso" -m 2048
```

## 🎯 Objectives

* Capture **user flag**
* Escalate privileges
* Capture **root flag**

---

## 🔐 Credentials (inside the VM)

- `nexus / nexuspass123`
- Rabbit hole user: `prime / prime123`

---

## ⚠️ Disclaimer

This project is intended for **educational and ethical hacking practice only**.


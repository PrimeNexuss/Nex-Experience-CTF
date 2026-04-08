# Nex-Experience CTF ISO 🔥

Nex-Experience is a Debian-based **CTF virtual machine ISO** for cybersecurity training, red teaming practice, and hands-on exploitation.

## 🚀 Features

- Fully automated installation (preseed)
- Vulnerable services and misconfigurations
- Privilege escalation paths
- Hidden flags (user & root)
- Steganography + wordlist-style challenges

## 📁 Project structure

- `build/` — ISO builder (and cached inputs)
  - `build/build.sh` — main build script
  - `build/debian-13.4.0-amd64-netinst.iso` — upstream Debian installer ISO (cached)
  - `build/isohdpfx.bin` — extracted isohybrid MBR template (cached; regenerable)
- `config/` — build/config inputs (e.g. `config/iso_config`)
- `docs/` — documentation
- `assets/` — images for documentation/UI
- `work/` — build working directory (auto-generated; safe to delete)
- `output/` — build artifacts (final ISO lands here)
- `scripts/` — reserved for helper scripts (currently empty)

## 🛠️ Build

```bash
git clone https://github.com/primenexuss/Nex-Experience-CTF.git
cd Nex-Experience-CTF/build
chmod +x build.sh
./build.sh
```

Output:

- `output/Nex-Experience-CTF.iso`

## ▶️ Run (QEMU)

```bash
qemu-system-x86_64 -cdrom "output/Nex-Experience-CTF.iso" -m 2048
```

## 🎯 Objectives

- Capture the **user flag**
- Escalate privileges
- Capture the **root flag**


## ⚠️ Disclaimer

Educational use only. Do not use against systems you don’t own or have explicit permission to test.


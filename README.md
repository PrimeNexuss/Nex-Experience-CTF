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
- `scripts/` — helper scripts (includes `validate_vm.sh`)

## 🛠️ Build

```bash
git clone https://github.com/primenexuss/Nex-Experience-CTF.git
cd Nex-Experience-CTF/build
chmod +x build.sh
./build.sh
```

Output:

- `output/Nex-Experience-CTF.iso`
- Rebuilding overwrites this same ISO file.

## ▶️ Run (QEMU)

```bash
qemu-system-x86_64 -cdrom "output/Nex-Experience-CTF.iso" -m 2048
```

## ✅ Validate VM

After installation, run:

```bash
/usr/local/bin/.nx-healthcheck
```

To include root-flag validation, run as root:

```bash
sudo /usr/local/bin/.nx-healthcheck
```

The validator checks:
- DHCP/default route and non-loopback IPv4
- Nex-Experience branding in `/etc/issue` and `/etc/motd`
- User flag ASCII heading/body markers
- Root flag ASCII heading/body markers (when run as root)

## 🧩 Add more challenges

Use the modular challenge system in `challenges/`:

- `challenges/enabled.list` controls which challenge scripts run
- `challenges/scripts/*.sh` contains challenge modules

Quick workflow:

1. Create a new script in `challenges/scripts/` (for example `02_custom_challenge.sh`)
2. Add its filename to `challenges/enabled.list`
3. Rebuild the ISO (`./build.sh`)

The builder copies `challenges/` into installer media and runs enabled scripts during VM setup.

## 🎯 Objectives

- Capture the **user flag**
- Escalate privileges
- Capture the **root flag**


## ⚠️ Disclaimer

Educational use only. Do not use against systems you don’t own or have explicit permission to test.


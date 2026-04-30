# Nex-Experience CTF Framework 🔥

> **Enterprise-Grade CTF Training Platform**
> 
> A comprehensive Debian-based Capture The Flag virtual machine framework designed for advanced cybersecurity training and penetration testing education.

---

## 🚀 Quick Start

### Prerequisites
- **Build Machine**: Linux with sudo access
- **Required Packages**: `debootstrap qemu-utils parted kpartx virtualbox`

### Build Instructions
```bash
# Clone the repository
git clone https://github.com/PrimeNexuss/Nex-Experience-CTF-Easy.git
cd Nex-Experience-CTF-Easy/build

# Make build script executable
chmod +x build.sh

# Run the build (requires sudo)
sudo ./build.sh
```

### Output Files
- **Primary**: `Nex-Experience-CTF.ova` (VirtualBox format)
- **Alternative**: `Nex-Experience-CTF.vmdk` (VMware format)
- **Credentials**: Generated in `output/credentials.md` (local only)

---

## 🖥️ VM Deployment

### VirtualBox (Recommended)
```bash
# Import and run
VBoxManage import Nex-Experience-CTF.ova
# Start the VM and enjoy the challenges!
```

### VMware
```bash
# Use the VMDK file
vmware-player Nex-Experience-CTF.vmdk
```

### QEMU
```bash
# Direct boot from image
qemu-system-x86_64 -m 2048 -hda Nex-Experience-CTF.img
```

---

## 🎯 Features

- **23+ Unique Challenges** across multiple exploitation domains
- **Multi-Hypervisor Support** (VirtualBox, VMware, QEMU)
- **Production-Ready Build System** with automatic dependency resolution
- **Secure Credential Management** with local-only storage
- **Enterprise-Grade Security** with realistic attack vectors

---

## 📚 Project Structure

```
Nex-Experience-CTF-Easy/
├── build/                 # Build system and scripts
├── challenges/            # Challenge configurations
├── assets/               # Project assets and media
├── README.md             # This file
├── contributing.md       # Contribution guidelines
└── CODE_OF_CONDUCT.md    # Community guidelines
```

---

## 🛡️ Security

- **No hardcoded credentials** in any scripts
- **Secure password generation** during build process
- **Private documentation** kept local (not in repository)
- **Build artifacts** excluded from version control

---

## 📧 Support

- **Issues**: Report via GitHub Issues
- **Discussions**: Use GitHub Discussions for questions
- **Repository**: https://github.com/PrimeNexuss/Nex-Experience-CTF-Easy

---

## 📄 License

MIT License - See [LICENSE.md](LICENSE.md) for details

---

**Built with ❤️ for the cybersecurity community**

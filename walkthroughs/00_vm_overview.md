# Nex-Experience CTF - VM Overview

## Introduction
Welcome to Nex-Experience CTF! This VM contains 20+ privilege escalation methods and 3 main challenges designed to test your penetration testing skills.

## VM Information
- **OS**: Debian 12 (Bookworm)
- **Architecture**: amd64
- **Build**: Nex-Experience CTF Perfect Build System

## Initial Access
- **Main User**: nexus
- **Password**: nexuspass123
- **Maintenance User**: maintenance
- **Password**: maint123

## Challenge Structure
The VM contains multiple layers of challenges:

### 1. Original Challenges (3)
- **Weak Sudo Vim**: Sudo misconfiguration with vim
- **Web SQLi Portal**: Vulnerable web application
- **Steganography**: Hidden data in images

### 2. Privilege Escalation Methods (20+)
- **SUID Binaries**: Multiple setuid binaries
- **Sudo Misconfigurations**: Various sudo abuses
- **Cron Jobs**: Scheduled task exploitation
- **Writable Files**: World-writable executables
- **Path Manipulation**: Fake command execution
- **Web Injection**: Command injection via web
- **NFS Exports**: Network file system exploits
- **Environment Variables**: LD_PRELOAD and PATH abuse
- **SSH Keys**: Authorized key injection
- **Configuration Files**: Shadow file manipulation

## Network Services
- **SSH**: Port 22
- **HTTP**: Port 80 (Apache)
- **FTP**: Port 21 (vsftpd)
- **Samba**: Port 445 (SMB)

## Flag Locations
- **User Flag**: `/home/nexus/nexus_flag.txt`
- **Root Flag**: `/root/root.txt`

## Getting Started
1. Log in as nexus user
2. Explore the system for privilege escalation vectors
3. Complete challenges to gain access to flags
4. Document your findings

## Tips
- Use `sudo -l` to check sudo permissions
- Look for SUID binaries with `find / -perm -4000 -type f 2>/dev/null`
- Check cron jobs with `cat /etc/cron*`
- Examine web services for vulnerabilities
- Look for world-writable files

Good luck, and remember to think outside the box!

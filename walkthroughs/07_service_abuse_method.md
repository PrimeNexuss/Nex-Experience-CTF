# Method 7: Service Abuse (Intermediate - 20-35 min)

## 🎯 Overview
Exploit misconfigured services for information gathering and access.

## 🔑 Prerequisites
- Service enumeration skills
- Network scanning knowledge
- Service exploitation basics

## 🛠️ Steps

### Step 1: Service Discovery
```bash
nmap -sV -sC <IP>
# Expected services:
# 22/tcp open ssh
# 21/tcp open ftp
# 80/tcp open http
# 139/tcp open netbios-ssn
# 445/tcp open microsoft-ds
```

### Step 2: Service Version Analysis
```bash
# Check for vulnerable versions
nmap -sV --script vuln <IP>

# FTP version check
telnet <IP> 21
# Expected: "vsftpd 3.0.3"
```

### Step 3: Service-Specific Exploitation

#### Method A: FTP Service Abuse
```bash
# Check for anonymous access
ftp <IP>
> anonymous
> any@email.com
> ls -la
> get nex_experience.jpg
> bye

# Look for configuration files
wget ftp://<IP>/vsftpd.conf
```

#### Method B: HTTP Service Abuse
```bash
# Check for default pages
curl http://<IP>/robots.txt
curl http://<IP>/.hidden/
curl http://<IP>/backup/

# Check for directory listing
curl http://<IP>/portal/
# Look for source code leaks
```

#### Method C: Samba Service Abuse
```bash
# Enumerate shares
smbclient -L //<IP>/ -N

# Check for null sessions
rpcclient -U "" -N <IP> -c "srvinfo"
```

### Step 4: Information Gathering
```bash
# Collect credentials from services
# FTP: anonymous access to files
# Samba: wordlists in share
# HTTP: hidden directories and source code

# Combine information for next steps
```

### Step 5: Combine with Other Methods
```bash
# Use FTP files for steganography
# Use Samba wordlists for password spraying
# Use HTTP info for SQL injection
# Use SSH for privilege escalation
```

## 📊 Success Rate
- **Difficulty**: Intermediate
- **Success Rate**: 70%
- **Time Required**: 20-35 minutes

## 💡 Tips
- Services are intentionally misconfigured
- Check for default credentials
- Look for hidden directories and files
- Combine service information for better exploitation

## ⚠️ Notes
- Each service provides different information
- Service abuse alone may not give root
- Best combined with other exploitation methods
- Service logs may record access attempts

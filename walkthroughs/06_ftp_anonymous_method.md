# Method 6: FTP Anonymous Access (Easy - 10-20 min)

## 🎯 Overview
Exploit anonymous FTP access to gather information and files.

## 🔑 Prerequisites
- FTP client tools
- Basic FTP knowledge
- File enumeration skills

## 🛠️ Steps

### Step 1: FTP Enumeration
```bash
# Test anonymous access
ftp <IP>
> anonymous
> any@email.com
> ls -la
> bye
```

### Step 2: File Discovery
```bash
# Expected FTP listing:
drwxr-xr-x    2 0        4096 Mar 15 10:30 .
drwxr-xr-x    2 0        4096 Mar 15 10:30 ..
-rw-r--r--    1 0        1234 Mar 15 10:30 readme.txt
-rw-r--r--    1 0        5678 Mar 15 10:30 nex_experience.jpg
```

### Step 3: Download Files
```bash
# Method A: Interactive
ftp <IP>
> anonymous
> any@email.com
> get readme.txt
> get nex_experience.jpg
> bye

# Method B: Command line
wget ftp://<IP>/readme.txt
wget ftp://<IP>/nex_experience.jpg
```

### Step 4: Analyze FTP Files
```bash
# Check readme.txt for hints
cat readme.txt
# Expected: "Welcome to Nex-Experience FTP server"
# "Check web portal for challenges"
# "Images may contain hidden data"

# Analyze downloaded image (see Method 3)
strings nex_experience.jpg | grep nexus
```

### Step 5: Combine with Other Methods
```bash
# Use FTP files for steganography
# Use FTP info for web exploitation
# Combine with SSH access for full compromise
```

## 📊 Success Rate
- **Difficulty**: Easy
- **Success Rate**: 85%
- **Time Required**: 10-20 minutes

## 💡 Tips
- Anonymous FTP often has useful files
- Check for hidden files (.hidden, .backup)
- Download images for steganography analysis
- Readme files may contain hints

## ⚠️ Notes
- FTP is read-only for anonymous users
- Cannot upload files via FTP
- Combine with other methods for full exploitation
- FTP logs may record access

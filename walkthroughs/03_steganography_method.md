# Method 3: Steganography Challenge

## Overview
This method involves extracting hidden information from image files using steganography techniques. The VM contains a comprehensive steganography challenge with multiple tools and hints.

## 🔑 Prerequisites
- Image analysis tools
- Steganography knowledge
- Password cracking skills

## 🛠️ Steps

### Step 1: Image Acquisition
```bash
# Method A: Web download
wget http://<IP>/nex_experience.jpg

# Method B: Samba download
smbclient //IP/share -N
> get nex_experience.jpg
> quit
```

### Step 2: Basic Analysis

#### Method A: String Analysis (Easiest)
```bash
strings nex_experience.jpg | grep nexus
strings nex_experience.jpg | grep -i password
strings nex_experience.jpg | grep -E "(pass|key|secret)"
```

#### Method B: Metadata Analysis
```bash
exiftool nex_experience.jpg | grep -i comment
exiftool nex_experience.jpg | grep -i password
exiftool nex_experience.jpg | grep nexus
```

#### Method C: Binary Analysis
```bash
hexdump -C nex_experience.jpg | grep -i nexus
binwalk nex_experience.jpg
foremost nex_experience.jpg
```

### Step 3: Steganography Extraction

#### Method A: Check for Embedded Data
```bash
steghide info nex_experience.jpg
# Expected: "nex_experience.jpg: jpeg" (indicates embedded data)
```

#### Method B: Password Cracking
```bash
# Try CTF password patterns
for pass in nexus password secret hidden stego flag; do
    echo "Trying password: $pass"
    steghide extract -sf nex_experience.jpg -xf output_$pass.txt -p $pass 2>/dev/null
    if [ -f "output_$pass.txt" ]; then
        echo "SUCCESS: $pass"
        cat output_$pass.txt
        break
    fi
done
```

#### Method C: Interactive Extraction
```bash
steghide extract -sf nex_experience.jpg -xf extracted.txt
# Enter password when prompted: nexus
```

### Step 4: Extract Hidden Message
```bash
# Expected output:
$ cat output_nexus.txt
flag{steganography_master}
Next step: Check maintenance user for sudo privileges
```

### Step 5: Advanced Analysis (If Basic Fails)

#### Method A: LSB Analysis
```bash
zsteg nex_experience.jpg
stegsolve nex_experience.jpg
```

#### Method B: File Carving
```bash
dd if=nex_experience.jpg bs=1 skip=1000 of=hidden_data.bin
strings hidden_data.bin
```

## 📊 Success Rate
- **Difficulty**: Advanced
- **Success Rate**: 60%
- **Time Required**: 30-45 minutes

## 💡 Tips
- Password is CTF-related (nexus, password, secret, etc.)
- String analysis often reveals password directly
- Check `/stego/` directory for hints
- MOTD mentions images hiding data

## ⚠️ Notes
- Image contains maintenance user hint
- Password is "nexus" (CTF name)
- Hidden message points to sudo privilege escalation
- Steghide is pre-installed on VM

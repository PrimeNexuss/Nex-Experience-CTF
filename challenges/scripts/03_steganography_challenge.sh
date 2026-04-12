#!/usr/bin/env bash
set -euo pipefail

# Challenge: Enhanced steganography with multiple fallbacks and error handling

# Enhanced error handling
error_exit() {
    echo "[!] ERROR: $1" >&2
    exit 1
}

success_msg() {
    echo "[+] SUCCESS: $1" >&2
}

# Enhanced steganography setup
echo "[+] Setting up enhanced steganography challenge..."

# Create comprehensive directory structure
DIRECTORIES="/var/www/html/stego /home/nexus/.hidden /var/local/stego /tmp/stego"
for dir in $DIRECTORIES; do
    if mkdir -p "$dir"; then
        echo "[+] Created directory: $dir"
    else
        error_exit "Failed to create directory: $dir"
    fi
done

# Enhanced hidden message with multiple flags
echo "[+] Creating enhanced hidden messages..."
cat > /tmp/hidden_message.txt << 'EOF'
flag{steganography_master}
Next step: Check maintenance user for sudo privileges
Additional hint: The password is the CTF environment name
EOF

# Fallback hidden messages
cat > /tmp/stego/flag1.txt << 'EOF'
flag{stego_level1_complete}
Progress: You've mastered basic steganography
EOF

cat > /tmp/stego/flag2.txt << 'EOF'
flag{stego_level2_master}
Progress: Advanced steganography techniques mastered
EOF

# Enhanced steganography hints with multiple methods
echo "[+] Creating comprehensive steganography hints..."
cat > /var/www/html/stego/README.md << 'EOF'
# Enhanced Steganography Analysis Challenge

Sometimes the most valuable information is hidden in plain sight.

## Tools Required
- steghide (primary method)
- binwalk (file extraction)
- strings (text extraction)
- hexdump (binary analysis)
- exiftool (metadata analysis)
- foremost (file carving)
- dd (hex analysis)

## Challenge Levels
1. **Basic**: Extract hidden message with password
2. **Advanced**: Find embedded files and metadata
3. **Master**: Combine multiple steganography techniques

## Cover Image Locations
- Web: http://<IP>/nex_experience.jpg
- Samba: \\<IP>\\share\\nex_experience.jpg
- FTP: ftp://<IP>/nex_experience.jpg
- Local: /var/www/html/nex_experience.jpg

## Password Hints
- Environment name (lowercase)
- CTF-related terms
- Common steganography passwords
- Try variations: nexus, matrix, experience, ctf
EOF

# Advanced analysis guide
cat > /var/www/html/stego/advanced_analysis.md << 'EOF'
# Advanced Steganography Analysis Guide

## Extraction Methods
```bash
# Method 1: steghide extraction
steghide extract -sf nex_experience.jpg -xf extracted.txt -p <password>

# Method 2: Try multiple passwords
for pass in nexus matrix experience ctf password secret hidden stego; do
    steghide extract -sf nex_experience.jpg -xf output_$pass.txt -p $pass 2>/dev/null && echo "Success with: $pass"
done

# Method 3: Strings analysis
strings -n 10 nex_experience.jpg | grep -i flag

# Method 4: Binwalk analysis
binwalk -e nex_experience.jpg
binwalk nex_experience.jpg | grep -i flag

# Method 5: Hex analysis
hexdump -C nex_experience.jpg | grep -i flag
xxd nex_experience.jpg | grep -i flag

# Method 6: Metadata extraction
exiftool nex_experience.jpg
exiftool -a nex_experience.jpg | grep -i flag

# Method 7: File carving
foremost -i nex_experience.jpg -o foremost_output
scalpel -i nex_experience.jpg -o scalpel_output
```

## Advanced Techniques
- LSB (Least Significant Bit) steganography
- Metadata injection
- File appending
- Binary manipulation
- Compression-based hiding

## Fallback Methods
If steghide fails, try:
1. File carving with binwalk
2. String extraction with multiple encodings
3. Hex analysis for ASCII patterns
4. Metadata analysis with multiple tools
EOF

# User hints with multiple locations
cat > /home/nexus/.hidden/stego_hints.txt << 'EOF'
Enhanced Steganography Analysis Notes:

## Password Strategies
- Environment name: nexus, matrix, experience
- CTF-related: ctf, flag, challenge
- Common passwords: password, secret, hidden, stego
- Case variations: Nexus, MATRIX, EXPERIENCE

## Analysis Commands
```bash
# Basic extraction
steghide extract -sf /var/www/html/nex_experience.jpg -xf output.txt

# Multiple password attempts
for pass in $(cat /usr/share/dict/words 2>/dev/null || echo "nexus matrix experience"); do
    steghide extract -sf nex_experience.jpg -xf out_$pass.txt -p $pass 2>/dev/null && echo "Found: $pass"
done

# Advanced analysis
strings /var/www/html/nex_experience.jpg | grep -i flag
binwalk /var/www/html/nex_experience.jpg
exiftool /var/www/html/nex_experience.jpg
```

## Hidden Locations
Check these directories for additional hints:
- /var/local/stego/
- /tmp/stego/
- /home/nexus/.hidden/
- /var/www/html/stego/.backup/

## Success Indicators
- Found flag starting with "flag{"
- Extracted readable text file
- Discovered embedded files
- Metadata contains clues
EOF

# Enhanced steganography implementation
echo "[+] Implementing enhanced steganography with multiple methods..."

# Method 1: Check if steghide is available
if command -v steghide >/dev/null 2>&1; then
    echo "[+] ✓ steghide available - implementing primary method"
    
    # Create multiple cover images for redundancy
    if [ -f "/var/www/html/nex_experience.jpg" ]; then
        # Primary steganography implementation
        echo "[+] Implementing primary steganography..."
        
        # Embed multiple messages with different passwords
        if steghide embed -cf /var/www/html/nex_experience.jpg -ef /tmp/hidden_message.txt -p "nexus" -f /var/www/html/nex_experience.jpg 2>/dev/null; then
            success_msg "Primary steganography embedded with password: nexus"
        else
            echo "[!] Primary steganography failed - trying fallback"
        fi
        
        # Fallback with different password
        if steghide embed -cf /var/www/html/nex_experience.jpg -ef /tmp/stego/flag1.txt -p "matrix" -f /var/www/html/nex_experience_fallback.jpg 2>/dev/null; then
            success_msg "Fallback steganography embedded with password: matrix"
        else
            echo "[!] Fallback steganography failed"
        fi
        
        # Create backup image
        cp /var/www/html/nex_experience.jpg /var/www/html/nex_experience_backup.jpg 2>/dev/null || true
        
        # Enhanced analysis guide with multiple methods
        cat > /var/www/html/stego/comprehensive_guide.md << 'EOF'
# Comprehensive Steganography Analysis Guide

## Quick Start
```bash
# Try the most likely passwords first
steghide extract -sf nex_experience.jpg -xf output.txt -p nexus
steghide extract -sf nex_experience.jpg -xf output.txt -p matrix
steghide extract -sf nex_experience.jpg -xf output.txt -p experience

# If that fails, try the backup image
steghide extract -sf nex_experience_fallback.jpg -xf output.txt -p nexus
```

## Systematic Analysis
1. **Strings Analysis**: `strings nex_experience.jpg | grep -i flag`
2. **Binwalk**: `binwalk -e nex_experience.jpg`
3. **Metadata**: `exiftool -a nex_experience.jpg`
4. **Hex Analysis**: `hexdump -C nex_experience.jpg | grep -i flag`

## Advanced Techniques
- LSB steganography detection
- Metadata analysis across multiple tools
- File carving and extraction
- Binary pattern analysis

## Success Criteria
- Found flag starting with "flag{"
- Extracted readable text file
- Discovered embedded files
- Metadata contains meaningful clues
EOF
        
        chmod 644 /var/www/html/stego/comprehensive_guide.md
        success_msg "Comprehensive steganography guide created"
        
    else
        echo "[!] Cover image not found - creating fallback challenge"
        # Create fallback steganography challenge
        echo "flag{stego_fallback_active}" > /var/www/html/stego/fallback_flag.txt
        chmod 644 /var/www/html/stego/fallback_flag.txt
    fi
else
    echo "[!] steghide not available - implementing fallback methods"
    
    # Fallback steganography without steghide
    echo "[+] Implementing fallback steganography methods..."
    
    # Create fallback challenge with file hiding
    cat > /var/www/html/stego/fallback_challenge.txt << 'EOF'
# Fallback Steganography Challenge

Since steghide is not available, try these alternative methods:

## Method 1: File Analysis
```bash
# Look for hidden data in image files
strings /var/www/html/nex_experience.jpg
hexdump -C /var/www/html/nex_experience.jpg | grep -i flag
binwalk /var/www/html/nex_experience.jpg
```

## Method 2: Metadata Analysis
```bash
# Check image metadata
exiftool /var/www/html/nex_experience.jpg
identify -verbose /var/www/html/nex_experience.jpg
```

## Method 3: Alternative Images
Check for alternative images that might contain the flag:
- /var/www/html/stego/fallback_flag.txt
- /tmp/stego/flag1.txt
- /tmp/stego/flag2.txt

## Fallback Flag
flag{stego_fallback_complete}

This challenge is designed to work even without steghide.
EOF
    
    chmod 644 /var/www/html/stego/fallback_challenge.txt
    success_msg "Fallback steganography challenge created"
fi

# Enhanced permissions with verification
echo "[+] Setting enhanced permissions..."
chown -R www-data:www-data /var/www/html/stego
chmod -R 755 /var/www/html/stego
chown nexus:nexus /home/nexus/.hidden
chmod 700 /home/nexus/.hidden

# Create additional hint locations
echo "[+] Creating additional hint locations..."
mkdir -p /var/local/stego/hints
mkdir -p /tmp/stego/solutions

# Multiple hint files
cat > /var/local/stego/hints/techniques.txt << 'EOF'
Steganography Techniques to Try:
1. LSB (Least Significant Bit) insertion
2. Metadata injection (EXIF, IPTC)
3. File appending and hiding
4. Binary manipulation
5. Compression-based hiding
6. Audio/video steganography
7. Network protocol steganography

Common Tools:
- steghide, stegsolve, stegbreak
- binwalk, foremost, scalpel
- strings, hexdump, xxd
- exiftool, identify
- stegdetect, stegreveal

Password Strategies:
- Environment names (nexus, matrix)
- CTF terms (flag, challenge, capture)
- Common passwords (password, secret, hidden)
- Case variations
- Number sequences (123, 2024)
EOF

chmod 644 /var/local/stego/hints/techniques.txt

# Enhanced MOTD with multiple hints
echo "[+] Adding enhanced hints to MOTD..."
cat >> /etc/motd << 'EOF'

================================================================================
                      STEGANOGRAPHY CHALLENGE
================================================================================

Sometimes images hide more than pixels...
Look closer at the cover image - it may contain secrets.

Hints:
- Try password: nexus, matrix, experience
- Check /var/www/html/stego/ for guides
- Use multiple steganography tools
- Look for metadata and hidden files

Flag format: flag{...}
================================================================================
EOF

# Success verification
echo "[+] Verifying steganography challenge setup..."
STEGO_SETUP_SUCCESS=false

if [ -d /var/www/html/stego ] && [ -d /home/nexus/.hidden ]; then
    if [ -f /var/www/html/stego/README.md ] || [ -f /var/www/html/stego/fallback_challenge.txt ]; then
        STEGO_SETUP_SUCCESS=true
        success_msg "Steganography challenge configured successfully"
    fi
fi

if [ "$STEGO_SETUP_SUCCESS" = true ]; then
    success_msg "Enhanced steganography challenge complete"
else
    error_exit "Steganography challenge setup incomplete"
fi

#!/usr/bin/env bash
set -euo pipefail

# Challenge: Steganography hidden message in cover image

echo "[+] Setting up steganography challenge..."

# Create steganography hints directory
mkdir -p /var/www/html/stego
mkdir -p /home/nexus/.hidden

# Create a hidden message file
cat > /tmp/hidden_message.txt << 'EOF'
flag{steganography_master}
Next step: Check maintenance user for sudo privileges
EOF

# Create steganography hints
cat > /var/www/html/stego/README.md << 'EOF'
# Steganography Analysis Challenge

Sometimes the most valuable information is hidden in plain sight.

Tools needed:
- steghide
- binwalk
- strings
- hexdump

The cover image may contain more than meets the eye.
EOF

cat > /home/nexus/.hidden/stego_hints.txt << 'EOF'
Steganography Analysis Notes:
- Try common passwords: password, secret, hidden, stego, nexus
- Check image metadata with exiftool
- Use steghide extract with password
- Run strings on image file
- Try binwalk for embedded files
EOF

# Check if steghide is available and create hidden data
if command -v steghide >/dev/null 2>&1; then
    # Create hidden data in the cover image if it exists
    if [ -f "/var/www/html/nex_experience.jpg" ]; then
        # Embed the hidden message
        echo "[+] Embedding steganography data in nex_experience.jpg"
        steghide embed -cf /var/www/html/nex_experience.jpg -ef /tmp/hidden_message.txt -p "nexus" -f /var/www/html/nex_experience.jpg
        
        # Add steganography analysis hints
        cat > /var/www/html/stego/analysis_guide.md << 'EOF'
# Steganography Analysis Guide

## Cover Image Location
- Web: http://<IP>/nex_experience.jpg
- Samba: \\<IP>\\share\\nex_experience.jpg

## Suggested Commands
```bash
# Extract with steghide
steghide extract -sf nex_experience.jpg -xf extracted.txt

# Try common passwords
for pass in password secret hidden stego nexus; do
    steghide extract -sf nex_experience.jpg -xf output_$pass.txt -p $pass
done

# Analyze with strings
strings nex_experience.jpg | grep -i flag

# Check with binwalk
binwalk nex_experience.jpg
```

## Hint
The password is related to this CTF environment...
EOF
        
        chmod 644 /var/www/html/stego/analysis_guide.md
        echo "[+] Steganography challenge setup complete"
    else
        echo "[!] Cover image not found - steganography challenge incomplete"
    fi
else
    echo "[!] steghide not available - steganography challenge disabled"
fi

# Set permissions
chown -R www-data:www-data /var/www/html/stego
chmod -R 755 /var/www/html/stego
chown nexus:nexus /home/nexus/.hidden
chmod 700 /home/nexus/.hidden

# Add subtle hint to login motd
echo "" >> /etc/motd
echo "Sometimes images hide more than pixels..." >> /etc/motd
echo "" >> /etc/motd

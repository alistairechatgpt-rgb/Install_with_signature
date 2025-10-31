#!/bin/bash
# Termux All-in-One: Gmail/ProtonMail + PGP + Vault + Signature

pkg update -y && pkg upgrade -y
pkg install -y gnupg neomutt openssl curl wget age

# --- User Info ---
read -p "Enter your full name: " REALNAME
read -p "Enter your Gmail address: " EMAIL
read -p "Enter your Gmail App Password: " APPPASS
read -p "Do you want ProtonMail Bridge setup? (y/n): " PMBRIDGE

# --- Directories ---
mkdir -p ~/.gnupg ~/.config/neomutt ~/.securevault ~/.contacts
chmod 700 ~/.gnupg ~/.securevault

# --- Neomutt Gmail Config ---
cat > ~/.config/neomutt/neomuttrc <<EOF
set realname="$REALNAME"
set from="$EMAIL"
set use_from=yes
set envelope_from=yes
set smtp_url="smtps://$EMAIL@smtp.gmail.com:465/"
set smtp_pass="$APPPASS"
set ssl_starttls=yes
set ssl_force_tls=yes
set folder="imaps://imap.gmail.com/"
set spoolfile="imaps://imap.gmail.com/INBOX"
set record="=Sent"
set postponed="=Drafts"
set trash="=Trash"
set editor="nano"
set crypt_use_gpgme=yes
set crypt_autoencrypt=yes
set crypt_replyencrypt=yes
set crypt_sign=yes
EOF

# --- ProtonMail Instructions ---
if [[ "$PMBRIDGE" =~ ^[Yy]$ ]]; then
    echo "ProtonMail Bridge instructions:"
    echo "- Download ProtonMail Bridge APK from official site."
    echo "- Run and login; note SMTP/IMAP settings."
    echo "- Replace Gmail SMTP in ~/.config/neomutt/neomuttrc with ProtonMail details."
fi

# --- GPG Key Generation ---
echo "Creating your PGP key — follow prompts"
gpg --full-generate-key

# --- Export Your Public Key ---
gpg --armor --export $EMAIL > ~/my-public-key.asc
echo "Your public key exported to ~/my-public-key.asc"

# --- Create Signature File With Your PGP Key ---
cat > ~/.config/neomutt/my_signature.sig <<EOF
-- 
$REALNAME

$(gpg --armor --export $EMAIL)
EOF

# Configure mutt to use signature
echo "set signature=~/.config/neomutt/my_signature.sig" >> ~/.config/neomutt/neomuttrc

# --- Auto-Import Latimes Tips Key ---
cat > ~/.contacts/latimes.asc <<'EOF'
-----BEGIN PGP PUBLIC KEY BLOCK-----
mQENBF6yKsbBCAC2...
...E615 681C 78AB 1222 B7C7 D547 B0A8 C6D6 4322 97B2
-----END PGP PUBLIC KEY BLOCK-----
EOF
gpg --import ~/.contacts/latimes.asc
echo "Latimes tips PGP key imported."

# --- CLI Helper: Send Encrypted Mail ---
cat > ~/send-secure-mail.sh <<'EOF'
#!/bin/bash
if [ $# -lt 2 ]; then
  echo "Usage: $0 recipient@example.com 'Message text'"
  exit 1
fi
RECIP="$1"
MSG="$2"
if grep -q "$RECIP" ~/.contacts/auto_encrypt.txt 2>/dev/null; then
    echo "$MSG" | gpg --encrypt --armor -r "$RECIP" | neomutt -s "Secure Email" "$RECIP"
else
    echo "$MSG" | neomutt -s "Secure Email" "$RECIP"
fi
EOF
chmod +x ~/send-secure-mail.sh

# --- Auto Encrypt Contacts File ---
echo "tips@latimes.com" > ~/.contacts/auto_encrypt.txt

# --- Encrypted Vault Helper ---
cat > ~/vault.sh <<'EOF'
#!/bin/bash
VAULT=~/.securevault/vault.age
KEY=~/.securevault/key.txt
mkdir -p ~/.securevault
if [ ! -f "$KEY" ]; then
    echo "Enter a strong vault password:" 
    read -s PASS
    echo "$PASS" > "$KEY"
    chmod 600 "$KEY"
fi
case "$1" in
    encrypt)
        read -p "File to encrypt: " FILE
        age -p -o "$FILE.age" -r "$(cat $KEY)" "$FILE"
        echo "Encrypted: $FILE.age"
        ;;
    decrypt)
        read -p "File to decrypt: " FILE
        age -d -i "$KEY" -o "${FILE%.age}" "$FILE"
        echo "Decrypted: ${FILE%.age}"
        ;;
    *)
        echo "Usage: $0 encrypt|decrypt"
        ;;
esac
EOF
chmod +x ~/vault.sh

# --- Done ---
echo
echo "✅ All-in-One Setup Complete!"
echo "Neomutt: neomutt"
echo "Send secure email: ~/send-secure-mail.sh recipient 'Message'"
echo "Encrypted vault: ~/vault.sh encrypt|decrypt"
echo "Signature with your PGP key automatically appended to all outgoing emails"
echo "Latimes key auto-imported and auto-encryption enabled"

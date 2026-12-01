#!/usr/bin/env bash
# Creates a self-signed "Barkley Development" code-signing certificate in your login keychain.
# Signing every build with it keeps Barkley's identity the same, so macOS remembers its
# Accessibility permission across rebuilds. It stays on this Mac; delete it in Keychain Access.
set -euo pipefail

name="Barkley Development"
if security find-certificate -c "$name" >/dev/null 2>&1; then
  echo "\"$name\" already exists."
  exit 0
fi

dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT

cat > "$dir/cert.cnf" <<EOF
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = $name
[ ext ]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF

# /usr/bin/openssl writes a .p12 that `security import` can read.
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -config "$dir/cert.cnf" -keyout "$dir/key.pem" -out "$dir/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -inkey "$dir/key.pem" -in "$dir/cert.pem" \
  -name "$name" -out "$dir/cert.p12" -passout pass:barkley
security import "$dir/cert.p12" -k "$HOME/Library/Keychains/login.keychain-db" \
  -P barkley -T /usr/bin/codesign

echo "Created \"$name\". scripts/build.sh signs with it from now on."

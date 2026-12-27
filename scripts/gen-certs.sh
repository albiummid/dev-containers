#!/usr/bin/env bash
# Generates certs/dev.crt + certs/dev.key covering DEV_DOMAIN, *.DEV_DOMAIN and every name in
# config/nginx/sites/hosts.txt (your <name>.local projects — browsers reject a "*.local" wildcard,
# so each one is listed). Uses mkcert when installed (browser-trusted), otherwise a local CA via openssl.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f .env ] && set -a && . ./.env && set +a
DOMAIN="${1:-${DEV_DOMAIN:-devstack.local}}"
mkdir -p certs

NAMES=("$DOMAIN" "*.$DOMAIN")
if [ -f config/nginx/sites/hosts.txt ]; then
  while read -r n; do
    [ -z "$n" ] && continue
    [[ "$n" == *".$DOMAIN" || "$n" == "$DOMAIN" ]] && continue   # covered by the wildcard
    NAMES+=("$n")
  done < config/nginx/sites/hosts.txt
fi

if command -v mkcert >/dev/null 2>&1; then
  mkcert -install
  mkcert -cert-file certs/dev.crt -key-file certs/dev.key "${NAMES[@]}" localhost 127.0.0.1 ::1
  echo "Certificates created with mkcert (already trusted)."
  exit 0
fi

echo "mkcert not found, using openssl with a local CA."
if [ ! -f certs/ca.key ]; then
  openssl genrsa -out certs/ca.key 4096 2>/dev/null
  openssl req -x509 -new -nodes -key certs/ca.key -sha256 -days 3650 \
    -subj "/CN=devstack local CA" -out certs/ca.crt
fi
san=""
for n in "${NAMES[@]}"; do san+="DNS:$n,"; done
san+="DNS:localhost,IP:127.0.0.1"

openssl genrsa -out certs/dev.key 2048 2>/dev/null
openssl req -new -key certs/dev.key -subj "/CN=$DOMAIN" -out certs/dev.csr
cat > certs/dev.ext <<EXT
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage=digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=$san
EXT
openssl x509 -req -in certs/dev.csr -CA certs/ca.crt -CAkey certs/ca.key -CAcreateserial \
  -out certs/dev.crt -days 825 -sha256 -extfile certs/dev.ext 2>/dev/null
rm -f certs/dev.csr certs/dev.ext
chmod 644 certs/dev.key   # nginx in the container needs to read it

cat <<MSG
Certificate covers: ${NAMES[*]}
Trust certs/ca.crt once so browsers accept it:
  Windows:  ./stack hosts does it for you (or admin PS: Import-Certificate -FilePath certs\\ca.crt -CertStoreLocation Cert:\\LocalMachine\\Root)
  Linux:    sudo cp certs/ca.crt /usr/local/share/ca-certificates/devstack.crt && sudo update-ca-certificates
  macOS:    sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain certs/ca.crt
  Firefox uses its own store: Settings > Certificates > Import.
MSG

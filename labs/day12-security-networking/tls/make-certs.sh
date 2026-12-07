#!/usr/bin/env bash
# Creates a private Certificate Authority and a server certificate signed by it.
#   bash /labs/day12-security-networking/tls/make-certs.sh
set -euo pipefail
cd "$(dirname "$0")" && mkdir -p certs && cd certs

# 1. The CA: a self-signed root (in real life: an internal PKI or Let's Encrypt / a public CA)
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -sha256 \
  -subj "/CN=DevOps Lab Root CA" -keyout ca.key -out ca.crt

# 2. The server: private key + Certificate Signing Request
openssl req -newkey rsa:2048 -nodes -subj "/CN=tls" -keyout server.key -out server.csr

# 3. The CA signs the CSR. Browsers check the SAN, not the CN!
cat > san.ext <<'EOF'
subjectAltName = DNS:tls, DNS:localhost, IP:127.0.0.1
extendedKeyUsage = serverAuth
EOF
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -days 7 -sha256 -extfile san.ext -out server.crt

chmod 644 ./*.crt ./*.key   # lab only: let the nginx container read the key
openssl x509 -in server.crt -noout -subject -issuer -dates -ext subjectAltName
echo "Certs written to $(pwd)"

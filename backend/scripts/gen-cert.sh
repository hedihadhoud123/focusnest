#!/usr/bin/env bash
# Self-signed TLS certificate for the local server.
# Usage: ./scripts/gen-cert.sh 192.168.1.50   (the fixed IP of the server)
# Then install nginx/certs/server.crt on the phones (or sign it with your school CA).
set -euo pipefail
IP="${1:?Usage: gen-cert.sh <server-ip>}"
mkdir -p nginx/certs
openssl req -x509 -newkey rsa:2048 -nodes -days 825 \
  -keyout nginx/certs/server.key -out nginx/certs/server.crt \
  -subj "/CN=focusnest.local" \
  -addext "subjectAltName=IP:${IP},DNS:focusnest.local"
echo "Certificate created in nginx/certs/"

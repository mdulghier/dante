#!/usr/bin/env bash
# Create the certificate that signs Dante's releases and store it as GitHub Actions secrets.
# Run this once per repository, with `gh` signed in: scripts/create_signing_identity.sh owner/repo
#
# Installed copies only accept updates signed with this certificate. If it is lost, everyone has to
# download Dante by hand once more, so a copy stays in your login keychain.
set -euo pipefail

REPO="${1:?Usage: scripts/create_signing_identity.sh owner/repo}"
NAME="Dante Release Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "\"$NAME\" is already in your login keychain. Replacing it would strand every installed copy." >&2
    exit 1
fi
if gh secret list --repo "$REPO" --json name --jq '.[].name' | grep -qx DANTE_SIGNING_P12; then
    echo "$REPO already has a signing certificate. Replacing it would strand every installed copy." >&2
    exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/openssl.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF
# The system's openssl writes PKCS#12 files that `security import` accepts.
/usr/bin/openssl req -x509 -newkey rsa:3072 -nodes -days 7300 -config "$TMP/openssl.cnf" \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
P12_PASSWORD="$(/usr/bin/openssl rand -hex 24)"
export P12_PASSWORD
/usr/bin/openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$NAME" \
    -out "$TMP/identity.p12" -passout env:P12_PASSWORD

security import "$TMP/identity.p12" -k "$KEYCHAIN" -P "$P12_PASSWORD" -T /usr/bin/codesign >/dev/null
base64 < "$TMP/identity.p12" | gh secret set DANTE_SIGNING_P12 --repo "$REPO"
printf '%s' "$P12_PASSWORD" | gh secret set DANTE_SIGNING_PASSWORD --repo "$REPO"
echo "[dante] \"$NAME\" now signs the releases of $REPO"

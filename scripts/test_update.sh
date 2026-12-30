#!/usr/bin/env bash
# Update a real app bundle from a local stand-in for GitHub, with throwaway certificates.
# A broken updater cannot be fixed by an update, so every release has to pass this first.
# Needs build/Dante.app. Leaves your keychains, your login and your installed Dante alone.
set -euo pipefail
cd "$(dirname "$0")/.."

TMP="$(mktemp -d)"
KEYCHAIN="$TMP/test.keychain-db"
SERVER=""
cleanup() {
    [[ -n "$SERVER" ]] && kill "$SERVER" 2>/dev/null
    security delete-keychain "$KEYCHAIN" 2>/dev/null
    rm -rf "$TMP"
}
trap cleanup EXIT

security create-keychain -p test "$KEYCHAIN"
security unlock-keychain -p test "$KEYCHAIN"
for name in "Dante Test" "Someone Else"; do
    printf '[req]\ndistinguished_name=dn\nx509_extensions=ext\nprompt=no\n[dn]\nCN=%s\n[ext]\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n' "$name" > "$TMP/cert.cnf"
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 2 -config "$TMP/cert.cnf" -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
    /usr/bin/openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$name" -out "$TMP/id.p12" -passout pass:test
    security import "$TMP/id.p12" -k "$KEYCHAIN" -P test -T /usr/bin/codesign >/dev/null
done
security set-key-partition-list -S apple-tool:,apple: -s -k test "$KEYCHAIN" >/dev/null
# Older macOS only signs with keychains it is told to search. A build machine can be told; yours is left alone.
if [[ -n "${CI:-}" ]]; then
    security list-keychains -d user | tr -d '"' | xargs security list-keychains -d user -s "$KEYCHAIN"
fi

printf '[req]\ndistinguished_name=dn\nx509_extensions=ext\nprompt=no\n[dn]\nCN=127.0.0.1\n[ext]\nsubjectAltName=IP:127.0.0.1\n' > "$TMP/tls.cnf"
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 2 -config "$TMP/tls.cnf" -keyout "$TMP/tls.key" -out "$TMP/tls.pem" 2>/dev/null
mkdir "$TMP/www"
cat > "$TMP/server.py" <<'PY'
import functools, http.server, os, ssl, sys
root = sys.argv[1]
class Releases(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_HEAD(self):
        if not self.path.endswith("/releases/latest"): return super().do_HEAD()
        self.send_response(302)
        self.send_header("Location", self.path.replace("/latest", "/tag/v0.1.2"))
        self.end_headers()
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Releases, directory=f"{root}/www"))
context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
context.load_cert_chain(f"{root}/tls.pem", f"{root}/tls.key")
server.socket = context.wrap_socket(server.socket, server_side=True)
with open(f"{root}/port.tmp", "w") as f: f.write(str(server.server_port))
os.rename(f"{root}/port.tmp", f"{root}/port")
server.serve_forever()
PY
python3 "$TMP/server.py" "$TMP" & SERVER=$!
for _ in $(seq 100); do [[ -f "$TMP/port" ]] && break; sleep 0.1; done
PORT="$(cat "$TMP/port")"
export CURL_CA_BUNDLE="$TMP/tls.pem"

# make_app PATH VERSION SIGNER CASE
make_app() {
    mkdir -p "$(dirname "$1")"
    cp -Rc build/Dante.app "$1" 2>/dev/null || cp -R build/Dante.app "$1"
    plutil -replace CFBundleShortVersionString -string "$2" "$1/Contents/Info.plist"
    plutil -replace DanteUpdateFeed -string "https://127.0.0.1:$PORT/$4/releases" "$1/Contents/Info.plist"
    local said
    said="$(codesign --force --deep --keychain "$KEYCHAIN" --sign "$3" "$1" 2>&1)" || { echo "FAILED $4: could not sign: $said"; return 1; }
}

# check CASE INSTALLED OFFERED SIGNER WANTED_VERSION WANTED_MESSAGE
check() {
    local app="$TMP/$1/Dante.app" release="$TMP/www/$1/releases/download/v0.1.2" said version
    make_app "$app" "$2" "Dante Test" "$1"
    make_app "$TMP/$1-offer/Dante.app" "$3" "$4" "$1"
    mkdir -p "$release"
    ditto -c -k --keepParent "$TMP/$1-offer/Dante.app" "$release/Dante.zip"
    [[ "$1" == damaged ]] && head -c 100000 "$release/Dante.zip" > "$release/cut" && mv "$release/cut" "$release/Dante.zip"
    said="$("$app/Contents/MacOS/Dante" --update 2>&1)" || true
    version="$("$app/Contents/MacOS/Dante" --version)"
    if [[ "$version" != "$5" || "$said" != *"$6"* || -n "$(find "$TMP/$1/.Dante-update" -mindepth 1 2>/dev/null)" ]] || ! codesign --verify --deep --strict "$app"; then
        echo "FAILED $1: now $version, wanted $5. Dante said: $said"
        return 1
    fi
    echo "ok $1: $said"
}

JOBS=()
check genuine  0.1.1 0.1.2 "Dante Test"   0.1.2 "Updated Dante 0.1.1 to 0.1.2" & JOBS+=($!)
check current  0.1.2 0.1.2 "Dante Test"   0.1.2 "up to date" & JOBS+=($!)
check forged   0.1.1 0.1.2 "Someone Else" 0.1.1 "isn’t signed by Dante’s developer" & JOBS+=($!)
check disguise 0.1.1 0.1.0 "Dante Test"   0.1.1 "isn’t the version it claims to be" & JOBS+=($!)
check damaged  0.1.1 0.1.2 "Dante Test"   0.1.1 "download is damaged" & JOBS+=($!)
STATUS=0
for job in "${JOBS[@]}"; do wait "$job" || STATUS=1; done
exit $STATUS

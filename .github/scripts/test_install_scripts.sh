#!/usr/bin/env bash
# Offline test suite for landing/install.sh and landing/install.ps1.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
INSTALL_SH="${ROOT}/landing/install.sh"
INSTALL_PS1="${ROOT}/landing/install.ps1"

PASS=0
FAIL=0

assert_eq() {
  local actual="$1"
  local expected="$2"
  local msg="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "PASS: ${msg}"
    PASS=$((PASS + 1))
  else
    echo "FAIL: ${msg} (expected '${expected}', got '${actual}')" >&2
    FAIL=$((FAIL + 1))
  fi
}

assert_file() {
  local path="$1"
  local msg="$2"
  if [[ -f "$path" ]]; then
    echo "PASS: ${msg}"
    PASS=$((PASS + 1))
  else
    echo "FAIL: ${msg} (missing file: ${path})" >&2
    FAIL=$((FAIL + 1))
  fi
}

assert_not_exists() {
  local path="$1"
  local msg="$2"
  if [[ ! -e "$path" ]]; then
    echo "PASS: ${msg}"
    PASS=$((PASS + 1))
  else
    echo "FAIL: ${msg} (unexpected path exists: ${path})" >&2
    FAIL=$((FAIL + 1))
  fi
}

assert_contains() {
  local file="$1"
  local pattern="$2"
  local msg="$3"
  if grep -Fq "$pattern" "$file"; then
    echo "PASS: ${msg}"
    PASS=$((PASS + 1))
  else
    echo "FAIL: ${msg} (pattern '${pattern}' not found in ${file})" >&2
    FAIL=$((FAIL + 1))
  fi
}

# 1. Shell syntax checks
sh -n "$INSTALL_SH"
echo "PASS: sh -n landing/install.sh"
PASS=$((PASS + 1))

bash -n "$INSTALL_SH"
echo "PASS: bash -n landing/install.sh"
PASS=$((PASS + 1))

# 2. --help check
help_out="$(sh "$INSTALL_SH" --help)"
if printf '%s' "$help_out" | grep -q 'Enjoy Player installer for macOS and Linux'; then
  echo "PASS: install.sh --help prints usage"
  PASS=$((PASS + 1))
else
  echo "FAIL: install.sh --help missing expected header" >&2
  FAIL=$((FAIL + 1))
fi

TMP_ROOT="$(mktemp -d)"
SERVER_PID=""
cleanup() {
  if [[ -n "$SERVER_PID" ]]; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_ROOT"
}
trap cleanup EXIT

# 3. Build fake artifacts + local HTTP server
SRV_DIR="${TMP_ROOT}/srv"
mkdir -p "${SRV_DIR}/0.12.0"

APPIMAGE_FILE="${SRV_DIR}/0.12.0/enjoy-player-0.12.0-x86_64.AppImage"
cat >"$APPIMAGE_FILE" <<'EOF'
#!/bin/sh
if [ "${1:-}" = "--appimage-extract" ] && [ "${2:-}" = "enjoy_player.svg" ]; then
  mkdir -p squashfs-root
  printf '<svg xmlns="http://www.w3.org/2000/svg"></svg>\n' > squashfs-root/enjoy_player.svg
  exit 0
fi
printf 'APPIMAGE_OK:%s\n' "$*"
EOF
chmod 755 "$APPIMAGE_FILE"

MAC_ZIP_FILE="${SRV_DIR}/0.12.0/EnjoyPlayer-macOS-v0.12.0.zip"
python3 - "$MAC_ZIP_FILE" <<'PY'
import sys, zipfile
zip_path = sys.argv[1]
with zipfile.ZipFile(zip_path, "w") as zf:
    zf.writestr("Enjoy Player.app/Contents/Info.plist", "<plist><dict><key>CFBundleVersion</key><string>0.12.0</string></dict></plist>\n")
    zf.writestr("Enjoy Player.app/Contents/MacOS/Enjoy Player", "#!/bin/sh\necho macOS-0.12.0\n")
PY

PORT_FILE="${TMP_ROOT}/port"
python3 - "$SRV_DIR" "$PORT_FILE" <<'PY' &
import functools, http.server, socketserver, sys
srv_dir, port_file = sys.argv[1], sys.argv[2]
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=srv_dir)
class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=srv_dir, **kwargs)
    def log_message(self, format, *args):
        pass
with socketserver.TCPServer(("127.0.0.1", 0), QuietHandler) as httpd:
    with open(port_file, "w") as f:
        f.write(str(httpd.server_address[1]))
    httpd.serve_forever()
PY
SERVER_PID=$!

for _ in $(seq 1 50); do
  [[ -s "$PORT_FILE" ]] && break
  sleep 0.1
done
PORT="$(cat "$PORT_FILE")"
BASE_URL="http://127.0.0.1:${PORT}"

# Generate manifests (CRLF multi-line + compact single-line) dynamically
python3 - "$SRV_DIR" "$BASE_URL" "$APPIMAGE_FILE" "$MAC_ZIP_FILE" <<'PY'
import hashlib, json, os, sys
srv_dir, base_url, appimage, maczip = sys.argv[1:5]
def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()

manifest = {
    "version": "0.12.0",
    "build": 21,
    "minSupportedVersion": "0.12.0",
    "notes": 'Notes mentioning "version": "9.9.9" and {braces}',
    "assets": {
        "macos": {
            "url": f"{base_url}/0.12.0/EnjoyPlayer-macOS-v0.12.0.zip",
            "sha256": sha256(maczip),
            "file": "EnjoyPlayer-macOS-v0.12.0.zip",
        },
        "linux": {
            "url": f"{base_url}/0.12.0/enjoy-player-0.12.0-x86_64.AppImage",
            "sha256": sha256(appimage),
            "file": "enjoy-player-0.12.0-x86_64.AppImage",
        },
    },
}

crlf_text = json.dumps(manifest, indent=2).replace("\n", "\r\n") + "\r\n"
with open(os.path.join(srv_dir, "latest.json"), "wb") as f:
    f.write(crlf_text.encode("utf-8"))

compact_text = json.dumps(manifest, separators=(",", ":"))
with open(os.path.join(srv_dir, "latest-compact.json"), "wb") as f:
    f.write(compact_text.encode("utf-8"))

bad_manifest = json.loads(compact_text)
bad_manifest["assets"]["linux"]["sha256"] = "0" * 64
with open(os.path.join(srv_dir, "latest-badsha.json"), "wb") as f:
    f.write(json.dumps(bad_manifest).encode("utf-8"))
PY

# 4. Linux install with jq available (CRLF manifest)
LINUX_HOME="${TMP_ROOT}/linux-home"
LINUX_PREFIX="${LINUX_HOME}/.local"
mkdir -p "$LINUX_HOME"

HOME="$LINUX_HOME" \
  ENJOY_PLAYER_OS="Linux" \
  ENJOY_PLAYER_ARCH="x86_64" \
  ENJOY_PLAYER_DL_BASE="$BASE_URL" \
  sh "$INSTALL_SH" --prefix "$LINUX_PREFIX" >/dev/null

assert_file "${LINUX_PREFIX}/opt/enjoy-player/enjoy-player.AppImage" "Linux AppImage installed"
assert_file "${LINUX_PREFIX}/bin/enjoy-player" "Linux wrapper installed"
assert_file "${LINUX_PREFIX}/share/applications/enjoy-player.desktop" "Linux desktop entry installed"
assert_file "${LINUX_PREFIX}/share/icons/hicolor/scalable/apps/enjoy_player.svg" "Linux icon extracted"

exec_out="$("${LINUX_PREFIX}/bin/enjoy-player" --hello world)"
assert_eq "$exec_out" "APPIMAGE_OK:--hello world" "Linux wrapper forwards arguments"
assert_contains "${LINUX_PREFIX}/share/applications/enjoy-player.desktop" "Exec=${LINUX_PREFIX}/bin/enjoy-player %u" "Desktop entry Exec= is unquoted"
assert_contains "${LINUX_PREFIX}/share/applications/enjoy-player.desktop" "MimeType=x-scheme-handler/enjoyplayer;" "Desktop entry registers URL scheme"
assert_contains "${LINUX_PREFIX}/share/applications/enjoy-player.desktop" "StartupWMClass=ai.enjoy.player.enjoy_player" "Desktop entry sets StartupWMClass"

# 5. SHA-256 mismatch aborts without clobbering existing install
printf 'SENTINEL_APPIMAGE' >"${LINUX_PREFIX}/opt/enjoy-player/enjoy-player.AppImage.sentinel"
cp "${LINUX_PREFIX}/opt/enjoy-player/enjoy-player.AppImage" "${TMP_ROOT}/orig-appimage"
if HOME="$LINUX_HOME" \
  ENJOY_PLAYER_OS="Linux" \
  ENJOY_PLAYER_ARCH="x86_64" \
  ENJOY_PLAYER_DL_BASE="$BASE_URL" \
  ENJOY_PLAYER_MANIFEST_URL="${BASE_URL}/latest-badsha.json" \
  sh "$INSTALL_SH" --prefix "$LINUX_PREFIX" >/dev/null 2>&1; then
  echo "FAIL: SHA-256 mismatch should fail" >&2
  FAIL=$((FAIL + 1))
else
  echo "PASS: SHA-256 mismatch aborts with non-zero exit"
  PASS=$((PASS + 1))
fi
if cmp -s "${TMP_ROOT}/orig-appimage" "${LINUX_PREFIX}/opt/enjoy-player/enjoy-player.AppImage"; then
  echo "PASS: SHA-256 mismatch preserves existing AppImage"
  PASS=$((PASS + 1))
else
  echo "FAIL: SHA-256 mismatch clobbered existing AppImage" >&2
  FAIL=$((FAIL + 1))
fi

# 6. Unsupported Linux arch fails cleanly
if HOME="$LINUX_HOME" \
  ENJOY_PLAYER_OS="Linux" \
  ENJOY_PLAYER_ARCH="aarch64" \
  ENJOY_PLAYER_DL_BASE="$BASE_URL" \
  sh "$INSTALL_SH" --prefix "$LINUX_PREFIX" >/dev/null 2>&1; then
  echo "FAIL: aarch64 should fail" >&2
  FAIL=$((FAIL + 1))
else
  echo "PASS: Unsupported Linux arch fails cleanly"
  PASS=$((PASS + 1))
fi

# 7. Linux --uninstall removes installed files
HOME="$LINUX_HOME" \
  ENJOY_PLAYER_OS="Linux" \
  ENJOY_PLAYER_ARCH="x86_64" \
  sh "$INSTALL_SH" --prefix "$LINUX_PREFIX" --uninstall >/dev/null

assert_not_exists "${LINUX_PREFIX}/opt/enjoy-player" "Linux uninstall removes opt dir"
assert_not_exists "${LINUX_PREFIX}/bin/enjoy-player" "Linux uninstall removes wrapper"
assert_not_exists "${LINUX_PREFIX}/share/applications/enjoy-player.desktop" "Linux uninstall removes desktop file"
assert_not_exists "${LINUX_PREFIX}/share/icons/hicolor/scalable/apps/enjoy_player.svg" "Linux uninstall removes icon"

# 8. Pure POSIX awk manifest parser (PATH without jq) on both CRLF and compact JSON
NO_JQ_BIN="${TMP_ROOT}/no-jq-bin"
mkdir -p "$NO_JQ_BIN"
for tool in sh awk curl wget sha256sum shasum openssl mktemp tr grep sed chmod cp mv rm mkdir dirname basename unzip cat sleep; do
  if tool_path="$(command -v "$tool" 2>/dev/null)"; then
    ln -sf "$tool_path" "${NO_JQ_BIN}/${tool}"
  fi
done

LINUX_PREFIX_NOJQ="${TMP_ROOT}/linux-nojq"
PATH="$NO_JQ_BIN" \
  HOME="$LINUX_HOME" \
  ENJOY_PLAYER_OS="Linux" \
  ENJOY_PLAYER_ARCH="x86_64" \
  ENJOY_PLAYER_DL_BASE="$BASE_URL" \
  ENJOY_PLAYER_MANIFEST_URL="${BASE_URL}/latest-compact.json" \
  sh "$INSTALL_SH" --prefix "$LINUX_PREFIX_NOJQ" >/dev/null
assert_file "${LINUX_PREFIX_NOJQ}/opt/enjoy-player/enjoy-player.AppImage" "POSIX awk parser handles compact JSON without jq"

LINUX_PREFIX_NOJQ_CRLF="${TMP_ROOT}/linux-nojq-crlf"
PATH="$NO_JQ_BIN" \
  HOME="$LINUX_HOME" \
  ENJOY_PLAYER_OS="Linux" \
  ENJOY_PLAYER_ARCH="x86_64" \
  ENJOY_PLAYER_DL_BASE="$BASE_URL" \
  ENJOY_PLAYER_MANIFEST_URL="${BASE_URL}/latest.json" \
  sh "$INSTALL_SH" --prefix "$LINUX_PREFIX_NOJQ_CRLF" >/dev/null
assert_file "${LINUX_PREFIX_NOJQ_CRLF}/opt/enjoy-player/enjoy-player.AppImage" "POSIX awk parser handles CRLF JSON without jq"

# 9. Simulated macOS install, upgrade, and uninstall
MAC_APPS="${TMP_ROOT}/mac-apps"
mkdir -p "${MAC_APPS}/Enjoy Player.app/Contents/MacOS"
printf 'old-bundle\n' > "${MAC_APPS}/Enjoy Player.app/Contents/old.txt"

PATH="$NO_JQ_BIN" \
  HOME="$LINUX_HOME" \
  ENJOY_PLAYER_OS="Darwin" \
  ENJOY_PLAYER_ARCH="arm64" \
  ENJOY_PLAYER_DL_BASE="$BASE_URL" \
  sh "$INSTALL_SH" --dir "$MAC_APPS" >/dev/null

assert_file "${MAC_APPS}/Enjoy Player.app/Contents/MacOS/Enjoy Player" "macOS simulated install extracts bundle"
assert_not_exists "${MAC_APPS}/Enjoy Player.app/Contents/old.txt" "macOS upgrade replaces old bundle cleanly"

PATH="$NO_JQ_BIN" \
  HOME="$LINUX_HOME" \
  ENJOY_PLAYER_OS="Darwin" \
  ENJOY_PLAYER_ARCH="arm64" \
  sh "$INSTALL_SH" --dir "$MAC_APPS" --uninstall >/dev/null
assert_not_exists "${MAC_APPS}/Enjoy Player.app" "macOS uninstall removes app bundle"

# 10. Static checks on landing/install.ps1
python3 - "$INSTALL_PS1" <<'PY'
import re, sys

with open(sys.argv[1], "r", encoding="utf-8") as f:
    text = f.read()

required = [
    "Tls12",
    "-UseBasicParsing",
    "Get-FileHash",
    "{8F3C2B1A-9D8E-4F7C-A6B5-4D3C2B1A0F9E}_is1",
    "/VERYSILENT",
    "Is64BitOperatingSystem",
]
for token in required:
    assert token in text, f"Missing expected token in install.ps1: {token}"

# Reject PowerShell 7-only operators outside comments/strings
for line_no, line in enumerate(text.splitlines(), 1):
    stripped = line.strip()
    if stripped.startswith("#"):
        continue
    assert " ?? " not in line, f"PS 7-only '??' operator on line {line_no}"
    assert " && " not in line, f"PS 7-only '&&' operator on line {line_no}"
    assert " || " not in line, f"PS 7-only '||' operator on line {line_no}"

# Basic balanced delimiter check outside single/double quoted strings and here-strings
in_sq = False
in_dq = False
esc = False
braces = 0
parens = 0
for line in text.splitlines():
    if line.strip() in ("@'", '@"'):
        continue
    i = 0
    while i < len(line):
        ch = line[i]
        if in_sq:
            if ch == "'":
                in_sq = False
        elif in_dq:
            if esc:
                esc = False
            elif ch == "`":
                esc = True
            elif ch == '"':
                in_dq = False
        else:
            if ch == "#":
                break
            elif ch == "'":
                in_sq = True
            elif ch == '"':
                in_dq = True
            elif ch == "{":
                braces += 1
            elif ch == "}":
                braces -= 1
            elif ch == "(":
                parens += 1
            elif ch == ")":
                parens -= 1
        i += 1
assert braces == 0, f"Unbalanced braces in install.ps1: {braces}"
assert parens == 0, f"Unbalanced parens in install.ps1: {parens}"
PY
echo "PASS: install.ps1 static validation"
PASS=$((PASS + 1))

echo ""
echo "Summary: ${PASS} passed, ${FAIL} failed"
if [[ "$FAIL" -ne 0 ]]; then
  exit 1
fi

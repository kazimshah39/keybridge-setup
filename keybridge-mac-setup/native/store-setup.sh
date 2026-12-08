#!/bin/sh
# Register a user-local host for the Store extension. Never edit Apple's manifests.
set -eu

mode="${1:-}"
case "$mode" in
  ''|--uninstall) ;;
  *) echo "Usage: $0 [--uninstall]" >&2; exit 2 ;;
esac
[ "$#" -le 1 ] || exit 2
DIR=$(cd "$(dirname "$0")" && pwd)
IDENTITY="$DIR/../store/identity.json"
HOST=$(/usr/bin/plutil -extract passwordHost raw -o - "$IDENTITY")
ID=$(/usr/bin/plutil -extract id raw -o - "$IDENTITY")
if [ "$HOST" != com.keybridge.passwords ] || ! printf '%s\n' "$ID" | /usr/bin/grep -Eq '^[a-p]{32}$'; then
  echo 'The Keybridge Store setup files are invalid.' >&2
  exit 1
fi
HOSTS="$HOME/Library/Application Support/Google/Chrome/NativeMessagingHosts"
TARGET="$HOSTS/$HOST.json"

if [ "$mode" = --uninstall ]; then
  /bin/rm -f "$TARGET"
  echo 'Keybridge Store connection removed. Apple Passwords was not changed.'
  exit 0
fi

if [ "$(/usr/bin/sw_vers -productVersion | /usr/bin/cut -d. -f1)" -lt 26 ]; then
  echo 'Keybridge Store setup requires macOS 26 or later.' >&2
  exit 1
fi
APPLE_HELPER='/System/Cryptexes/App/System/Library/CoreServices/PasswordManagerBrowserExtensionHelper.app/Contents/MacOS/PasswordManagerBrowserExtensionHelper'
if [ ! -x "$APPLE_HELPER" ] || ! /usr/bin/codesign --verify -R='anchor apple and identifier "com.apple.PasswordManagerBrowserExtensionHelper"' "$APPLE_HELPER" >/dev/null 2>&1; then
  echo 'Could not verify the Apple Passwords helper on this Mac.' >&2
  exit 1
fi

/bin/mkdir -p "$HOSTS"
TEMP=$(/usr/bin/mktemp "$HOSTS/.$HOST.XXXXXX")
trap '/bin/rm -f "$TEMP"' EXIT
trap 'exit 1' HUP INT TERM
printf '{\n  "name": "%s",\n  "description": "Keybridge connection to Apple Passwords",\n  "path": "%s",\n  "type": "stdio",\n  "allowed_origins": ["chrome-extension://%s/"]\n}\n' "$HOST" "$APPLE_HELPER" "$ID" > "$TEMP"
/bin/mv -f "$TEMP" "$TARGET"
echo 'Keybridge is connected to Apple Passwords. Reopen the extension and enter the pairing code shown by macOS.'

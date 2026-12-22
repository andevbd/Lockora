#!/bin/sh
# Lockora installer for cPanel/WHM, CloudLinux 8+ and plain Linux servers.
# Compatible with GLIBC 2.28+; no OpenSSL dependency. The installer
# verifies the extension loads before enabling it and rolls back on failure.
# One command installs Lockora for every PHP version found on the server
# and enables it for all current and future accounts.
#
#   curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/install.sh | sudo bash
#
set -e
BASE_URL="${LOCKORA_BASE_URL:-https://raw.githubusercontent.com/andevbd/lockora/main}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

[ "$(id -u)" = "0" ] || { echo "Please run as root (sudo)."; exit 1; }

find_php_binaries() {
  # cPanel EA-PHP, CloudLinux alt-php, and system PHP
  for d in /opt/cpanel/ea-php*/root/usr/bin /opt/alt/php*/usr/bin /usr/local/bin /usr/bin; do
    [ -x "$d/php" ] && echo "$d/php"
  done | sort -u
}

installed=0
for PHP_BIN in $(find_php_binaries); do
  VER=$("$PHP_BIN" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null) || continue
  EXT_DIR=$("$PHP_BIN" -r 'echo ini_get("extension_dir");')
  INI_SCAN=$("$PHP_BIN" -r 'echo PHP_CONFIG_FILE_SCAN_DIR;')
  SO="lockora-php${VER}.so"

  if [ -f "loaders/$SO" ]; then
    cp "loaders/$SO" "$TMP/$SO"
  else
    curl -fsSL "$BASE_URL/loaders/$SO" -o "$TMP/$SO" 2>/dev/null || {
      echo "PHP $VER: no Lockora build available, skipped"; continue; }
  fi

  # Safety check first: the build must load on this server BEFORE we
  # enable it in php.ini, so an incompatible build can never break sites.
  if ! "$PHP_BIN" -d "extension=$TMP/$SO" -m 2>/dev/null | grep -qi '^lockora$'; then
    echo "PHP $VER: Lockora build does not load on this server, skipped (nothing changed)"
    continue
  fi

  install -m 755 "$TMP/$SO" "$EXT_DIR/lockora.so"
  INI_FILE=""
  if [ -n "$INI_SCAN" ] && [ -d "$INI_SCAN" ]; then
    INI_FILE="$INI_SCAN/99-lockora.ini"
    printf '; Lockora - protected PHP runtime\nextension=lockora.so\n' > "$INI_FILE"
  else
    echo "PHP $VER: add 'extension=lockora.so' to php.ini manually"
  fi

  if "$PHP_BIN" -m 2>/dev/null | grep -qi '^lockora$'; then
    echo "PHP $VER: Lockora installed and enabled"
    installed=$((installed + 1))
  else
    # Roll back: remove ini + extension so PHP is exactly as before.
    [ -n "$INI_FILE" ] && rm -f "$INI_FILE"
    rm -f "$EXT_DIR/lockora.so"
    echo "PHP $VER: verification failed, rolled back (nothing changed)"
  fi
done

# Restart web services so existing sites pick up the extension
command -v systemctl >/dev/null 2>&1 && systemctl restart lshttpd 2>/dev/null || true
/scripts/restartsrv_httpd --graceful >/dev/null 2>&1 || true

echo ""
echo "Done. Lockora is enabled for $installed PHP version(s) on this server."
echo "All current and future cPanel accounts can run Lockora-protected files."
echo "An account can opt out with:  lockora.enable = 0   (in .user.ini)"

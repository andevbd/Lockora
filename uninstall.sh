#!/bin/sh
# Remove Lockora from every PHP version on this server.
set -e
[ "$(id -u)" = "0" ] || { echo "Please run as root (sudo)."; exit 1; }
for d in /opt/cpanel/ea-php*/root/usr/bin /opt/alt/php*/usr/bin /usr/local/bin /usr/bin; do
  [ -x "$d/php" ] || continue
  EXT_DIR=$("$d/php" -r 'echo ini_get("extension_dir");' 2>/dev/null) || continue
  INI_SCAN=$("$d/php" -r 'echo PHP_CONFIG_FILE_SCAN_DIR;' 2>/dev/null)
  rm -f "$EXT_DIR/lockora.so" "$INI_SCAN/99-lockora.ini"
  echo "Removed from $d/php"
done
/scripts/restartsrv_httpd --graceful >/dev/null 2>&1 || true
echo "Lockora has been removed."

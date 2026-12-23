#!/bin/sh
# Lockora installer for cPanel/WHM, CloudLinux 8+ and plain Linux servers.
# Compatible with GLIBC 2.28+; no OpenSSL dependency.
#
#   curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/install.sh | sudo bash
#
# For every PHP binary found, the matching build is first copied into that
# PHP's own extension_dir and test-loaded from there (never from /tmp, which
# is often noexec / CageFS-isolated and cannot be loaded from). Only after a
# successful test-load is 99-lockora.ini written into the scan dir the web
# SAPI actually reads. Any failure rolls that PHP version back completely.
set -u
BASE_URL="${LOCKORA_BASE_URL:-https://raw.githubusercontent.com/andevbd/lockora/main}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT INT TERM

[ "$(id -u)" = "0" ] || { echo "Please run as root (sudo)."; exit 1; }

find_php_binaries() {
  # LOCKORA_SEARCH_DIRS (space separated) overrides detection, for testing.
  if [ -n "${LOCKORA_SEARCH_DIRS:-}" ]; then
    for d in $LOCKORA_SEARCH_DIRS; do
      [ -x "$d/php" ] && echo "$d/php"
    done
  else
    for d in /opt/cpanel/ea-php*/root/usr/bin /opt/alt/php*/usr/bin \
             /usr/local/bin /usr/bin; do
      [ -x "$d/php" ] && echo "$d/php"
    done
  fi | sort -u
}

# The CLI's PHP_CONFIG_FILE_SCAN_DIR does not always match the directory the
# web SAPI (Apache/LiteSpeed/PHP-FPM) scans, especially on EasyApache.
# Derive the known web scan dir from the binary path first.
derive_ini_scan() {
  php_bin="$1"
  case "$php_bin" in
    /opt/cpanel/ea-php*/root/usr/bin/php)
      echo "${php_bin%/root/usr/bin/php}/root/etc/php.d" ;;
    /opt/alt/php*/usr/bin/php)
      prefix="${php_bin%/usr/bin/php}"
      for cand in "$prefix/etc/php.d" "$prefix/etc/php/php.d" \
                  "$prefix/root/etc/php.d"; do
        if [ -d "$cand" ]; then echo "$cand"; return; fi
      done
      echo "$prefix/etc/php.d" ;;
    *)
      scan="$("$php_bin" -r 'echo PHP_CONFIG_FILE_SCAN_DIR;' 2>/dev/null)"
      if [ -n "$scan" ]; then
        echo "$scan"
      else
        # No scan dir compiled in: use php.d next to the loaded php.ini.
        ini="$("$php_bin" -r 'echo php_ini_loaded_file();' 2>/dev/null)"
        [ -n "$ini" ] && echo "$(dirname "$ini")/php.d"
      fi ;;
  esac
}

found=0
installed=0
skipped=0
for PHP_BIN in $(find_php_binaries); do
  VER="$("$PHP_BIN" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null)" || VER=""
  if [ -z "$VER" ]; then
    echo "[skip] $PHP_BIN: could not detect PHP version"
    skipped=$((skipped + 1)); continue
  fi
  found=$((found + 1))
  EXT_DIR="$("$PHP_BIN" -r 'echo ini_get("extension_dir");' 2>/dev/null)"
  INI_SCAN="$(derive_ini_scan "$PHP_BIN")"
  SO="lockora-php${VER}.so"
  echo "[PHP $VER] $PHP_BIN"
  echo "         extension_dir: ${EXT_DIR:-unknown}"
  echo "         ini scan dir:  ${INI_SCAN:-unknown}"

  if [ -z "$EXT_DIR" ] || [ ! -d "$EXT_DIR" ]; then
    echo "         -> SKIPPED: extension_dir missing"
    skipped=$((skipped + 1)); continue
  fi
  if [ -z "$INI_SCAN" ]; then
    echo "         -> SKIPPED: no ini scan dir found"
    skipped=$((skipped + 1)); continue
  fi

  # Get the build: local checkout first, otherwise download.
  SCRIPT_DIR="$(dirname "$0")"
  if [ -f "loaders/$SO" ]; then
    cp "loaders/$SO" "$TMP/$SO"
  elif [ -f "$SCRIPT_DIR/loaders/$SO" ]; then
    cp "$SCRIPT_DIR/loaders/$SO" "$TMP/$SO"
  elif ! curl -fsSL "$BASE_URL/loaders/$SO" -o "$TMP/$SO" 2>/dev/null; then
    echo "         -> SKIPPED: no Lockora build for PHP $VER"
    skipped=$((skipped + 1)); continue
  fi

  # Install into extension_dir first (not enabled yet) and test-load from
  # there. Loading from /tmp fails on noexec/CageFS servers even when the
  # build itself is fine.
  DEST="$EXT_DIR/lockora.so"
  BACKUP=""
  if [ -f "$DEST" ]; then
    BACKUP="$DEST.lockora-backup.$$"
    cp -p "$DEST" "$BACKUP" || BACKUP=""
  fi
  rollback_so() {
    if [ -n "$BACKUP" ] && [ -f "$BACKUP" ]; then
      mv -f "$BACKUP" "$DEST"
    else
      rm -f "$DEST"
    fi
  }

  if ! install -m 755 "$TMP/$SO" "$DEST"; then
    echo "         -> SKIPPED: could not write $DEST"
    rollback_so
    skipped=$((skipped + 1)); continue
  fi

  if ! "$PHP_BIN" -n -d "extension=$DEST" -m 2>/dev/null | grep -qi '^lockora$'; then
    echo "         -> SKIPPED: build does not load on this server (rolled back, nothing enabled)"
    rollback_so
    skipped=$((skipped + 1)); continue
  fi
  echo "         test-load from extension_dir: OK"

  # Enable it where the web SAPI looks.
  mkdir -p "$INI_SCAN" 2>/dev/null || true
  INI_FILE="$INI_SCAN/99-lockora.ini"
  if ! printf '; Lockora - protected PHP runtime\nextension=lockora.so\n' > "$INI_FILE" 2>/dev/null; then
    echo "         -> SKIPPED: could not write $INI_FILE (rolled back)"
    rollback_so
    skipped=$((skipped + 1)); continue
  fi

  if "$PHP_BIN" -m 2>/dev/null | grep -qi '^lockora$'; then
    [ -n "$BACKUP" ] && rm -f "$BACKUP"
    echo "         -> OK: installed and enabled ($INI_FILE)"
    installed=$((installed + 1))
  else
    rm -f "$INI_FILE"
    rollback_so
    echo "         -> FAILED verification after enabling, rolled back (nothing changed)"
    skipped=$((skipped + 1))
  fi
done

echo ""
echo "PHP binaries found: $found, Lockora enabled: $installed, skipped/failed: $skipped"

if [ "$installed" -eq 0 ]; then
  echo "WARNING: Lockora was NOT enabled for any PHP version."
  echo "Check the per-version lines above; no site was changed."
  exit 1
fi

# Restart web services so existing sites pick up the extension.
if command -v systemctl >/dev/null 2>&1; then
  for svc in lshttpd httpd apache2 php-fpm; do
    if systemctl cat "$svc" >/dev/null 2>&1; then
      systemctl restart "$svc" >/dev/null 2>&1 && echo "Restarted $svc" || true
    fi
  done
  # EasyApache / alt-php FPM units, e.g. ea-php84-php-fpm
  for unit in $(systemctl list-unit-files --no-legend 'ea-php*-php-fpm.service' 'alt-php*-php-fpm.service' 2>/dev/null | awk '{print $1}'); do
    systemctl restart "$unit" >/dev/null 2>&1 && echo "Restarted $unit" || true
  done
fi
[ -x /scripts/restartsrv_httpd ] && /scripts/restartsrv_httpd --graceful >/dev/null 2>&1 || true
[ -x /scripts/restartsrv_apache_php_fpm ] && /scripts/restartsrv_apache_php_fpm >/dev/null 2>&1 || true

# CloudLinux CageFS keeps a per-account copy of the filesystem. Without a
# refresh, existing accounts keep seeing the old php.d and report Lockora
# as missing even though it is enabled on the server. Refresh the skeleton
# and remount accounts so they pick up the new extension immediately.
if [ -x /usr/sbin/cagefsctl ]; then
  echo "CageFS detected: refreshing account filesystems..."
  /usr/sbin/cagefsctl --force-update >/dev/null 2>&1 \
    && echo "CageFS skeleton updated" \
    || echo "WARNING: CageFS update failed; run: cagefsctl --force-update"
  /usr/sbin/cagefsctl --remount-all >/dev/null 2>&1 \
    && echo "CageFS accounts remounted" \
    || echo "WARNING: CageFS remount failed; run: cagefsctl --remount-all"
fi

echo ""
echo "Done. Lockora is enabled for $installed PHP version(s) on this server."
echo "All current and future cPanel accounts can run Lockora-protected files."
echo "An account can opt out with:  lockora.enable = 0   (in .user.ini)"

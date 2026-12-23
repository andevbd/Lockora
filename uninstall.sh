#!/bin/sh
# Remove Lockora from every PHP version on this server.
#
#   curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/uninstall.sh | sudo bash
#
# The ini file is removed from the same scan directory the installer wrote
# it to (derived from the binary path, e.g. EasyApache
# /opt/cpanel/ea-phpXX/root/etc/php.d) as well as the CLI scan directory,
# so no leftover 99-lockora.ini can point at a deleted extension.
set -u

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

# Same derivation as install.sh: the CLI's PHP_CONFIG_FILE_SCAN_DIR does not
# always match the directory the web SAPI scans, especially on EasyApache.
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
        ini="$("$php_bin" -r 'echo php_ini_loaded_file();' 2>/dev/null)"
        [ -n "$ini" ] && echo "$(dirname "$ini")/php.d"
      fi ;;
  esac
}

removed=0
for PHP_BIN in $(find_php_binaries); do
  EXT_DIR="$("$PHP_BIN" -r 'echo ini_get("extension_dir");' 2>/dev/null)"
  INI_SCAN="$(derive_ini_scan "$PHP_BIN")"
  CLI_SCAN="$("$PHP_BIN" -r 'echo PHP_CONFIG_FILE_SCAN_DIR;' 2>/dev/null)"

  found_here=0
  if [ -n "$EXT_DIR" ] && [ -f "$EXT_DIR/lockora.so" ]; then
    rm -f "$EXT_DIR/lockora.so" && found_here=1
  fi
  for scan_dir in "$INI_SCAN" "$CLI_SCAN"; do
    if [ -n "$scan_dir" ] && [ -f "$scan_dir/99-lockora.ini" ]; then
      rm -f "$scan_dir/99-lockora.ini" && found_here=1
    fi
  done

  if [ "$found_here" -eq 1 ]; then
    echo "Removed from $PHP_BIN"
    removed=$((removed + 1))
  fi
done

if [ "$removed" -eq 0 ]; then
  echo "Lockora was not found on any PHP version; nothing to remove."
  exit 0
fi

# Restart web services so running processes drop the extension.
if command -v systemctl >/dev/null 2>&1; then
  for svc in lshttpd httpd apache2 php-fpm; do
    if systemctl cat "$svc" >/dev/null 2>&1; then
      systemctl restart "$svc" >/dev/null 2>&1 && echo "Restarted $svc" || true
    fi
  done
  for unit in $(systemctl list-unit-files --no-legend 'ea-php*-php-fpm.service' 'alt-php*-php-fpm.service' 2>/dev/null | awk '{print $1}'); do
    systemctl restart "$unit" >/dev/null 2>&1 && echo "Restarted $unit" || true
  done
fi
[ -x /scripts/restartsrv_httpd ] && /scripts/restartsrv_httpd --graceful >/dev/null 2>&1 || true
[ -x /scripts/restartsrv_apache_php_fpm ] && /scripts/restartsrv_apache_php_fpm >/dev/null 2>&1 || true

# CloudLinux CageFS: refresh per-account filesystems so accounts stop
# seeing the removed extension and its ini file.
if [ -x /usr/sbin/cagefsctl ]; then
  echo "CageFS detected: refreshing account filesystems..."
  /usr/sbin/cagefsctl --force-update >/dev/null 2>&1 \
    && echo "CageFS skeleton updated" \
    || echo "WARNING: CageFS update failed; run: cagefsctl --force-update"
  /usr/sbin/cagefsctl --remount-all >/dev/null 2>&1 \
    && echo "CageFS accounts remounted" \
    || echo "WARNING: CageFS remount failed; run: cagefsctl --remount-all"
fi

echo "Lockora has been removed from $removed PHP version(s)."

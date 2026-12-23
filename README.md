<p align="center">
  <img src="assets/banner.png" alt="Lockora — Protect your PHP code" width="860">
</p>

<h1 align="center">Lockora</h1>

<p align="center">
  <strong>Run protected PHP files on any cPanel, CloudLinux or VPS server —<br>
  installed for every PHP version with a single command.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/PHP-7.4%20%C2%B7%208.0%20%C2%B7%208.1%20%C2%B7%208.2%20%C2%B7%208.3%20%C2%B7%208.4%20%C2%B7%208.5-2563eb" alt="PHP 7.4 to 8.5">
  <img src="https://img.shields.io/badge/Platform-Linux%20x86__64-2563eb" alt="Linux x86_64">
  <img src="https://img.shields.io/badge/cPanel%20%2F%20CloudLinux%20%2F%20VPS-Supported-16a34a" alt="cPanel / CloudLinux / VPS supported">
  <img src="https://img.shields.io/badge/Extension-Free-16a34a" alt="Free extension">
</p>

<p align="center">
  <a href="#install-one-command">Install</a> ·
  <a href="#verify">Verify</a> ·
  <a href="#troubleshooting">Troubleshooting</a> ·
  <a href="#handling-protected-files">Protected files</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="#support">Support</a>
</p>

---

## What is Lockora?

Lockora is a code-protection system for PHP developers who sell or distribute
commercial PHP software — scripts, panels, plugins and Laravel applications.
Protected files run normally, but their source code is not readable.

It has two parts:

| Part | What it is | Price |
| --- | --- | --- |
| **Lockora extension** (this repository) | A small binary PHP extension (`.so`) installed on the server. It runs Lockora-protected files the same way ionCube Loader runs ionCube-protected files. | **Free** |
| **Lockora Encoder** | The online panel developers use to protect their PHP files before distribution — [lockora.bd1b.com](https://lockora.bd1b.com) | Monthly / Lifetime plans |

If a customer buys a Lockora-protected script, their hosting provider only
needs to install this free extension **once** — the same way ionCube Loader
is installed for ionCube-protected software.

### Highlights

| | |
| --- | --- |
| ⚡ **One command** | Installs for **every PHP version** found on the server |
| 🧩 **ea-php + alt-php** | EasyApache and CloudLinux PHP Selector are both detected and enabled |
| 👥 **All accounts** | Enabled at server level — current and future cPanel accounts inherit it automatically |
| 🛡️ **Safe by design** | Test-loaded before enabling, automatic rollback on failure — a bad build changes nothing |
| 🔒 **Private** | No network requests, no telemetry, no data collection |
| ↩️ **Removable** | One-command uninstall, plus per-account on/off |

---

## Is Lockora safe? What does it do on my server?

Lockora is a legitimate developer tool. It is **not** malware, spyware, or a
backdoor, and it does not harm servers or websites:

- It only activates when a PHP file is Lockora-protected. Normal PHP files are
  completely unaffected.
- It makes **no network requests**. There is no telemetry, tracking, or
  phone-home behaviour.
- It does not read, collect, or send your files, credentials, or customer data
  anywhere.
- It does not modify your websites, databases, or server configuration beyond
  adding one `extension=lockora.so` line to PHP's configuration.
- The installer is a plain, readable shell script ([`install.sh`](install.sh)) —
  review it before running, as you should with any installer.
- Every release binary is published with checksums
  ([`SHA256SUMS.txt`](SHA256SUMS.txt)) so you can verify what you downloaded.
- It can be removed at any time with one command (see [Uninstall](#uninstall)).
- Any account can opt out individually (see [Per-account on/off](#per-account-onoff)).

---

## Install (one command)

Run as **root** on the server:

```bash
curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/install.sh | sudo bash
```

<p align="center">
  <img src="assets/install.png" alt="Lockora one-command install" width="760">
</p>

The installer automatically detects every PHP installation on the server and
installs the matching Lockora build for each one:

- **cPanel / WHM** — EasyApache PHP (`/opt/cpanel/ea-php*/`)
- **CloudLinux** — alt-php / PHP Selector (`/opt/alt/php*/`)
- **Plain VPS** — system PHP (`/usr/bin/php`, `/usr/local/bin/php`)

Both **ea-php and alt-php are enabled** when both are present, so a site keeps
working whichever PHP version or handler it is switched to. Because Lockora is
enabled at server level, **all current and future cPanel accounts inherit it
automatically** — no per-account setup is needed.

### How the installer protects your server

For every PHP binary it finds, the installer:

1. Copies the matching build into that PHP's own **extension directory** and
   **test-loads it from there** — never from `/tmp`, which is often
   `noexec` / CageFS-isolated and cannot be loaded from. (Test-loading from
   `/tmp` was a real-world failure on CloudLinux: the build was fine, the
   test location was not, and versions were silently skipped.)
2. Only after a successful test-load, writes `99-lockora.ini` into the ini
   scan directory the **web server actually reads** — for EasyApache that is
   `/opt/cpanel/ea-phpXX/root/etc/php.d`, which is not always what the CLI
   reports.
3. Verifies the extension is loaded, and **rolls that PHP version back
   completely** if verification fails. A build that does not load on your
   server changes nothing and cannot break your sites.
4. On CloudLinux, refreshes **CageFS** (`cagefsctl --force-update` +
   `--remount-all`) so existing accounts see the new extension without a
   manual refresh, and restarts Apache / LiteSpeed / PHP-FPM.
5. Prints **one result line per PHP binary** plus a final enabled count. If no
   PHP version could be enabled, it says so clearly and exits with an error
   instead of claiming success.

---

## Verify

```bash
php -m | grep -i lockora
php -r "echo lockora_version();"
```

On cPanel, check the exact PHP version your site uses, for example:

```bash
/opt/cpanel/ea-php84/root/usr/bin/php -m | grep -i lockora
ls /opt/cpanel/ea-php84/root/etc/php.d/99-lockora.ini
```

To verify from the browser — exactly what a website sees — put a small check
page in the site's document root:

```php
<?php
echo 'PHP ' . PHP_VERSION . '<br>';
echo 'lockora: ' . (extension_loaded('lockora')
    ? 'YES ' . phpversion('lockora')
    : 'NO') . '<br>';
echo 'php.ini: ' . (php_ini_loaded_file() ?: '-') . '<br>';
echo 'Additional ini files: ' . (php_ini_scanned_files() ?: '-');
```

`lockora: YES` with a version number means the site can run protected files.
Delete the check page when you are done.

<p align="center">
  <img src="assets/verify.png" alt="Verifying Lockora is installed" width="760">
</p>

---

## Troubleshooting

Real lessons from production CloudLinux / cPanel servers:

| Symptom | Cause | Fix |
| --- | --- | --- |
| Installer says success, but a site shows `lockora: NO` | The site runs a different PHP than the one you checked — ea-php vs alt-php, or another version entirely | Check the site's real PHP version with the check page above, then re-run the installer and read its per-version lines. Both ea-php and alt-php are enabled when present. |
| `lockora: NO` after uploading a zip to the account | A `.user.ini` inside the zip switched the account to a different PHP version/handler where Lockora was not enabled | Remove or correct the `.user.ini`, or re-run the installer so every version is enabled. Check `php.ini:` on the check page to see which PHP the site is really using. |
| Extension enabled on the server, but existing accounts don't see it | CloudLinux **CageFS** keeps a per-account copy of the filesystem | The installer now refreshes CageFS automatically. Manually: `cagefsctl --force-update && cagefsctl --remount-all` |
| `Lockora: integrity check failed (file modified?)` | The protected file was opened, pasted or saved in a text editor (e.g. the cPanel editor), which corrupts its binary contents | Re-upload the original protected file **as binary** — see [Handling protected files](#handling-protected-files). The extension is working; the file is damaged. |
| A `SKIPPED` line in the installer output | That build did not test-load on this server and was rolled back; nothing was enabled or changed for that version | Read the reason on that line and the final enabled count. Other versions are unaffected. |
| Site still shows the old result right after installing | Running web processes have not picked up the extension yet | Restart Apache / LiteSpeed / PHP-FPM (the installer tries automatically), then re-check. |

---

## Handling protected files

> ⚠️ **Protected files are binary. Upload them as binary — never edit them.**

- Upload with **File Manager → Upload**, FTP in binary mode, or a **zip upload
  + extract**.
- **Never** open, copy-paste, or save a protected file in the cPanel editor or
  any text editor. Editors rewrite the file as text and corrupt it; the
  extension then refuses to run it with
  `Lockora: integrity check failed (file modified?)`.
- If that happens, simply re-upload the original file as binary. No server
  change is needed.

---

## Per-account on/off

Lockora is enabled by default. A single account can turn it off by adding this
line to its `.user.ini`:

```ini
lockora.enable = 0
```

Set it back to `1` (or remove the line) to turn it on again.

> Note: a `.user.ini` can also change which PHP version/handler an account
> uses. If Lockora suddenly appears as `NO` on one account, check that file
> first (see [Troubleshooting](#troubleshooting)).

## Update

Run the install command again — it replaces the extension with the latest build:

```bash
curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/install.sh | sudo bash
```

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/uninstall.sh | sudo bash
```

This removes the extension and its `99-lockora.ini` from every PHP version —
from the same ini scan directories the installer wrote to — and refreshes
CageFS so accounts stop seeing it. Websites that do not use Lockora-protected
files are not affected.

## Manual install

1. Download the build for your PHP version from [`loaders/`](loaders/)
   (for example `lockora-php8.2.so` for PHP 8.2).
2. Copy it into PHP's extension directory as `lockora.so`.
   Find the directory with: `php -i | grep extension_dir`
3. Add `extension=lockora.so` to your `php.ini` (or a file in the ini scan
   dir — for EasyApache, `/opt/cpanel/ea-phpXX/root/etc/php.d/`).
4. On CloudLinux, refresh CageFS:
   `cagefsctl --force-update && cagefsctl --remount-all`
5. Restart PHP-FPM / Apache / LiteSpeed.
6. Verify with `php -m | grep -i lockora`.

---

## Supported platforms

| Platform | PHP versions | Status |
| --- | --- | --- |
| cPanel / WHM (EasyApache) | 7.4, 8.0–8.5 | ✅ Supported |
| CloudLinux 8+ (alt-php) | 7.4, 8.0–8.5 | ✅ Supported |
| Linux VPS (Ubuntu/Debian/CentOS/AlmaLinux) | 7.4, 8.0–8.5 | ✅ Supported |
| Architecture | x86_64 | ✅ Supported |
| System libraries | GLIBC 2.28 or newer; no OpenSSL dependency | ✅ Supported |
| ARM64 | — | Planned |

---

## For developers: protecting your code

The **Lockora Encoder** at [lockora.bd1b.com](https://lockora.bd1b.com) protects
PHP files and whole projects — including Laravel applications — from the online
panel, the API or the terminal CLI, with:

- Secure code protection — the protected source is not readable
- Domain locking (run only on the licensed domain)
- Expiry dates
- Customer watermarking (trace leaked copies)
- Anti-tamper integrity checking

Your customers' servers only need this free extension. If the extension is
missing, a protected file shows a clear message asking the hosting provider to
install Lockora, with a link to this page.

---

## FAQ

**Will Lockora slow down my server?**
No. It does nothing at all for normal PHP files, and protected files run
through the extension with no noticeable overhead.

**Does Lockora phone home or collect data?**
No. It makes no network requests and collects nothing.

**Can a shared-hosting customer install it themselves?**
No — like ionCube Loader, a binary extension must be installed by the hosting
provider (root). That is why installation is a single command for providers.

**The installer enabled some versions but a site still shows `lockora: NO`. Why?**
The site is probably running a different PHP (ea-php vs alt-php, or another
version), possibly switched by a `.user.ini` in the account. Use the browser
check page under [Verify](#verify) to see the site's real PHP and ini files,
then re-run the installer.

**A protected file says "integrity check failed". Is the extension broken?**
No — that message means the extension is running and detected a damaged file,
almost always because the file was pasted or saved through a text editor.
Re-upload the original file as binary (see
[Handling protected files](#handling-protected-files)).

**What happens if I remove Lockora?**
Only Lockora-protected files stop running (they show an install message).
Everything else on the server keeps working normally.

---

## License

The Lockora extension is free to install and use on any number of servers,
including commercial hosting. See [LICENSE](LICENSE) for the full terms.
The Lockora Encoder is a separate commercial product.

## Support

- Documentation: this README
- Issues: please open a GitHub issue with your PHP version, server type
  (cPanel / CloudLinux / VPS) and the installer's per-version output —
  never post passwords or private keys.
- Security reports: see [SECURITY.md](SECURITY.md)

---

<p align="center">
  <img src="assets/logo.png" alt="Lockora logo" width="72"><br>
  <strong>Lockora</strong> — Protect your PHP code.
</p>

<p align="center">
  <img src="assets/banner.png" alt="Lockora — Protect your PHP code" width="860">
</p>

<p align="center">
  <strong>Lockora</strong> is a free PHP extension that runs Lockora-protected PHP files
  on cPanel and VPS servers. One command installs it for every PHP version on the server.
</p>

<p align="center">
  PHP 7.4 · 8.0 · 8.1 · 8.2 · 8.3 · 8.4 · 8.5 &nbsp;|&nbsp; Linux x86_64 &nbsp;|&nbsp; cPanel / CloudLinux / VPS
</p>

---

## What is Lockora?

Lockora is a code-protection system for PHP developers who sell or distribute
commercial PHP software (scripts, panels, plugins, Laravel applications).

It has two parts:

| Part | What it is | Price |
| --- | --- | --- |
| **Lockora extension** (this repository) | A small binary PHP extension (`.so`) installed on the server. It runs Lockora-protected files the same way ionCube Loader runs ionCube-protected files. The source code is not readable. | **Free** |
| **Lockora Encoder** | The online panel developers use to protect their PHP files before distribution — [lockora.bd1b.com](https://lockora.bd1b.com) | Monthly / Lifetime plans |

If a customer buys a Lockora-protected script, their hosting provider only needs
to install this free extension once — the same way ionCube Loader is installed
for ionCube-protected software.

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

## Install (one command)

Run as **root** on the server:

```bash
curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/install.sh | sudo bash
```

The installer verifies that the extension loads on your server before enabling
it, and automatically rolls back if verification fails — a build that does
not load on your server changes nothing and cannot break your sites. It
test-loads each build from that PHP's own extension directory (not `/tmp`,
which is often `noexec`/CageFS-isolated), writes `99-lockora.ini` into the
ini scan directory the web server actually reads (for EasyApache that is
`/opt/cpanel/ea-phpXX/root/etc/php.d`), and prints one result line per PHP
binary plus a final enabled count. If no PHP version could be enabled it
says so clearly and exits with an error instead of claiming success.

The installer automatically detects every PHP installation on the server and
installs the matching Lockora build for each one:

- **cPanel / WHM** — EasyApache PHP (`/opt/cpanel/ea-php*/`)
- **CloudLinux** — alt-php / PHP Selector (`/opt/alt/php*/`)
- **Plain VPS** — system PHP (`/usr/bin/php`, `/usr/local/bin/php`)

Because it is enabled at server level, **all current and future cPanel accounts
inherit it automatically** — no per-account setup is needed.

<p align="center">
  <img src="assets/install.png" alt="Lockora one-command install" width="760">
</p>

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

**Troubleshooting:** if a site still reports Lockora as not installed, re-run
the installer and read its per-version lines — each PHP binary shows its
extension directory, ini scan directory and result. A `SKIPPED` line means
that version was rolled back and nothing was enabled for it; the final line
shows how many versions were actually enabled. After installing, restart
Apache/LiteSpeed/PHP-FPM (the installer tries this automatically) so running
web processes pick up the extension.

<p align="center">
  <img src="assets/verify.png" alt="Verifying Lockora is installed" width="760">
</p>

## Per-account on/off

Lockora is enabled by default. A single account can turn it off by adding this
line to its `.user.ini`:

```ini
lockora.enable = 0
```

Set it back to `1` (or remove the line) to turn it on again.

## Update

Run the install command again — it replaces the extension with the latest build:

```bash
curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/install.sh | sudo bash
```

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/andevbd/lockora/main/uninstall.sh | sudo bash
```

This removes the extension and its configuration from every PHP version.
Websites that do not use Lockora-protected files are not affected.

## Manual install

1. Download the build for your PHP version from [`loaders/`](loaders/)
   (for example `lockora-php8.2.so` for PHP 8.2).
2. Copy it into PHP's extension directory as `lockora.so`.
   Find the directory with: `php -i | grep extension_dir`
3. Add `extension=lockora.so` to your `php.ini` (or a file in the ini scan dir).
4. Restart PHP-FPM / Apache / LiteSpeed.
5. Verify with `php -m | grep -i lockora`.

## Supported platforms

| Platform | PHP versions | Status |
| --- | --- | --- |
| cPanel / WHM (EasyApache) | 7.4, 8.0–8.5 | Supported |
| CloudLinux 8+ (alt-php) | 7.4, 8.0–8.5 | Supported |
| Linux VPS (Ubuntu/Debian/CentOS/AlmaLinux) | 7.4, 8.0–8.5 | Supported |
| Architecture | x86_64 | Supported |
| System libraries | GLIBC 2.28 or newer; no OpenSSL dependency | Supported |
| ARM64 | — | Planned |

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

## FAQ

**Will Lockora slow down my server?**
No. It does nothing at all for normal PHP files, and protected files run
through the extension with no noticeable overhead.

**Does Lockora phone home or collect data?**
No. It makes no network requests and collects nothing.

**Can a shared-hosting customer install it themselves?**
No — like ionCube Loader, a binary extension must be installed by the hosting
provider (root). That is why installation is a single command for providers.

**What happens if I remove Lockora?**
Only Lockora-protected files stop running (they show an install message).
Everything else on the server keeps working normally.

## License

The Lockora extension is free to install and use on any number of servers,
including commercial hosting. See [LICENSE](LICENSE) for the full terms.
The Lockora Encoder is a separate commercial product.

## Support

- Documentation: this README
- Issues: please open a GitHub issue with your PHP version and server type
  (cPanel / CloudLinux / VPS) — never post passwords or private keys.
- Security reports: see [SECURITY.md](SECURITY.md)

---

<p align="center">
  <img src="assets/logo.png" alt="Lockora logo" width="72"><br>
  <strong>Lockora</strong> — Protect your PHP code.
</p>

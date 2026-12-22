# Part 19 — Automated wildcard certificates with acme.sh and acme-dns

![The quarterly cert renewal ritual, receiving the send-off it deserves](hero.webp)

> Blog post: [Part 19 — How I Run My Entire Digital Life on a Raspberry Pi: Automate Your Wildcard Certificates Forever with a Free CNAME Trick](https://cslev.vip/blog/raspberry-pi-self-hosting-part-19/)

## What this sets up
Fully unattended renewal of the wildcard Let's Encrypt certificate used by the Part 16 NGINX, on a registrar with no usable DNS API (Namecheap). A single permanent CNAME delegates `_acme-challenge.yourdomain.tld` to the public acme-dns instance (`auth.acme-dns.io`), and acme.sh updates the TXT record there over its REST API, so no static IP or paid API tier is needed. As a bonus, the website and mailbox still on cPanel hosting get their own non-wildcard certificate (HTTP-01), so the wildcard key never leaves the Pi.

## Files
| File | Goes to | Notes |
| --- | --- | --- |
| [`cpanel-hosting/crontab.snippet`](cpanel-hosting/crontab.snippet) | cPanel > Cron Jobs on the shared hosting (not the Pi) | Bonus round only; daily renewal on the hosting |

There are no Pi-side config files. acme.sh writes its own config (`~/.acme.sh/yourdomain.tld_ecc/yourdomain.tld.conf`) and installs its own user crontab entry.

## Prerequisites
- [Part 16](../part-16-nginx-remote-access/): the NGINX reverse proxy with the shared `ssl.conf` and a wildcard certificate.
- [Part 1](../part-01-hardware-encrypted-storage/): the acme-dns credentials end up in your home directory; on an encrypted disk they are protected at rest.

## Configure
1. Install acme.sh as your normal user (not root) and switch its default CA to Let's Encrypt (it defaults to ZeroSSL):
   ```console
   $ sudo apt install curl cron openssl -y
   $ curl https://get.acme.sh | sh -s email=admin@yourdomain.tld
   $ source ~/.bashrc
   $ acme.sh --set-default-ca --server letsencrypt
   ```
2. Start the issuance. On the first run acme.sh registers its own acme-dns account, prints the CNAME to create, and waits:
   ```console
   $ ACMEDNS_UPDATE_URL="https://auth.acme-dns.io/update" \
     acme.sh --issue --dns dns_acmedns \
       -d yourdomain.tld -d '*.yourdomain.tld' --server letsencrypt
   ```
3. Do not press Enter yet. At your registrar (Namecheap: Advanced DNS), add a CNAME record `_acme-challenge` pointing to `<uuid>.auth.acme-dns.io`, using exactly the value acme.sh printed. Wait until `dig CNAME _acme-challenge.yourdomain.tld +short` returns it. This record is permanent.
4. Press Enter. The certs land in `/home/USER/.acme.sh/yourdomain.tld_ecc/`.
5. Point the Part 16 NGINX at the new files (see below) and restart it.
6. Confirm the renewal job exists with `crontab -l | grep acme` (it should run `acme.sh --cron` daily). If it's missing, run `acme.sh --install-cronjob`.

Gotchas from the post: don't register with acme-dns by hand via `curl` (acme.sh uses its own account), don't create `~/.acme.sh/acmedns.json` (that is certbot's hook format, which acme.sh ignores), and add `--force` when re-running after a failed attempt.

### Bonus: cPanel hosting
1. Enable SSH in cPanel. Make sure `yourdomain.tld`, `www`, `mail`, `autoconfig` and `autodiscover` all resolve to the hosting IP, not the Pi. A wildcard DDNS record can quietly capture them.
2. On the hosting, install acme.sh as above, then issue by web root and deploy into cPanel:
   ```console
   $ acme.sh --issue -w ~/public_html \
       -d yourdomain.tld -d www.yourdomain.tld \
       -d mail.yourdomain.tld -d autoconfig.yourdomain.tld -d autodiscover.yourdomain.tld
   $ acme.sh --deploy -d yourdomain.tld --deploy-hook cpanel_uapi
   ```
   Leave out cPanel's proxy names (`cpanel`, `webmail`, `webdisk`, `cpcalendars`, `cpcontacts`). They fail validation, and a single failing name aborts the whole order.
3. Add `cpanel-hosting/crontab.snippet` as a daily cron job. Test it in a cron-like environment, since cron's minimal `PATH` may not find `uapi`:
   ```console
   $ env -i HOME="$HOME" PATH=/usr/bin:/bin /bin/sh -c \
     "$HOME/.acme.sh/acme.sh --renew -d yourdomain.tld --force --ecc"
   ```
4. Use `openssl s_client` to check that ports 443, 993 and 465 serve a Let's Encrypt certificate. Then delete the old wildcard cert and key from cPanel's SSL storage.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
**[Part 16](../part-16-nginx-remote-access/) nginx `docker-compose.yml`**: mount the acme.sh certificate directory instead of the certbot `/etc/letsencrypt/live` and `/etc/letsencrypt/archive` mounts:
```yaml
volumes:
  - /home/USER/.acme.sh/yourdomain.tld_ecc:/etc/ssl/yourdomain.tld:ro
```

**[Part 16](../part-16-nginx-remote-access/) `ssl.conf`**: switch the certificate paths to the acme.sh filenames. The post gives the filename mapping (`fullchain.pem` becomes `fullchain.cer`, `privkey.pem` becomes `yourdomain.tld.key`); the paths below follow from the mount above:
```nginx
ssl_certificate             /etc/ssl/yourdomain.tld/fullchain.cer;
ssl_certificate_key         /etc/ssl/yourdomain.tld/yourdomain.tld.key;
```
Everything else from Part 16 (TLS hardening, per-service configs, mTLS) stays the same.

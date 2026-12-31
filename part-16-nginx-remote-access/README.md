# Part 16 — NGINX reverse proxy, DDNS, Let's Encrypt wildcard cert, IP blocklists and mTLS

![No tunnel, no middleman. Just my own front door.](hero.webp)

> Blog post: [Part 16 — How I Run My Entire Digital Life on a Raspberry Pi: True Remote Access Freedom via Battle-Tested NGINX and No External Gatekeepers](https://cslev.vip/blog/raspberry-pi-self-hosting-part-16/)

## What this sets up
Replaces the Cloudflare Tunnel from Part 4 with direct remote access: router port forwarding, `ddclient` keeping a Namecheap DDNS record pointed at your public IP, a Let's Encrypt wildcard certificate obtained via the DNS challenge, and an NGINX container acting as the TLS-terminating reverse proxy (hardened TLS settings, security headers, rate limiting). Community IP blocklists (ipset) are dropped by `iptables` rules in `INPUT` and `DOCKER-USER`, so they also cover the Docker-published ports, and a self-signed CA adds mutual TLS (client certificates) per service.

## Files
| File | Goes to (on the Pi) | Notes |
|------|---------------------|-------|
| [docker-compose.yml](docker-compose.yml) | `/mnt/storage/docker/nginx/docker-compose.yml` | Run over SSH, not via Portainer |
| [config/nginx/nginx.conf](config/nginx/nginx.conf) | `/mnt/storage/docker/nginx/config/nginx/nginx.conf` | Main config, `mylimit` rate-limit zone, WebSocket `map`, the bot-defense maps, plus the zones later parts need |
| [config/nginx/ssl.conf](config/nginx/ssl.conf) | `/mnt/storage/docker/nginx/config/nginx/ssl.conf` | Shared TLS settings and headers; mTLS CA lines enabled (final state) |
| [config/nginx/proxy.conf](config/nginx/proxy.conf) | `/mnt/storage/docker/nginx/config/nginx/proxy.conf` | Shared proxy headers/timeouts |
| [config/nginx/conf.d/portainer.conf](config/nginx/conf.d/portainer.conf) | `/mnt/storage/docker/nginx/config/nginx/conf.d/portainer.conf` | Example subdomain, with `ssl_verify_client on` (final state) |
| [config/nginx/conf.d/bot-defense.inc](config/nginx/conf.d/bot-defense.inc) | `/mnt/storage/docker/nginx/config/nginx/conf.d/bot-defense.inc` | Returns 444 to scanner probes (`$bot_probe` map in `nginx.conf`). Include inside `server {}` on every vhost |
| [config/nginx/conf.d/bot-defense-php.inc](config/nginx/conf.d/bot-defense-php.inc) | `/mnt/storage/docker/nginx/config/nginx/conf.d/bot-defense-php.inc` | Returns 444 to any `.php` request (`$bot_probe_php` map). Never include it on Nextcloud |
| [config/nginx/conf.d/00-default.conf](config/nginx/conf.d/00-default.conf) | `/mnt/storage/docker/nginx/config/nginx/conf.d/00-default.conf` | Refuses requests for the bare IP or unknown hostnames |
| [html/robots.txt](html/robots.txt) | `/mnt/storage/docker/nginx/html/robots.txt` | Disallow all crawlers |
| [host/etc/ddclient.conf](host/etc/ddclient.conf) | `/etc/ddclient.conf` | Namecheap DDNS client |
| [host/etc/logrotate.d/nginx-docker](host/etc/logrotate.d/nginx-docker) | `/etc/logrotate.d/nginx-docker` | Weekly log rotation; must be owned by root |

The mTLS certificates in `/mnt/storage/docker/nginx/certs/` are generated on the Pi (see below) and are not part of this repo. Neither are the firewall blocklists: the scripts from [cslev/ipsets_to_block](https://github.com/cslev/ipsets_to_block) install their own cron jobs, systemd units and rules (step 11).

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker and the external `pi_docker_network` (NGINX gets `172.30.1.251`; Portainer is at `172.30.1.250:9000`).
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at `172.30.1.3`, used as the container's DNS.
- A domain at Namecheap, and a router where you can set port forwarding (DNAT).

## Configure
1. Router: forward SSH (custom external port, e.g. `5544` -> `22`), `80` -> `80` and `443` -> `443` to the Pi's LAN IP.
2. Namecheap, Advanced DNS: enable Dynamic DNS and copy the DDNS password; create an `A + Dynamic DNS` record for a subdomain such as `server` (any IP, e.g. `127.0.0.1`).
3. `sudo apt-get install ddclient`, copy `host/etc/ddclient.conf` to `/etc/ddclient.conf`, replace `yourdomain.tld` and `YOUR_TOKEN`, then `sudo systemctl restart ddclient && sudo systemctl enable ddclient`.
4. `sudo apt install certbot`, then request the wildcard cert with the DNS challenge (`sudo certbot certonly --manual --preferred-challenges dns --email YOUR_EMAIL_ADDRESS -d yourdomain.tld -d '*.yourdomain.tld'`). Add the TXT record at Namecheap and confirm with `dig @1.1.1.1 _acme-challenge.yourdomain.tld` before pressing Enter. Certs land in `/etc/letsencrypt/live/<domain>/`. This has to be repeated by hand before the certificate expires; [Part 19](../part-19-wildcard-certs-acme-dns/) automates it. After a renewal, run `sudo docker exec nginx nginx -s reload`.
5. Create `/mnt/storage/docker/nginx/{log,config/nginx/conf.d,html,certs}` and copy the files from this directory into place. Replace `yourdomain.tld` (including subdomains like `sso.yourdomain.tld`) with your own domain everywhere.
6. Set up log rotation: `sudo install -o root -g root -m 644 host/etc/logrotate.d/nginx-docker /etc/logrotate.d/`, and test it with `sudo logrotate -f /etc/logrotate.d/nginx-docker` once NGINX runs.
7. Generate the mTLS certs in `/mnt/storage/docker/nginx/certs/` (step 8), or, if you skip mTLS, comment out the `ca.crt` line in `docker-compose.yml` (otherwise Docker creates a directory with that name), the `ssl_trusted_certificate` / `ssl_client_certificate` lines in `ssl.conf` and `ssl_verify_client on;` in the `conf.d/*.conf` files.
8. mTLS with `openssl` (see the post for full commands): self-signed CA `ca.key`/`ca.crt` (`CN=my-ca`, 1096 days); a client key/CSR (`CN=my-pi-client`) signed by the CA; export `client.p12` (`openssl pkcs12 -export -out client.p12 -inkey client.key -in client.crt -certfile ca.crt`) and import it into your browser/phone. `chmod 600` the keys. NGINX only needs `ca.crt`; keep `ca.key` off the Pi if you can.
9. `cd /mnt/storage/docker/nginx && sudo docker compose up -d`.
10. For each service, add a `CNAME` at Namecheap (e.g. `portainer` -> `server.yourdomain.tld`) and a matching `conf.d/<service>.conf` modelled on `portainer.conf`. Include `bot-defense.inc` in every vhost, and `bot-defense-php.inc` in every vhost except Nextcloud's.
11. Firewall blocklists: clone [cslev/ipsets_to_block](https://github.com/cslev/ipsets_to_block) into `/opt/ipsets_to_block`, not `/mnt/storage` (the scripts call each other and cron calls them, which fails on a `noexec` mount). Then run its numbered scripts in order as root: `0_bootstrap.sh`, the three `1_update_*.sh`, `2_setup_cron.sh` (nightly refresh in `/etc/crontab`), `3_setup_persistence.sh` (restores the sets at boot) and `4_setup_firewall.sh` (DROP rules in `INPUT` and `DOCKER-USER`, re-applied at boot and on Docker restarts). Check with `sudo iptables -S DOCKER-USER` and `sudo iptables -S INPUT`.
12. Test from a machine outside your network: add its public IPv4 to a set (`sudo ipset add sans_dshield <TEST-IP>`), then `curl -4 --max-time 10 https://portainer.yourdomain.tld/` from it should time out. Remove it again with `sudo ipset del sans_dshield <TEST-IP>`. The lists are IPv4 only, so IPv6 traffic is not filtered.
13. Optional: `sudo /usr/local/sbin/ipset_firewall.sh status` shows the drop counters. For logging, add `IPSET_FIREWALL_LOG="yes"` to `/etc/default/ipsets-to-block` and `sudo systemctl restart ipsets-to-block-firewall.service`; drops then show up as `IPSET-<SET>-DROP:` in `journalctl -k` (rate limited).
14. Ports: behind a router, only the forwarded ports (step 1) reach the Pi, so no host port rules are needed. Docker-published ports skip `INPUT` anyway; publish only what must be reachable.

## Changes to earlier parts
- [Part 4](../part-04-cloudflare-tunnel-ssh/): the Cloudflare Tunnel is no longer needed for remote access; the domain's DNS goes back to Namecheap.
- [Part 12](../part-12-keycloak/): the compose file works behind NGINX as it is. Use Part 12's [`nginx/conf.d/keycloak.conf`](../part-12-keycloak/nginx/conf.d/keycloak.conf) as its vhost.

## Changed by later parts
Already merged into the files here, each marked with a `# Part N` comment:
- `config/nginx/nginx.conf`: rate-limit zones needed by the vhosts of [Part 5](../part-05-vaultwarden/), [Part 13](../part-13-outline/), [Part 17](../part-17-dns-anywhere-doh-dot/), [Part 20/A](../part-20a-metube/) and [Part 20/C](../part-20c-navidrome/), plus Part 17's `stream {}` block for DNS-over-TLS. A vhost that refers to a missing zone stops nginx from starting, so keep the zones for services you run.
- `docker-compose.yml`: Part 17's port `853` and `stream.d/` mount. Part 19's acme.sh certificate mount is included as a commented-out alternative to the two Let's Encrypt lines.
- `config/nginx/ssl.conf`: Part 19's acme.sh certificate paths, commented out.

Vhost files for the other services live in their own part's `nginx/conf.d/`. Copy the ones you need into `/mnt/storage/docker/nginx/config/nginx/conf.d/`.

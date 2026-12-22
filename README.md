# How I Run My Entire Digital Life on a Raspberry Pi

![](part-01-hardware-encrypted-storage/hero.webp)

Companion repo for the [Raspberry Pi self-hosting blog series](https://cslev.vip/blog/raspberry-pi-self-hosting-part-1/). Each part of the series has its own directory with the Docker Compose files and configs from that post, a short README on how to set it up, and a link back to the full post.

These are the **example setups from the posts**, not a dump of a live system. Domains, passwords, tokens and IPs are placeholders (`yourdomain.tld`, `CHANGE_ME`, `172.30.1.x`, ...). Replace them before deploying.

## The series

| Part | Directory | What it sets up |
|---|---|---|
| 1 | [part-01-hardware-encrypted-storage](part-01-hardware-encrypted-storage/) | Hardware, LUKS-encrypted SSD unlocked by a USB key, swap/log/cache moved off the SD card, earlyoom, watchdog |
| 2 | [part-02-docker-portainer](part-02-docker-portainer/) | Docker, the shared `pi_docker_network`, Docker data on the SSD, Portainer |
| 3 | [part-03-pihole-dnscrypt](part-03-pihole-dnscrypt/) | Pi-hole with dnscrypt-proxy for encrypted upstream DNS |
| 4 | [part-04-cloudflare-tunnel-ssh](part-04-cloudflare-tunnel-ssh/) | Remote access through a Cloudflare Tunnel, SSH keys |
| 5 | [part-05-vaultwarden](part-05-vaultwarden/) | Vaultwarden (Bitwarden-compatible password manager) |
| 6 | [part-06-nextcloud](part-06-nextcloud/) | Nextcloud with MariaDB and Redis |
| 7 | [part-07-transmission-vpn](part-07-transmission-vpn/) | Transmission behind OpenVPN, NFS share |
| 8 | [part-08-home-assistant](part-08-home-assistant/) | Home Assistant, kiosk display, host control via a named pipe |
| 9 | [part-09-gotify](part-09-gotify/) | Gotify push notifications |
| 10 | [part-10-monitoring-grafana-prometheus](part-10-monitoring-grafana-prometheus/) | Node Exporter, smartctl exporter, Prometheus, Grafana |
| 11 | [part-11-watchtower](part-11-watchtower/) | Watchtower automatic image updates |
| 12 | [part-12-keycloak](part-12-keycloak/) | Keycloak single sign-on |
| 13 | [part-13-outline](part-13-outline/) | Outline notes/wiki |
| 14 | [part-14-matrix-synapse](part-14-matrix-synapse/) | Matrix Synapse chat server |
| 15 | [part-15-cadvisor](part-15-cadvisor/) | cAdvisor container metrics |
| 16 | [part-16-nginx-remote-access](part-16-nginx-remote-access/) | NGINX reverse proxy, DDNS, wildcard certs, mTLS, UFW + ipset blocklists |
| 17 | [part-17-dns-anywhere-doh-dot](part-17-dns-anywhere-doh-dot/) | DoH/DoT with dnsdist in front of Pi-hole |
| 18 | [part-18-ferdium](part-18-ferdium/) | Ferdium server (messenger hub) |
| 19 | [part-19-wildcard-certs-acme-dns](part-19-wildcard-certs-acme-dns/) | Automatic wildcard certificate renewal with acme.sh + acme-dns |
| 20/A | [part-20a-metube](part-20a-metube/) | Self-hosted music, part 1: finding music with MeTube |
| 20/B | [part-20b-beets](part-20b-beets/) | Self-hosted music, part 2: tagging with beets |
| 20/C | [part-20c-navidrome](part-20c-navidrome/) | Self-hosted music, part 3: streaming with Navidrome |

## Layout of each part

```
part-NN-name/
├── README.md            what it sets up, file → Pi path table, prerequisites, setup steps
├── hero.webp            the post's hero image
├── docker-compose.yml   the stack (if the part has one)
├── nginx/conf.d/*.conf  reverse-proxy vhost for Part 16's NGINX
├── host/...             host-level files (fstab, crontab, systemd, /etc/...), mirroring the target path
└── *.snippet            fragments to merge into an existing file, not to replace it
```

Every config file starts with a comment naming its part, the blog post, and, where the post gives it, the path it goes to on the Pi.

## Things that span several parts

- **Shared network.** Almost every stack joins the external `pi_docker_network` (`172.30.1.0/24`) created in [Part 2](part-02-docker-portainer/). Create it before deploying anything else.
- **Later posts change earlier ones.** Where a later post changes an earlier part's files, the change is merged into the earlier part's files and marked with a `# Part N` comment. The earlier README lists these under "Changed by later parts". Optional changes, like Keycloak SSO for Grafana, are left commented out.
- **DNS stack.** [Part 17](part-17-dns-anywhere-doh-dot/) replaces [Part 3](part-03-pihole-dnscrypt/)'s compose file. Run one or the other, not both (same container names).
- **NGINX.** [Part 16](part-16-nginx-remote-access/) owns the NGINX stack and main config. Other parts ship only their vhost file. Part 16's `nginx.conf` already holds the rate-limit zones those vhosts need.

## Deploying

The posts deploy stacks through Portainer, but every compose file also works without it:

```console
$ cd part-05-vaultwarden
$ docker compose up -d
```

Host paths in the compose files are absolute (`/mnt/storage/docker/...`), so the stacks don't depend on where this repo is checked out.

## License

Configs, scripts and other code are [MIT](LICENSE). Images and documentation text are [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), so reuse them freely with credit. See [LICENSE](LICENSE) for details.

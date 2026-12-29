# Part 3 — Pi-hole with dnscrypt-proxy

![Ads in the bin, everything else sealed before it leaves the house.](hero.webp)

> Blog post: [Part 3 — How I Run My Entire Digital Life on a Raspberry Pi: Protect the DNS communication of your entire home](https://cslev.vip/blog/raspberry-pi-self-hosting-part-3/)

## What this sets up
Network-wide ad blocking with Pi-hole, which forwards every query to dnscrypt-proxy, which encrypts it (DNSCrypt / DoH) and spreads it across the 5 fastest public resolvers. Pi-hole gets its own LAN address (`192.168.22.252`) through a macvlan network, plus `172.30.1.3` on `pi_docker_network`. Later parts point their containers' `dns:` at `172.30.1.3`.

## Files
| File | Goes to (on the Pi) | Notes |
|------|---------------------|-------|
| [docker-compose.yml](docker-compose.yml) | Portainer stack `dns` | Final state, with the `cap_add` lines from the post merged into the `pihole` service. |
| [dnscrypt-proxy.toml.snippet](dnscrypt-proxy.toml.snippet) | `/mnt/storage/docker/dns/dnscrypt-proxy/config/dnscrypt-proxy.toml` | Only the lines to change in the upstream example config, not a full file. |

## Prerequisites
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.

## Configure
1. Download the example dnscrypt-proxy config and apply the snippet:
   ```
   mkdir -p /mnt/storage/docker/dns/dnscrypt-proxy/config
   cd /mnt/storage/docker/dns/dnscrypt-proxy/config
   wget https://raw.githubusercontent.com/DNSCrypt/dnscrypt-proxy/refs/heads/master/dnscrypt-proxy/example-dnscrypt-proxy.toml -O dnscrypt-proxy.toml
   ```
   Set the values from `dnscrypt-proxy.toml.snippet`. If the container refuses to start because of a key the image doesn't know yet (the example config comes from `master`), comment it out; in May 2025 that was `http3_probe` and the `[monitoring_ui]` section.
2. Find your LAN interface and subnet (`ifconfig`), then create the macvlan network. Adjust the subnet, gateway and parent interface to match your LAN:
   ```
   docker network create -d macvlan --subnet=192.168.22.0/24 --gateway=192.168.22.1 -o parent=eth0 priv_lan
   ```
3. In `docker-compose.yml`, pick a Pi-hole LAN IP outside your router's DHCP range (the example uses `192.168.22.252`) and set your `TZ`.
4. In Portainer, create a stack named `dns` with this compose file and deploy it (or run `docker compose up -d` from a directory holding the file). You can test dnscrypt-proxy with `dig @172.30.1.4 google.com +short`. Check Pi-hole's upstream with `docker exec pihole pihole-FTL --config dns.upstreams`: it must print `[ 172.30.1.4#53 ]`. Pi-hole v6 ignores the old `DNS1`/`DNS2` variables and falls back to Google's `8.8.8.8` without `FTLCONF_dns_upstreams`.
5. Set the admin password from the Pi-hole container's console (Portainer exec console, `pihole setpassword`), then log in at `http://192.168.22.252/admin`. v6 dropped `WEBPASSWORD`; `FTLCONF_webserver_api_password` works but leaves the password in plain text in the compose file.
6. In the Pi-hole UI, go to **Settings > All settings > dns.blocking.mode** and change it from `NULL` to `NX` (NXDOMAIN mode) or `NODATA`. From the CLI: `docker exec pihole pihole-FTL --config dns.blocking.mode NX`. With `NULL`, blocked domains resolve to `0.0.0.0`, which the Pi treats as itself, so its own services end up connecting to your reverse proxy.
7. Test from another machine with `dig @192.168.22.252 <domain>`, then set Pi-hole's LAN IP as the primary DNS server in your router's DHCP settings (the post uses Quad9 as secondary).
8. Let the Pi itself use Pi-hole. With macvlan, the host can't reach its container's LAN address, so use `172.30.1.3`: add `dns=none` to `[main]` in `/etc/NetworkManager/NetworkManager.conf`, `sudo systemctl reload NetworkManager`, then replace `/etc/resolv.conf` with `nameserver 172.30.1.3` and `nameserver 9.9.9.9` (fallback while Pi-hole is down).

Note: dnscrypt-proxy listens on port 53 inside the container, not a custom port. Docker's `dns:` option takes an IP only (always port 53). Most later containers point `dns:` at Pi-hole (`172.30.1.3`), but any container that uses dnscrypt-proxy directly (`dns: 172.30.1.4`) needs it on 53, as Synapse does in [Part 14](../part-14-matrix-synapse/). The port is never published to the host, so it doesn't clash with Pi-hole. An earlier version of the post used `5053`; Part 14 shows how to switch.

## Changed by later parts
- [Part 17](../part-17-dns-anywhere-doh-dot/): the whole DNS stack is replaced by a newer compose file that adds dnsdist for DoH/DoT. **If you follow the series to the end, deploy Part 17's compose file instead of this one.** Both use the same container names, so run only one of them.

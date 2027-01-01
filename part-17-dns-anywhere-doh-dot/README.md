# Part 17 — DNS anywhere: DoH and DoT with dnsdist in front of Pi-hole

![Your private DNS shouldn't stay at home when you leave.](hero.webp)

> Blog post: [Part 17 — How I Run My Entire Digital Life on a Raspberry Pi: Your Privacy-Preserving DNS Leaves Home Too — DoH, DoT, and a Pi-hole You Can Actually Take With You](https://cslev.vip/blog/raspberry-pi-self-hosting-part-17/)

## What this sets up
Makes the Part 3 Pi-hole + DNSCrypt-Proxy resolver usable from anywhere over encrypted DNS, without opening port 53. NGINX (from Part 16) terminates TLS with the wildcard cert: DoH on `https://dns.yourdomain.tld/dns-query` (port 443) and DoT on port 853 via the `stream` module. Both are passed to a new `dnsdist` container, which forwards to Pi-hole and attaches the client IP as a `/32` EDNS Client Subnet, so Pi-hole logs each remote DoH client individually (DoT clients all show up as NGINX, `172.30.1.251`); Pi-hole then strips ECS (and MAC) before queries go upstream.

## Files
| File | Goes to (on the Pi) | Notes |
|------|---------------------|-------|
| [docker-compose.yml](docker-compose.yml) | `dns` stack in Portainer | Full stack: dnscrypt-proxy, Pi-hole, dnsdist (`172.30.1.5`) |
| [dnsdist/dnsdist.conf](dnsdist/dnsdist.conf) | `/mnt/storage/docker/dns/dnsdist/dnsdist.conf` | DoH on `:8053` (nghttp2, cleartext HTTP/2, reached by nginx via `grpc_pass`), plain DNS on `:5300`, ECS `/32` |
| [pihole/dnsmasq/99-strip-ecs.conf](pihole/dnsmasq/99-strip-ecs.conf) | `/mnt/storage/docker/dns/pihole/dnsmasq/99-strip-ecs.conf` | `strip-subnet`, `strip-mac` |
| [nginx/conf.d/pihole.conf](nginx/conf.d/pihole.conf) | `/mnt/storage/docker/nginx/config/nginx/conf.d/pihole.conf` | Pi-hole UI/API (`pihole.yourdomain.tld`) and DoH (`dns.yourdomain.tld`). Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too). |
| [nginx/stream.d/dot.conf](nginx/stream.d/dot.conf) | `/mnt/storage/docker/nginx/config/nginx/stream.d/dot.conf` | DoT listener on 853 -> `172.30.1.5:5300` |

## Prerequisites
- [Part 3](../part-03-pihole-dnscrypt/): the `dns` stack, `dnscrypt-proxy` config, and the external `priv_lan` macvlan network (Pi-hole keeps `192.168.22.252` on the LAN).
- [Part 16](../part-16-nginx-remote-access/): the NGINX container, `ssl.conf`/`proxy.conf`, the wildcard Let's Encrypt cert, the ipset blocklists, and Namecheap DNS.
- [Part 2](../part-02-docker-portainer/): the external `pi_docker_network`.

## Configure
1. Replace `yourdomain.tld` in all files. The Pi-hole password is not in the compose file; set it with `sudo docker exec -it pihole pihole setpassword`. In `dot.conf`, the cert path must match the Let's Encrypt directory mounted in the Part 16 compose.
2. Copy `dnsdist.conf` and `99-strip-ecs.conf` to the paths above.
3. Apply the NGINX changes listed under "Changes to earlier parts" below, copy `pihole.conf` into `conf.d/` and `dot.conf` into a new `stream.d/` directory, then recreate the NGINX container (`cd /mnt/storage/docker/nginx && sudo docker compose up -d`).
4. Forward TCP 853 on your router to the Pi, like 80 and 443 in Part 16. No firewall rule is needed on the Pi: Docker publishes the port, and Part 16's blocklist rules in `DOCKER-USER` already cover it.
5. Add Namecheap `CNAME` records for `pihole` and `dns`, like in Part 16.
6. Update and redeploy the `dns` stack in Portainer with this `docker-compose.yml`.
7. Test (commands in the post): `dig @172.30.1.3` (internal), `curl --http2-prior-knowledge` against `http://172.30.1.5:8053/dns-query` (dnsdist directly), `dig +https=/dns-query @dns.yourdomain.tld` (DoH), `dig +tls @dns.yourdomain.tld` (DoT), `openssl s_client -connect dns.yourdomain.tld:853`. To check ECS, turn on `docker exec pihole pihole-FTL --config debug.edns0 true` for a moment; `docker exec pihole tail -n 200 /var/log/pihole/FTL.log | grep -i 'client subnet'` then shows `CLIENT SUBNET: x.x.x.x/32 - OK`.
8. Clients: browsers use `https://dns.yourdomain.tld/dns-query` as a custom secure DNS provider; Android Private DNS uses just `dns.yourdomain.tld` (DoT). For captive portals on Android, use RethinkDNS and bypass `captive.apple.com`, `connectivitycheck.gstatic.com`, `connectivitycheck.android.com`, `detectportal.firefox.com`, `www.msftconnecttest.com`, `nmcheck.gnome.org`.

### Variant: still on Cloudflare Tunnel (Part 4)
The post's appendix keeps the same `dnsdist.conf` and only adjusts the DoH listener. cloudflared speaks HTTP/1.1 to its origin, hence h2o:

```lua
addDOHLocal("0.0.0.0:8053", nil, nil, "/dns-query", {
    reusePort               = true,
    library                 = "h2o",
    exactPathMatching       = true,
    trustForwardedForHeader = true,
    customResponseHeaders   = {
        ["Server"] = "dnsdist",
    },
})
```

h2o only exists in the `powerdns/dnsdist-19` image, which is end-of-life (no security updates since 21 July 2026); 2.0 images ship without it and 2.1 removed it. On dnsdist 2.x, either put an nginx between cloudflared and dnsdist and reuse the `grpc_pass` location from `pihole.conf`, or use cloudflared's `http2Origin` (needs an HTTPS origin, so a cert on the dnsdist DoH listener). Neither is tested behind a tunnel.

## Changes to earlier parts
**[Part 3](../part-03-pihole-dnscrypt/) `docker-compose.yml`** is replaced by the one in this directory. Differences for Pi-hole: environment adds `FTLCONF_webserver_domain`, `FTLCONF_webserver_port: "80"`, `FTLCONF_dns_EDNS0ECS: "true"`, `FTLCONF_misc_etc_dnsmasq_d: "true"`; `cap_add` is `NET_ADMIN` + `SYS_NICE`; container `dns:` is `9.9.9.9`/`1.1.1.1` (not itself); the `/etc/localtime` mount is dropped. A new `dnsdist` service is added. dnscrypt-proxy is unchanged.

**[Part 16](../part-16-nginx-remote-access/)**: already merged there, each line marked `# Part 17`:
- `config/nginx/nginx.conf`: the `dns_limit` zone inside `http {}` and the `stream { ... }` block for DoT.
- `docker-compose.yml`: port `853:853`, plus the `stream.d/` mount. Without the mount, the `include` matches nothing and port 853 stays closed. Copy [`nginx/stream.d/dot.conf`](nginx/stream.d/dot.conf) into `/mnt/storage/docker/nginx/config/nginx/stream.d/`.

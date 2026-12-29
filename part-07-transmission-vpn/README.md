# Part 7 — Transmission behind a VPN, shared over NFS

![Parcels travel through the tunnel, and if the tunnel closes, nothing leaves the house.](hero.webp)

> Blog post: [Part 7 — How I Run My Entire Digital Life on a Raspberry Pi: Seamless Torrenting via Running Transmission Securely Behind a VPN](https://cslev.vip/blog/raspberry-pi-self-hosting-part-7/)

## What this sets up
Transmission running inside the `haugene/transmission-openvpn` container, which only lets Transmission run while the OpenVPN tunnel is up. The example uses a custom OpenVPN provider (KeepSolid config files). Downloads land on the encrypted storage and are shared to the LAN over NFS, with UID/GID 1000 on both sides so files can be deleted from other devices.

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack named `torrent` | Needs the env vars listed below |
| [`host/etc/exports.snippet`](host/etc/exports.snippet) | Append to `/etc/exports` | Adjust the subnet to your LAN |
| [`nginx/conf.d/transmission.conf`](nginx/conf.d/transmission.conf) | Part 16's `conf.d` directory | Only if you use NGINX; replace `bt.yourdomain.tld` with your own hostname. Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too), and needs the `transmission` rate-limit zone (see below). |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): encrypted storage mounted at `/mnt/storage`.
- [Part 2](../part-02-docker-portainer/): Docker, Portainer and the external `pi_docker_network`.
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare tunnel for remote access.
- Optional: [Part 16](../part-16-nginx-remote-access/) for NGINX remote access.

## Configure
1. Put your VPN provider's OpenVPN config files under `/mnt/storage/docker/torrent/` (the post uses `/mnt/storage/docker/torrent/keepsolid_openvpn_config/`), and set `OPENVPN_CONFIG` to match (the post uses `keepsolid_openvpn_config/fr_openvpn`). If your provider is built into the image, set `OPENVPN_PROVIDER` accordingly instead of `custom`.
2. Set `LOCAL_NETWORK` to your LAN subnet (example: `192.168.22.0/24`).
3. Define the env vars: `VPN_USERNAME`, `VPN_PASSWORD` (VPN credentials), `USERNAME`, `PASSWORD` (Transmission RPC login).
4. Transmission's settings and torrent list are kept in `/mnt/storage/docker/torrent/config`. The container also writes the VPN and Transmission passwords there in plain text, so don't share that directory.
5. Deploy: `docker compose up -d` (or deploy the stack in Portainer) and check the logs.
6. Remote access: add a published application route in the Cloudflare tunnel (tunnel → **Routes** → **Add route**) for `http://172.30.1.9:9091` with path `/transmission` (not `*`), or use the NGINX server block.
7. Verify the VPN: `curl ipecho.net/plain` on the Pi and `docker exec torrent curl -s ipecho.net/plain` must print different addresses. To test Transmission itself, compare the first with the tracker IP shown for the test torrent from whatismyip.net's torrent IP checker.
8. NFS share on the Pi:
   ```console
   # apt install nfs-common nfs-kernel-server
   # systemctl enable --now nfs-server
   # systemctl enable --now rpcbind
   ```
   Append `host/etc/exports.snippet` to `/etc/exports`, then run `exportfs -a -v` and `systemctl restart nfs-server`.
9. Mount from a LAN client, e.g. `nfs://192.168.22.70:/mnt/storage/data` (use your Pi's IP).

Inside the container, download paths are relative to `/data`: `/mnt/storage/data/Linux_distros` on the Pi is `/data/Linux_distros` in Transmission.

## Changes to earlier parts
_Already merged into the earlier part's files, marked with a `# Part 7` comment._
[Part 16](../part-16-nginx-remote-access/) `nginx.conf`: add one zone inside `http {}`:
```nginx
limit_req_zone $binary_remote_addr zone=transmission:10m rate=10r/s;
```

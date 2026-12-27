# Part 20/A — Music library layout, and MeTube behind mTLS (appendix)

![When the algorithm doesn't have your playlist, you build the algorithm.](hero.webp)

> Blog post: [Part 20/A — How I Run My Entire Digital Life on a Raspberry Pi: Self-Hosted Spotify on a Raspberry Pi: Finding Music](https://cslev.vip/blog/raspberry-pi-self-hosting-part-20/)

## What this sets up
Part 20/A is mostly about where to get music you're legally allowed to keep, such as Bandcamp, Free Music Archive, Jamendo and netlabels. You download those in a browser, so there's no software for that step. This part creates the `/mnt/storage/music` directory tree that Parts 20/B (Beets) and 20/C (Navidrome) share, plus a per-release license paper trail.

The appendix covers MeTube, a yt-dlp web UI, published behind nginx with a required client certificate (mTLS). **Read the post's legal section before using it.** Downloading from YouTube breaks its Terms of Service whether or not you pay for Premium, and copyright and anti-circumvention law may also apply. The appendix is a technical demonstration, not a recommendation.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`licenses/TEMPLATE.txt`](licenses/TEMPLATE.txt) | `/mnt/storage/music/licenses/` | Template for the one text file per release that records where it came from and under what license. |
| [`docker-compose.yml`](docker-compose.yml) | the `music` stack from Parts 20/B and 20/C, or a stack of its own | Appendix only. Downloads go to `/mnt/storage/music/temp/ytm`. Filenames are `Artist - Track` when YouTube knows the artist, otherwise the video title; never the uploader. |
| [`nginx/conf.d/metube.conf`](nginx/conf.d/metube.conf) | nginx `conf.d/metube.conf` (Part 16: `/mnt/storage/docker/nginx/config/nginx/conf.d/`) | Appendix only. Enforces `ssl_verify_client on`. |
| [`nginx/nginx.conf.snippet`](nginx/nginx.conf.snippet) | inside `http {}` of the shared `nginx.conf` from Part 16 | The `metube` rate-limit zone. |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): encrypted storage mounted at `/mnt/storage`.
- [Part 2](../part-02-docker-portainer/): Docker and the external `pi_docker_network`.
- For the MeTube appendix:
  - [Part 16](../part-16-nginx-remote-access/): nginx with `ssl.conf`, `proxy.conf` and mTLS trust anchors.
  - [Part 19](../part-19-wildcard-certs-acme-dns/): the wildcard certificate.
  - Client certificates issued with [CertWiz-mTLS](https://github.com/cslev/CertWiz-mTLS), covered in the [mTLS post](https://cslev.vip/blog/mtls-vip-club-network-security/).

## Configure
1. Create the shared music tree. All three parts use it:
   ```console
   mkdir -p /mnt/storage/music/library/beets
   mkdir -p /mnt/storage/music/temp/inbox
   mkdir -p /mnt/storage/music/temp/existing
   mkdir -p /mnt/storage/music/config/{beets,navidrome}
   mkdir -p /mnt/storage/music/licenses
   chown -R 1000:1000 /mnt/storage/music
   ```
   Navidrome only ever scans `library/`, so half-tagged files in `temp/` stay invisible to it.
2. Download music into `temp/inbox/` and add a license file for each release (copy `licenses/TEMPLATE.txt`).

MeTube (appendix):

3. Run `docker compose up -d` from the MeTube stack dir, or see Part 20/C's README to run it inside the `music` project. Downloads land in `/mnt/storage/music/temp/ytm`, outside the inbox; review them, then move them to `temp/inbox/singles/` for Beets ([Part 20/B](../part-20b-beets/)). Keep `YTDL_OPTIONS` single-quoted, and don't add `user:`, because MeTube drops to `UID`/`GID` itself through `gosu`. To check what the container actually received, run `docker exec metube printenv YTDL_OPTIONS`. The options only apply to new downloads.
4. Add the line from `nginx/nginx.conf.snippet` to the `http {}` block of `nginx.conf`.
5. Copy `nginx/conf.d/metube.conf` into `conf.d`, replace `metube.yourdomain.tld`, and run `nginx -t` before you reload.
   - The vhost includes `bot-defense.inc` and `bot-defense-php.inc`, the scanner filter from Part 16's "Bot defense" section. Copy both from [Part 16's `conf.d`](../part-16-nginx-remote-access/config/nginx/conf.d/), and make sure your `nginx.conf` has the two bot-defense `map` blocks from [Part 16's `nginx.conf`](../part-16-nginx-remote-access/config/nginx/nginx.conf), or remove the include lines.
   - Don't add `proxy_read_timeout` here. It's already set in `proxy.conf`, and a second copy is a hard error.
6. Install a client certificate on each device. Android rejects `.p12` files made with OpenSSL 3 defaults, so re-export with the legacy cipher:
   `openssl pkcs12 -export -legacy -in client.crt -inkey client.key -certfile ca.crt -out client.p12 -passout pass:something-simple`
7. Don't delete MeTube's mounted download folder (`temp/ytm`) while the container runs. Empty it instead. If you've already deleted it, recreate it owned by 1000:1000 and run `docker restart metube`.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
[Part 16](../part-16-nginx-remote-access/) `nginx.conf`: add one rate-limit zone inside `http {}`, next to `mylimit`:
```nginx
limit_req_zone $binary_remote_addr zone=metube:10m rate=10r/s;
```

# Part 20/C — Streaming the library with Navidrome

![The stagehand never touches the music. He just opens the curtain.](hero.webp)

> Blog post: [Part 20/C — How I Run My Entire Digital Life on a Raspberry Pi: Self-Hosted Spotify on a Raspberry Pi: Serving It All with Navidrome](https://cslev.vip/blog/raspberry-pi-self-hosting-part-20c/)

## What this sets up
[Navidrome](https://www.navidrome.org) mounts the Beets library read-only and serves it over the Subsonic API to phone, desktop and Android Auto clients. It sits behind nginx at `music.yourdomain.tld` and has no published port. Its own database holds users, playlists, stars and play counts, so it's the one piece that needs backups. Nightly backups are switched on in the compose file.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | the `music` stack dir from Part 20/B (replaces its compose file) | The whole `music` stack: Beets from Part 20/B plus Navidrome. Navidrome runs as `user: "1000:1000"`, static IP 172.30.1.50, port 4533. |
| [`nginx/conf.d/music.conf`](nginx/conf.d/music.conf) | nginx `conf.d/music.conf` (Part 16: `/mnt/storage/docker/nginx/config/nginx/conf.d/`) | Limits concurrent connections in general and the request rate only on `/share/`. |
| [`nginx/nginx.conf.snippet`](nginx/nginx.conf.snippet) | inside `http {}` of the shared `nginx.conf` from Part 16 | The `navidrome_conn` and `navidrome_share` zones. |
| [`playlists/recently-added.nsp`](playlists/recently-added.nsp) | `/mnt/storage/music/library/beets/playlists/` | Optional smart playlist with the 50 newest songs. |

## Prerequisites
- [Part 20/A](../part-20a-metube/): the `/mnt/storage/music` tree.
- [Part 20/B](../part-20b-beets/): a library in `/mnt/storage/music/library/beets`.
- [Part 2](../part-02-docker-portainer/): Docker and the external `pi_docker_network`.
- [Part 16](../part-16-nginx-remote-access/): nginx with the shared `ssl.conf` and `proxy.conf`.
- [Part 19](../part-19-wildcard-certs-acme-dns/): the wildcard certificate.
- Optional: client certificates, covered in the [mTLS post](https://cslev.vip/blog/mtls-vip-club-network-security/).

## Configure
1. Create the data folder before the first start, so that Docker (or Portainer) doesn't create it as root:
   ```console
   mkdir -p /mnt/storage/music/config/navidrome
   chown -R pi:pi /mnt/storage/music/config/navidrome
   ```
   - `pi` stands for UID/GID 1000. Check yours with `id` and change `user:` to match if needed.
   - If the log says `unable to open database file`, the folder ownership is wrong.
2. Make sure Navidrome can read every file: `find /mnt/storage/music/library -type f ! -perm -o=r | head` (and `-type d ! -perm -o=rx`) should print nothing. If it does, run `chmod -R a+rX /mnt/storage/music/library`.
3. Run `docker compose up -d` from the `music` stack dir, then `docker logs --tail 50 navidrome`. Beets keeps running; Compose only creates Navidrome.
   - To run the MeTube appendix (Part 20/A) in the same project as well, as the author does, merge the files instead of copying them:
     ```console
     docker compose -p music \
       -f ../part-20a-metube/docker-compose.yml \
       -f docker-compose.yml up -d
     ```
4. Before you publish the vhost, create the admin account, then an ordinary account for listening:
   ```console
   docker exec -it navidrome navidrome user create --username admin --admin
   docker exec -it navidrome navidrome user create --username yourname
   docker exec navidrome navidrome user list
   ```
5. Add the two lines from `nginx/nginx.conf.snippet` to the `http {}` block of `nginx.conf`. Copy `nginx/conf.d/music.conf` into `conf.d` and replace `music.yourdomain.tld`.
   - The vhost includes `bot-defense.inc` and `bot-defense-php.inc`, the scanner filter from Part 16's "Bot defense" section. Copy both from [Part 16's `conf.d`](../part-16-nginx-remote-access/config/nginx/conf.d/), and make sure your `nginx.conf` has the two bot-defense `map` blocks from [Part 16's `nginx.conf`](../part-16-nginx-remote-access/config/nginx/nginx.conf), or remove the include lines.
   - Then run `docker exec nginx nginx -t && docker exec nginx nginx -s reload`.
6. Test with `curl -s "https://music.yourdomain.tld/rest/ping?v=1.16.1&c=check&f=json"`. A `"status":"failed"` reply with `missing parameter: 'u'` means the whole path works. Then sign in to the web UI or a Subsonic client (the post uses nori, and JellyBox as the store-installable fallback) with the ordinary account.
7. Copy `/mnt/storage/music/config/navidrome/backup` off the Pi from time to time. To make a backup on demand: `docker exec navidrome navidrome backup create`.
8. Optional: a playlist with the 50 newest songs. Copy `playlists/recently-added.nsp` to `/mnt/storage/music/library/beets/playlists/` and run `docker exec navidrome navidrome scan`.
   - It stays empty until its owner opens it, and the scan makes the first admin the owner. Sign in to the web UI as the admin and set the playlist's owner to the account you listen with.
   - Later edits to the file only change the rules. Change the name, comment, owner and visibility in the web UI.

Optional settings the post mentions (not in the compose file):
- `ND_COVERARTPRIORITY: "embedded, cover.*, folder.*, front.*, external"`, if you kept `cover.jpg` files and want embedded art to win. Run `navidrome artwork reprocess --all` afterwards.
- `ND_ENABLEEXTERNALSERVICES: "false"`, which turns off every external lookup at the cost of artist photos and biographies.
- `ND_LASTFM_APIKEY` and `ND_LASTFM_SECRET`, to use Last.fm as a metadata source. Since 1 December 2026 the key's owner needs a paid Last.fm Pro subscription for that.
- `ssl_verify_client on;` in the vhost, to require client certificates. The post hasn't tested this with Subsonic apps.

## Changes to earlier parts
_Already merged into the earlier part's files, each marked with a `# Part N` comment (where the change is optional, it is left commented out). The snippets below show what the post asks for._
[Part 16](../part-16-nginx-remote-access/) `nginx.conf`: add two zones inside `http {}`:
```nginx
limit_conn_zone $binary_remote_addr zone=navidrome_conn:10m;
limit_req_zone  $binary_remote_addr zone=navidrome_share:10m rate=5r/s;
```

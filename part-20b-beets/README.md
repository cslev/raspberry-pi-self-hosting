# Part 20/B — Tagging the music library with Beets

![Every record gets a proper label before it reaches the shelf.](hero.webp)

> Blog post: [Part 20/B — How I Run My Entire Digital Life on a Raspberry Pi: Self-Hosted Spotify on a Raspberry Pi: Tagging Music](https://cslev.vip/blog/raspberry-pi-self-hosting-part-20b/)

## What this sets up
[Beets](https://beets.io), in the LinuxServer container, takes the music in `temp/inbox/` and `temp/existing/` and files a correctly tagged copy into `library/beets/`. It matches against MusicBrainz, falls back to AcoustID fingerprints, fetches and embeds cover art, and adds ReplayGain tags. Albums also get their genres from MusicBrainz; singles don't. Navidrome (Part 20/C) is read-only, so all tag fixing has to happen here, before Navidrome ever scans a file.

## Files
| File | Goes to (on the Pi) | Notes |
| --- | --- | --- |
| [`docker-compose.yml`](docker-compose.yml) | the stack dir of a stack called `music` (the post doesn't name a folder) | Starts the `music` stack, which Navidrome joins in Part 20/C. Mounts `/mnt/storage/music` as `/data`. Static IP 172.30.1.52. |
| [`config.yaml`](config.yaml) | `/mnt/storage/music/config/beets/config.yaml` | Day-one config: `copy: yes`, `move: no`. |
| [`host/crontab.snippet`](host/crontab.snippet) | host crontab | Optional and partly untested. The post recommends importing by hand. |

## Prerequisites
- [Part 20/A](../part-20a-metube/): the `/mnt/storage/music` directory tree, owned by 1000:1000.
- [Part 2](../part-02-docker-portainer/): Docker and the external `pi_docker_network`.

## Configure
1. Split the inbox: `mkdir -p /mnt/storage/music/temp/inbox/{albums,singles}`. Albums go in their own subfolders under `albums/`, and loose tracks go in `singles/`.
2. Copy `config.yaml` to `/mnt/storage/music/config/beets/config.yaml`.
   - Keep `musicbrainz` on the `plugins:` line. Since Beets 2.4 it's a separate plugin, and without it nothing matches.
   - There's no `lastgenre` on purpose. Since 1 December 2026 Last.fm requires a Pro subscription from the API key's owner, so lookups with Beets' bundled key fail ([beets #7195](https://github.com/beetbox/beets/issues/7195)).
   - Keep `web` too, because the LinuxServer image always starts `beet web`. It binds to 127.0.0.1 inside the container only.
3. Run `docker compose up -d` from the stack dir, then `docker exec beets beet version`. The plugin list should include `musicbrainz`.
4. Import by hand, in album mode or singleton mode:
   ```console
   docker exec -it beets beet import /data/temp/inbox/albums
   docker exec -it beets beet import -s /data/temp/inbox/singles
   ```
   - To preview tags before importing: `docker exec beets sh -c 'beet info -i "artist,title,album,genres,year" /data/temp/inbox/singles/*'`.
   - For sources that are already tagged cleanly, `-A` skips matching.
   - After an as-is (`-A`) import, run `beet write <query>`, because only applied matches write tags into the files.
5. Fix genres in `genres`, the multi-value field that reaches the file, not in the legacy `genre`. Spell drum and bass as `drum and bass`. To audit spellings: `docker exec beets beet list -f '$genres' | sort -f | uniq -c | sort -rn`.
6. Fill in genre and year for singles by hand, because a matched single gets neither from MusicBrainz:
   ```console
   docker exec beets beet list -f '$id | $artist | $title | $genres' singleton:true year:0
   docker exec beets beet list -f '$id | $artist | $title | $year' singleton:true genres::'^$'
   docker exec -it beets beet modify id:123 year=2011 genres="drum and bass"
   ```
   Don't import singles as albums to get a year. They'd carry a MusicBrainz album ID, which splits Part 20/C's one "Singles" album per artist.
7. Optional: install `host/crontab.snippet` for unattended imports every 15 minutes. It uses `--quiet-fallback skip`, so files Beets isn't sure about wait in `/config/import.log` instead of being filed with their old tags.

The post's command glossary covers modify, edit, remove, fetchart/embedart, write and the other commands.

### Later, once you trust the workflow
- Stop keeping two copies of every file by changing `import:` in `config.yaml`:
  ```yaml
  import:
    copy: no
    move: yes
  ```
  Then run `docker restart beets` and confirm with `docker exec beets beet config | grep -A 6 "^import:"`.
  - Keep a backup of anything you paid for.
  - Add `-c` to imports of irreplaceable material.
- If ReplayGain analysis loads the Pi too much, add `auto: no` (then run `beet replaygain` in batches) or `threads: 1` under `replaygain:`. You can also remove `replaygain` from `plugins:` if no player uses the tags.

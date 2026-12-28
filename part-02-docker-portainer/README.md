# Part 2 — Docker and Portainer

![Every service in its own box, and one crane to move them all.](hero.webp)

> Blog post: [Part 2 — How I Run My Entire Digital Life on a Raspberry Pi: Docker and Portainer](https://cslev.vip/blog/raspberry-pi-self-hosting-part-2/)

## What this sets up
Docker Engine with the compose plugin, cgroup memory accounting enabled so container memory limits actually work, and Docker's data root moved onto the encrypted SSD. It also creates `pi_docker_network` (`172.30.1.0/24`), the external network every later part uses for fixed container IPs, and runs Portainer on it at `172.30.1.250`.

## Files
| File | Goes to (on the Pi) | Notes |
|------|---------------------|-------|
| [docker-compose.yml](docker-compose.yml) | `/mnt/storage/docker/portainer/docker-compose.yml` | Portainer LTS (`portainer/portainer-ce:lts`). Data lives in `/mnt/storage/docker/portainer/portainer_data`. |
| [host/etc/docker/daemon.json](host/etc/docker/daemon.json) | `/etc/docker/daemon.json` | Moves Docker's data root to the SSD, and gives containers fixed DNS resolvers so they don't depend on Pi-hole (Part 3) once the Pi itself uses it. |
| [host/boot/firmware/cmdline.txt.snippet](host/boot/firmware/cmdline.txt.snippet) | `/boot/firmware/cmdline.txt` | Append to the existing single line. No header comment on purpose: `cmdline.txt` has no comment syntax. |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): the encrypted SSD mounted at `/mnt/storage`.

## Configure
1. Install Docker from Docker's Debian repository (`ca-certificates curl gnupg`, the key in `/etc/apt/keyrings/docker.asc`, `/etc/apt/sources.list.d/docker.list`), then `apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin` and `systemctl enable --now docker`. Test with `docker run hello-world`.
2. Optional, as in the post: add `/usr/libexec/docker/cli-plugins` to root's `PATH` in `/root/.bashrc` so `docker-compose` (hyphen) works; use single quotes so `$PATH` stays literal. `docker compose` (space) works without it.
3. Append `cgroup_enable=memory cgroup_memory=1` to the single line in `/boot/firmware/cmdline.txt`. Do not add a newline, or the Pi will not boot. Reboot, and check that `docker info 2>&1 | grep -i warning` prints nothing.
4. Create the shared network:
   `docker network create --subnet=172.30.1.0/24 pi_docker_network`
5. Create the container storage directory: `mkdir /mnt/storage/docker` and `chown -R pi:pi /mnt/storage/docker`.
6. Move Docker's data root: `systemctl stop docker`, `mkdir /mnt/storage/docker/docker-data`, `rsync -aP /var/lib/docker/ /mnt/storage/docker/docker-data/`, copy `daemon.json` to `/etc/docker/`, then `systemctl start docker`. Containers run fine with `/mnt/storage` mounted `noexec` (Part 1); only files executed through bind mounts from it are blocked.
7. Create `/mnt/storage/docker/portainer/` and put `docker-compose.yml` in it. Run `docker compose up -d` from that directory.
8. Open `http://<pi-ip>:9000`, create the admin user, then click **Get Started** to use the local environment (already connected through the Docker socket).

The Portainer stack shows as "limited" in the Portainer UI because it was created from the CLI. That is expected.

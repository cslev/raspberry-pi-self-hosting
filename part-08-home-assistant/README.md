# Part 8 — Home Assistant and a motion-aware kiosk display

![A house that talks to itself, and nobody else.](hero.webp)

> Blog post: [Part 8 — How I Run My Entire Digital Life on a Raspberry Pi: Make it to Become the Brain of our Smart Home](https://cslev.vip/blog/raspberry-pi-self-hosting-part-8/)

## What this sets up
Home Assistant in a container with host networking and a Zigbee USB stick passed through, reachable via the Cloudflare tunnel or NGINX. On the Pi's own screen, Xfce autologs in and Chromium opens the dashboard in kiosk mode, with its profile and cache on the SSD. A small host script lets Home Assistant switch the screen off and on based on a motion sensor.

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack named `homeassistant` | Includes the `named_pipe` volume added later in the post |
| [`config/configuration.yaml.snippet`](config/configuration.yaml.snippet) | Append to `/mnt/storage/docker/homeassistant/config/configuration.yaml` | Trusted-network autologin + `shell_command`s |
| [`control_host/read_named_pipe.sh`](control_host/read_named_pipe.sh) | `/mnt/storage/docker/homeassistant/control_host/read_named_pipe.sh` | Reads the pipe file, runs `xset` |
| [`host/crontab.snippet`](host/crontab.snippet) | The `pi` user's crontab | Starts the listener at boot |
| [`host/etc/lightdm/lightdm.conf.snippet`](host/etc/lightdm/lightdm.conf.snippet) | `/etc/lightdm/lightdm.conf`, under `[Seat:*]` | Xfce autologin |
| [`host/autostart.desktop`](host/autostart.desktop) | `/home/pi/.config/autostart/autostart.desktop` | Runs `autostart.sh` after login |
| [`host/autostart.sh`](host/autostart.sh) | `/home/pi/autostart.sh` | Chromium kiosk; make it executable |
| [`nginx/conf.d/homeassistant.conf`](nginx/conf.d/homeassistant.conf) | Part 16's `conf.d` directory | Only if you use NGINX; replace `ha.yourdomain.tld` with your own hostname. Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too). |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): encrypted storage at `/mnt/storage` (also holds the Chromium profile/cache).
- [Part 2](../part-02-docker-portainer/): Docker and Portainer. The `pi_docker_network` bridge IP 172.30.1.1 is how the tunnel and NGINX reach Home Assistant.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at 172.30.1.3.
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare tunnel.
- Optional: [Part 16](../part-16-nginx-remote-access/) for NGINX (its container IP 172.30.1.251 is in the trusted networks).
- A Zigbee USB stick (the post uses a Sonoff Zigbee 3.0 USB at `/dev/ttyUSB0`).

## Configure
1. Create `/mnt/storage/docker/homeassistant/config` (or copy an existing Home Assistant config there) and `/mnt/storage/docker/homeassistant/control_host`.
2. Create the pipe file before the first start: `touch /mnt/storage/docker/homeassistant/control_host/named_pipe` (Docker would otherwise create a directory at that path).
3. Adjust the Zigbee device path in `devices:` if yours differs, then `docker compose up -d` (or deploy the stack in Portainer).
4. Remote access: Cloudflare tunnel public hostname pointing to `http://172.30.1.1:8123`, or the NGINX server block.
5. In Home Assistant, create a user `pi` and copy its ID from `/config/users`. Append `config/configuration.yaml.snippet` to `configuration.yaml`, replacing `YOUR_HASHED_USER_ID` and the example IPs (192.168.22.2 is the Pi's LAN IP). Restart Home Assistant.
6. Kiosk display on the Pi:
   - Switch from Wayland to Xorg in `raspi-config`, remove `openbox`, `lxde-*`, `gnome-*`, and install `xfce4`.
   - Apply the `lightdm.conf` snippet and reboot to confirm autologin into Xfce.
   - Install `host/autostart.desktop` and `host/autostart.sh` to the paths above; `chmod +x ~/autostart.sh`.
7. Screen control:
   - Check `xset -display :0.0 dpms force off` / `on` works.
   - Install `control_host/read_named_pipe.sh` and add `host/crontab.snippet` to the `pi` user's crontab.
   - Reboot, then create automations in Home Assistant that call `shell_command.switch_off_screen` / `switch_on_screen` from your motion sensor.

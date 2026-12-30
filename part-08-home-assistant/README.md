# Part 8 — Home Assistant and a motion-aware kiosk display

![A house that talks to itself, and nobody else.](hero.webp)

> Blog post: [Part 8 — How I Run My Entire Digital Life on a Raspberry Pi: Make It Become the Brain of our Smart Home](https://cslev.vip/blog/raspberry-pi-self-hosting-part-8/)

## What this sets up
Home Assistant in a container with host networking and a Zigbee USB stick passed through, reachable via the Cloudflare tunnel or NGINX. On the Pi's own screen, Xfce autologs in and Chromium opens the dashboard in kiosk mode, with its profile and cache on the SSD. A small host script lets Home Assistant switch the screen off and on based on a motion sensor, and refresh the dashboard after Home Assistant restarts (for example, after [Part 11](../part-11-watchtower/)'s Watchtower updated it).

## Files
| File | Goes to (on the Pi) | Notes |
|---|---|---|
| [`docker-compose.yml`](docker-compose.yml) | Portainer stack named `homeassistant` | Includes the `named_pipe` volume added later in the post |
| [`config/configuration.yaml.snippet`](config/configuration.yaml.snippet) | Append to `/mnt/storage/docker/homeassistant/config/configuration.yaml` | Trusted-network autologin + `shell_command`s |
| [`control_host/read_named_pipe.sh`](control_host/read_named_pipe.sh) | `/mnt/storage/docker/homeassistant/control_host/read_named_pipe.sh` | Reads the named pipe, runs `xset` (screen) and `xdotool` (reload) |
| [`config/automation-reload-dashboard.yaml`](config/automation-reload-dashboard.yaml) | New automation in Home Assistant, **Edit in YAML** | Refreshes the kiosk after every Home Assistant start |
| [`host/crontab.snippet`](host/crontab.snippet) | Append to `/etc/crontab` | Starts the listener at boot, restarts the desktop daily at 05:05 |
| [`host/etc/lightdm/lightdm.conf.snippet`](host/etc/lightdm/lightdm.conf.snippet) | `/etc/lightdm/lightdm.conf`, under `[Seat:*]` | Xfce autologin |
| [`host/autostart.desktop`](host/autostart.desktop) | `/home/pi/.config/autostart/autostart.desktop` | Runs `autostart.sh` after login |
| [`host/autostart.sh`](host/autostart.sh) | `/home/pi/autostart.sh` | Chromium kiosk; make it executable |
| [`nginx/conf.d/homeassistant.conf`](nginx/conf.d/homeassistant.conf) | Part 16's `conf.d` directory | Only if you use NGINX; replace `ha.yourdomain.tld` with your own hostname. Includes Part 16's `bot-defense.inc` and `bot-defense-php.inc` (copy them and the two maps in its `nginx.conf` too). |

## Prerequisites
- [Part 1](../part-01-hardware-encrypted-storage/): encrypted storage at `/mnt/storage` (also holds the Chromium profile/cache).
- [Part 2](../part-02-docker-portainer/): Docker and Portainer. The `pi_docker_network` bridge IP 172.30.1.1 is how the tunnel and NGINX reach Home Assistant.
- [Part 3](../part-03-pihole-dnscrypt/): Pi-hole at 172.30.1.3.
- [Part 4](../part-04-cloudflare-tunnel-ssh/): Cloudflare tunnel.
- Optional: [Part 16](../part-16-nginx-remote-access/) for NGINX (its container IP 172.30.1.251 goes into Home Assistant's trusted proxies).
- A Zigbee USB stick (the post uses a Sonoff Zigbee 3.0 USB at `/dev/ttyUSB0`).

## Configure
1. Create `/mnt/storage/docker/homeassistant/config` (or copy an existing Home Assistant config there) and `/mnt/storage/docker/homeassistant/control_host`.
2. Create the named pipe before the first start: `mkfifo /mnt/storage/docker/homeassistant/control_host/named_pipe`. Docker would otherwise create a directory at that path. Don't use `touch`: with an ordinary file the listener script loops at full speed and fills its error log.
3. Adjust the Zigbee device path in `devices:` if yours differs, then `docker compose up -d` (or deploy the stack in Portainer).
4. Remote access:
   - On your local network, open Home Assistant and go to **Settings → System → Network → HTTP server**. Turn on **Trust X-Forwarded-For** and add your proxy to **Trusted proxies**: `172.30.1.254` (Cloudflare tunnel) and/or `172.30.1.251` (NGINX). Saving restarts Home Assistant; confirm the new settings within 5 minutes or they are rolled back. Without this, proxied requests get `400: Bad Request`.
   - Then add a **Published application** route in the Cloudflare tunnel pointing to `http://172.30.1.1:8123`, or use the NGINX server block.
5. In Home Assistant, create a user `pi` and copy its ID from `/config/users`. Append `config/configuration.yaml.snippet` to `configuration.yaml`, replacing `YOUR_HASHED_USER_ID` and the example IPs (192.168.22.70 is the Pi's LAN IP). Don't add your proxy's IP to `trusted_networks`; Home Assistant refuses autologin from a trusted proxy. Restart Home Assistant.
6. Kiosk display on the Pi:
   - Switch from Wayland to Xorg in `raspi-config`, remove `openbox`, `'lxde-*'`, `'gnome-*'` (quoted, so the shell doesn't expand them), and install `xfce4`.
   - Apply the `lightdm.conf` snippet and reboot to confirm autologin into Xfce.
   - Install `host/autostart.desktop` and `host/autostart.sh` to the paths above; `chmod +x ~/autostart.sh`.
7. Screen control:
   - Check `xset -display :0.0 dpms force off` / `on` works.
   - `sudo apt install xdotool`, and check that `DISPLAY=:0 xdotool key F5` refreshes the dashboard.
   - Install `control_host/read_named_pipe.sh` and append `host/crontab.snippet` to `/etc/crontab`.
   - Reboot, then create automations in Home Assistant that call `shell_command.switch_off_screen` / `switch_on_screen` from your motion sensor.
   - Add `config/automation-reload-dashboard.yaml` as a new automation, then restart Home Assistant to test it: the dashboard should refresh about 10 seconds after it has started.

#!/bin/bash
# Part 8 — Home Assistant kiosk (Chromium in kiosk mode, profile and cache on the SSD)
# Blog post: https://cslev.vip/blog/raspberry-pi-self-hosting-part-8/
# On the Pi: /home/pi/autostart.sh

# Give the network and desktop environment 10 seconds to fully initialize
sleep 10s

/usr/bin/chromium \
  --kiosk \
  --user-data-dir=/mnt/storage/chromium-profile \
  --disk-cache-dir=/mnt/storage/chromium-cache \
  --disk-cache-size=104857600 \
  --memory-model=low \
  --no-first-run \
  --noerrdialogs \
  --disable-restore-session-state \
  --disable-infobars \
  --disable-sync \
  --disable-translate \
  --disable-features=Translate,GlobalMediaControls,IsolatedCodeCache \
  --check-for-update-interval=31536000 \
  http://192.168.22.70:8123

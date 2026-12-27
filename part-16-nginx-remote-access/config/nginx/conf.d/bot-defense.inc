# Part 16 — NGINX bot / vulnerability-scanner defense ("Bot defense" section)
# Blog post: https://cslev.vip/blog/raspberry-pi-self-hosting-part-16/
# On the Pi: /mnt/storage/docker/nginx/config/nginx/conf.d/bot-defense.inc
####################################################################
###   SHARED BOT / VULNERABILITY-SCANNER DEFENSE                 ###
####################################################################
#
# Include INSIDE a server { } block, near the top:
#
#     include /etc/nginx/conf.d/bot-defense.inc;
#
# Deliberately named .inc, not .conf: nginx.conf does
# `include /etc/nginx/conf.d/*.conf`, which loads files at http level, and
# these directives are only valid inside server. The .inc extension keeps
# it out of that glob while still living in the already-mounted conf.d dir.
#
# $bot_probe comes from the map in nginx.conf. `if` + `return` is the one
# form of if() that nginx documents as safe inside a server block.
#
# 444 is nginx's non-standard "close the connection, send nothing" status.
# Preferred over 403/404 here: no response body is generated, no upstream is
# contacted, no filesystem is touched, and scanners get no signal about what
# exists. It still appears as status 444 in the access log, so blocked probes
# are easy to grep for (or to feed into fail2ban).
#
# This file is safe on EVERY vhost, Nextcloud included. The .php rule lives
# separately in bot-defense-php.inc, which Nextcloud must not include.

if ($bot_probe) {
    return 444;
}

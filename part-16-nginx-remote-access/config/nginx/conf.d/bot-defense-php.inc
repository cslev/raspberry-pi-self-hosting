# Part 16 — NGINX bot / vulnerability-scanner defense ("Bot defense" section)
# Blog post: https://cslev.vip/blog/raspberry-pi-self-hosting-part-16/
# On the Pi: /mnt/storage/docker/nginx/config/nginx/conf.d/bot-defense-php.inc
####################################################################
###   BOT DEFENSE — .php REQUESTS                                ###
####################################################################
#
# Include INSIDE a server { } block, alongside bot-defense.inc:
#
#     include /etc/nginx/conf.d/bot-defense.inc;
#     include /etc/nginx/conf.d/bot-defense-php.inc;
#
# Separate from bot-defense.inc because exactly one vhost is an exception.
#
#   DO include on: every vhost that runs no PHP (everything in this series
#                  except Nextcloud)
#   DO NOT include on: nextcloud — it serves /index.php/..., /remote.php/dav,
#                  /public.php, /status.php, /ocs/v1.php, /ocs/v2.php.
#                  Including this there breaks Nextcloud completely.
#
# $bot_probe_php is defined by the map in nginx.conf.

if ($bot_probe_php) {
    return 444;
}

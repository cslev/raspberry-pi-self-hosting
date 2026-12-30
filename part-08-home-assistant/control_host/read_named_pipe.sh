#!/bin/bash
# Part 8 — Home Assistant (host-side listener: screen on/off, dashboard reload)
# Blog post: https://cslev.vip/blog/raspberry-pi-self-hosting-part-8/
# On the Pi: /mnt/storage/docker/homeassistant/control_host/read_named_pipe.sh

DST_FOLDER=$1

SCREEN_ON_PIPECMD="SWITCH ON"
SCREEN_OFF_PIPECMD="SWITCH OFF"
RELOAD_PIPECMD="RELOAD"

SCREEN_ON_COMMAND="xset -display :0.0 dpms force on"
SCREEN_OFF_COMMAND="xset -display :0.0 dpms force off"
RELOAD_COMMAND="env DISPLAY=:0.0 xdotool key F5"

while true
do
  # the loop waits here until something is written into the pipe
  while IFS= read -r cmd
  do
    date=$(date)
    if [[ "$cmd" == "$SCREEN_ON_PIPECMD" ]]
    then
      echo "Switching screen on ${date}" >> "$DST_FOLDER/named_pipe.log"
      $SCREEN_ON_COMMAND
    elif [[ "$cmd" == "$SCREEN_OFF_PIPECMD" ]]
    then
      echo "Switching screen off ${date}" >> "$DST_FOLDER/named_pipe.log"
      $SCREEN_OFF_COMMAND
    elif [[ "$cmd" == "$RELOAD_PIPECMD" ]]
    then
      echo "Reloading the dashboard ${date}" >> "$DST_FOLDER/named_pipe.log"
      $RELOAD_COMMAND
    else #logging wrong commands
      echo "Unaccepted command received ${date} |-->  ${cmd}" >> "$DST_FOLDER/named_pipe.error"
    fi
  done < "$DST_FOLDER/named_pipe"
done

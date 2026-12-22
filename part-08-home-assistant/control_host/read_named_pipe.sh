#!/bin/bash
# Part 8 — Home Assistant (host-side screen on/off listener)
# Blog post: https://cslev.vip/blog/raspberry-pi-self-hosting-part-8/
# On the Pi: /mnt/storage/docker/homeassistant/control_host/read_named_pipe.sh

DST_FOLDER=$1

SCREEN_ON_PIPECMD="SWITCH ON"
SCREEN_OFF_PIPECMD="SWITCH OFF"

SCREEN_ON_COMMAND="xset -display :0.0 dpms force on"
SCREEN_OFF_COMMAND="xset -display :0.0 dpms force off"

while true
do
  date=$(date)
  cmd=$(cat $DST_FOLDER/named_pipe) #get the latest command
  if [[ "$cmd" == "$SCREEN_ON_PIPECMD" ]]
  then
    echo "Switching screen on ${date}" >> $DST_FOLDER/named_pipe.log
    $SCREEN_ON_COMMAND

    #eval $(cmd)
  elif [[ "$cmd" == "$SCREEN_OFF_PIPECMD" ]]
  then 
    echo "Switching screen off ${date}" >> $DST_FOLDER/named_pipe.log
    $SCREEN_OFF_COMMAND
  else #logging wrong commands
    echo "Unaccepted command received ${date} |-->  ${cmd}" >> $DST_FOLDER/named_pipe.error
  fi
done

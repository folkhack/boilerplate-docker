#!/usr/bin/env bash

#
#  Setup the "host.docker.internal" hostname that points back to the host system
#  - ie: can SSH from internal docker back to host system
#
#  SOURCE : https://dev.to/bufferings/access-host-from-a-docker-container-4099
#
HOST_DOMAIN="host.docker.internal"
ping -q -c1 $HOST_DOMAIN > /dev/null 2>&1

if [ $? -ne 0 ]; then
    HOST_IP=$(ip route | awk 'NR==1 {print $3}')
    echo -e "$HOST_IP\t$HOST_DOMAIN" >> /etc/hosts
fi

/usr/bin/supervisord -n -c /etc/supervisord.conf
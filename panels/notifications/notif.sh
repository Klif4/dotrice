#!/usr/bin/env bash
# SwayNC starts by itself if a notification comes before the panels. Only one program can receive the
# notifications: this one is stopped, the panels then take its place by themselves.
for _ in {1..15}; do
    # Started by systemd: stopped by it too, or it would be started again
    systemctl --user is-active -q swaync && systemctl --user stop swaync
    pkill -x swaync
    sleep 1
done
systemctl --user reset-failed swaync 2>/dev/null
exit 0

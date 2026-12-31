#!/usr/bin/env bash
# Power buttons of the control center.
#   power.sh lock | sleep | logout | restart | shutdown
# hyprshutdown closes the apps properly before leaving.

case "${1:-}" in
    lock) pidof hyprlock || exec hyprlock ;;
    sleep) exec systemctl suspend ;;
    logout) exec hyprshutdown ;;
    restart) exec hyprshutdown -t 'Restarting...' --post-cmd 'systemctl reboot' ;;
    shutdown) exec hyprshutdown -t 'Shutting down...' --post-cmd 'systemctl poweroff' ;;
    *) echo "usage: power.sh lock | sleep | logout | restart | shutdown" >&2; exit 2 ;;
esac

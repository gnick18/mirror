#!/usr/bin/env bash
# Turn the Pi into an AirPlay speaker called "Mirror" that plays through the Mirror's speakers.
#   cd ~/mirror/portal && bash setup-airplay.sh
#
# Why: in Nov 2026 Spotify refuses the audio keys that librespot (raspotify) asks for, so every
# track fails ("error audio key 0 1", librespot issue #1649). With AirPlay the phone plays the
# song itself and only streams the sound, so it works for Spotify, Apple Music and anything else.
# raspotify stays installed in case Spotify fixes it.
#
# The sound goes straight to the Pi's first HDMI port, the one that feeds the controller board,
# whose amplifier drives the speakers. Safe to run again.
set -euo pipefail

NAME="${1:-Mirror}"
DEVICE="hdmi:CARD=vc4hdmi0,DEV=0"

if [ "$(id -u)" = 0 ]; then
  echo "Run this as your normal user, not with sudo. It asks for sudo itself." >&2
  exit 1
fi

echo "== Installing shairport-sync"
sudo apt-get update
sudo apt-get install -y shairport-sync

echo "== Writing /etc/shairport-sync.conf"
sudo tee /etc/shairport-sync.conf >/dev/null <<EOF
// Written by mirror/portal/setup-airplay.sh
general = {
  name = "$NAME";
  volume_range_db = 40; // the phone's volume slider covers a gentler range
};
alsa = {
  output_device = "$DEVICE";
  audio_backend_buffer_desired_length_in_seconds = 0.5; // more slack against Wi-Fi hiccups
};
EOF

# Wi-Fi power saving makes the Pi's Wi-Fi nap between packets, which drops and delays them
# (we measured 5% loss and up to 130 ms pings to the router), and the music cuts in and out.
echo "== Turning off Wi-Fi power saving"
sudo tee /etc/NetworkManager/conf.d/wifi-powersave-off.conf >/dev/null <<EOF
[connection]
# 2 = disabled
wifi.powersave = 2
EOF
CONN="$(nmcli -t -f NAME,DEVICE connection show --active | awk -F: '$2 == "wlan0" {print $1; exit}')"
if [ -n "$CONN" ]; then
  sudo nmcli connection modify "$CONN" 802-11-wireless.powersave 2
  sudo nmcli connection up "$CONN" >/dev/null  # Wi-Fi drops for a few seconds while it reconnects
fi

sudo systemctl enable shairport-sync
sudo systemctl restart shairport-sync
echo "== shairport-sync is $(systemctl is-active shairport-sync)"
echo "On the iPhone: play something, tap the AirPlay icon and pick \"$NAME\"."

#!/bin/bash
# Turns the clips back into single pictures, which the film is made from.
set -e
cd "$(dirname "$0")"
mkdir -p cam st cap/dash cap/notes cap/chat cap/mail cap/code
for c in a b; do ffmpeg -y -v error -i "footage/cam-$c.mp4" -start_number 0 -q:v 2 "cam/$c%04d.jpg"; done
for d in dash notes chat mail code; do ffmpeg -y -v error -i "footage/$d.mp4" -start_number 0 -q:v 2 "cap/$d/%04d.jpg"; done
echo "Ready."

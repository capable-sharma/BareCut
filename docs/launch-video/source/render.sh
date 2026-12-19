#!/bin/bash
# Makes the whole film. This takes several minutes.
set -e
cd "$(dirname "$0")"
python3 audio.py
python3 shoot.py part 0 2 & A=$!
python3 shoot.py part 1 2 & B=$!
wait $A; wait $B
ffmpeg -y -v error -f concat -i l.txt -i mix.wav -map 0:v -map 1:a -c:v copy -c:a aac -b:a 224k -movflags +faststart "../BareCut launch film.mp4"
echo "Done."

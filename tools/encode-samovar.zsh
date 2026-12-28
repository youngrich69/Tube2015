#!/bin/zsh
# 144 real frames at 60 Hz. Each sheet holds 0.2 s of motion in row-major order.
set -eu
frames=.work/action
mkdir -p tools/samovar
cwebp -quiet -q 95 -alpha_q 100 -m 6 "$frames"/143.png -o tools/samovar-mascot.webp
cwebp -quiet -q 90 -alpha_q 100 -m 6 "$frames"/008.png -o tools/samovar-peek.webp
for n in {0..11}; do
  ffmpeg -v error -start_number $((12*n)) -i "$frames/%03d.png" \
    -vf 'scale=480:246:flags=lanczos,format=rgba,tile=4x3' -frames:v 1 -y .work/sheet.png
  cwebp -quiet -q 81 -m 5 -alpha_q 95 .work/sheet.png -o "tools/samovar/$n.webp"
done
du -sh tools/samovar

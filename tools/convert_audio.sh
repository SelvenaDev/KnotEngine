#!/usr/bin/env bash
# assets/ 内の .ogg を .mp3 に変換(ffmpeg 必要)。元の ogg は残します。
find assets -type f -name '*.ogg' | while read -r f; do
  out="${f%.ogg}.mp3"
  [ -f "$out" ] || ffmpeg -loglevel error -y -i "$f" -codec:a libmp3lame -q:a 4 "$out"
done
echo done

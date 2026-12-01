#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 2 ]]; then
    echo "Usage: finish.sh INPUT OUTPUT.mp4" >&2
    exit 2
fi
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "$(dirname "$2")/.h3-export.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
ffmpeg -nostdin -v error -xerror -i "$1" -map 0:v:0 -map 0:a:0 \
    -vf 'trim=end_frame=120,setpts=PTS-STARTPTS' \
    -af 'atrim=end=5,asetpts=PTS-STARTPTS' -r 24 -t 5 \
    -metadata title='Tiger vs Lion | AI-generated wildlife scene' \
    -c:v libx264 -pix_fmt yuv420p -crf 18 -c:a aac -movflags +faststart "$work/clip.mp4"
python3 "$here/verify.py" "$work/clip.mp4"
ln -- "$work/clip.mp4" "$2"

#!/usr/bin/env python3
"""Verify the complete five-second deliverable and optionally export a contact sheet."""
import argparse
import json
import subprocess
from decimal import Decimal
from fractions import Fraction

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("video")
parser.add_argument("--contact-sheet", metavar="FILE.png")
args = parser.parse_args()

metadata = json.loads(subprocess.check_output([
    "ffprobe", "-v", "error", "-count_frames", "-show_streams", "-show_format",
    "-of", "json", args.video,
]))
v, = [s for s in metadata["streams"] if s["codec_type"] == "video"]
a, = [s for s in metadata["streams"] if s["codec_type"] == "audio"]
checks = {
    "container is MP4": "mp4" in metadata["format"]["format_name"].split(","),
    "video is H.264": v["codec_name"] == "h264",
    "audio is AAC": a["codec_name"] == "aac",
    "frame rate is 24 fps": Fraction(v["avg_frame_rate"]) == 24 and Fraction(v["r_frame_rate"]) == 24,
    "video has 120 decoded frames": int(v["nb_read_frames"]) == 120,
    "audio, video and container each last 5.00 seconds": all(
        Decimal(s["duration"]) == 5 for s in (a, v, metadata["format"])
    ),
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("Failed checks: " + ", ".join(failed))

subprocess.run([
    "ffmpeg", "-nostdin", "-v", "error", "-xerror", "-i", args.video,
    "-map", "0:v:0", "-map", "0:a:0", "-f", "null", "-",
], check=True)
print(f'Full decode passed. {v["width"]}x{v["height"]} H.264, 120 frames at 24 fps, '
      f'{a["channels"]}-channel AAC, 5.00 seconds.')
if args.contact_sheet:
    subprocess.run([
        "ffmpeg", "-nostdin", "-n", "-v", "error", "-i", args.video, "-an",
        "-vf", r"select=eq(n\,0)+eq(n\,60)+eq(n\,119),tile=3x1",
        "-frames:v", "1", "-update", "1", args.contact_sheet,
    ], check=True)

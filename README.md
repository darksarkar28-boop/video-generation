# Video generation

[Tiger vs Lion](tiger-vs-lion.mp4) is a five-second AI-generated wildlife scene with stereo audio.

## Reproduce the tiger and lion scene

This workflow generates an AI wildlife scene and its stereo soundtrack locally on a Linux x86-64 CPU. It uses stable-diffusion.cpp commit `5544c54`, the six-step HyperFlow H3 Flash FL2VA model, a Qwen3-VL 4B text encoder with ClipProj, and the H3 audio and Sol video decoders.

Run these commands from the repository root. The tested cloud machine had four CPU cores available to the job, a 32 GiB memory limit, and FFmpeg with libx264 and AAC. Setup requires Bash, Python 3, curl, unzip, flock, coreutils, and dpkg-deb on older glibc systems. Allow around 16 GB for the model files plus space for the runner and video.

```sh
export H3_HOME=/workspace/scratch/minimax-h3
bash h3/setup-runner.sh
python3 h3/fetch_models.py
bash h3/render.sh tiger-vs-lion-new.mp4
python3 h3/verify.py tiger-vs-lion-new.mp4 --contact-sheet sample-frames.png
```

Set `H3_HOME` to a writable directory to use a different cache location. To use an existing weight directory, set `H3_MODEL_DIR`. Setup verifies SHA-256 hashes and reuses matching files. Interrupted model downloads can resume on the next run. On a fresh machine, allow HTTPS access to GitHub release downloads, Debian packages if needed, Hugging Face and its model-file delivery hosts.

The render uses the [scene prompt](h3/prompt.txt), seed 42, and a fixed 384×224 camera frame. H3 generates 124 frames at 24 fps. FFmpeg trims the picture and soundtrack to exactly five seconds and writes H.264 video with AAC audio. Verification counts decoded frames, checks both stream durations, decodes both streams from start to finish, and optionally exports frames 0, 60 and 119 for visual inspection. Pick a new output filename for each run.

The [weight manifest](h3/models.json) records the source revision, exact filename, byte count and SHA-256 for each file. Model and output use are subject to the publishers’ licenses, including the territorial provisions in the [MiniMax H3 Community License](https://huggingface.co/MiniMaxAI/MiniMax-H3/blob/12253298adb81e36757eabebb81d2ba1c0cc70cc/LICENSE).

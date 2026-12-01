#!/usr/bin/env bash
# Install the pinned Linux x86_64 CPU release into the shared H3 cache.
set -euo pipefail

cache=$(realpath -m "${H3_HOME:-/workspace/scratch/minimax-h3}")
mkdir -p "$cache"
exec 9>"$cache/.runner-setup.lock"
flock 9

verify_runner() {
    "$1" --version | grep -F 'commit 5544c54' &&
        "$1" --list-devices | grep -E '^CPU[[:space:]]'
}

if [[ -e "$cache/sd-cli" || -L "$cache/sd-cli" ]]; then
    verify_runner "$cache/sd-cli" || {
        echo "Existing $cache/sd-cli failed the CPU or version check. Set H3_HOME to a fresh directory." >&2
        exit 1
    }
    exit 0
fi

if [[ $(uname -sm) != 'Linux x86_64' ]]; then
    echo 'The pinned CPU release requires Linux x86_64.' >&2
    exit 1
fi

work=$(mktemp -d "$cache/.runner-setup.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
package="$work/package"
bundle="$cache/sd-5544c54"

download() {
    curl --proto '=https' --proto-redir '=https' --fail --show-error --location --silent \
        --retry 3 --output "$2" "$1"
}

check_digest() {
    printf '%s  %s\n' "$1" "$2" | sha256sum --check --status
}

if [[ ! -e "$bundle" ]]; then
    mkdir -p "$package/bin"
    release=https://github.com/leejet/stable-diffusion.cpp/releases/download/master-1170-5544c54
    download "$release/sd-master-5544c54-bin-Linux-Ubuntu-26.04-x86_64.zip" "$work/runner.zip"
    check_digest 8e5bbb161ec025eb78bad52d0b565d58efdd66f6764c5afa126a74d10f91f3b6 "$work/runner.zip"
    unzip -q "$work/runner.zip" -d "$package/bin"

    if ! LD_LIBRARY_PATH="$package/bin" "$package/bin/sd-cli" --version >/dev/null 2>"$work/loader-errors"; then
        if ! grep -Eq 'GLIBC_[0-9.]+.*not found' "$work/loader-errors"; then
            cat "$work/loader-errors" >&2
            exit 1
        fi
        # Use a private glibc for this executable on older hosts.
        deb=https://deb.debian.org/debian/pool/main/g/glibc/libc6_2.43-8_amd64.deb
        snapshot=https://snapshot.debian.org/file/595c57816cf9d2ba9547b246bbfae1973cbd4def
        download "$deb" "$work/libc.deb" || download "$snapshot" "$work/libc.deb"
        check_digest 3abd0af4580e24e53c2134fd981ea0b5dd36df5da8f5d1a4b6274a79f995a0eb "$work/libc.deb"
        dpkg-deb -x "$work/libc.deb" "$package/debian"
        # GGML searches beside /proc/self/exe to select the fastest supported CPU backend.
        cp "$package/debian/usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2" "$package/bin/"
    fi

    cat >"$package/run" <<'LAUNCHER'
#!/usr/bin/env bash
set -eu
base=$(dirname "$(realpath "$0")")
if [[ -x "$base/bin/ld-linux-x86-64.so.2" ]]; then
    exec "$base/bin/ld-linux-x86-64.so.2" \
        --library-path "$base/debian/usr/lib/x86_64-linux-gnu:$base/bin" "$base/bin/sd-cli" "$@"
fi
export LD_LIBRARY_PATH="$base/bin${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$base/bin/sd-cli" "$@"
LAUNCHER
    chmod +x "$package/run"
    verify_runner "$package/run"
    mv -T "$package" "$bundle"
fi

verify_runner "$bundle/run"
ln -s "$bundle/run" "$cache/sd-cli"

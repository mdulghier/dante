#!/usr/bin/env bash
# Write assets/sounds/*.wav into pkg/audio/recordings.blood, so the app carries them itself.
# Run this after replacing a sound. Recordings are 48 kHz, 16-bit WAV files.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=pkg/audio/recordings.blood
{
    echo '/// Recorded call sounds as base64 WAV files. Written by `scripts/embed_sounds.sh`; do not edit.'
    echo 'namespace dante.audio'
    for name in join leave mute unmute deafen undeafen ring; do
        printf '\nconst %s_WAV: str = "%s"\n' "$(tr '[:lower:]' '[:upper:]' <<< "$name")" "$(base64 < "assets/sounds/$name.wav" | tr -d '\n')"
    done
} > "$OUT"
echo "[dante] Wrote $OUT"

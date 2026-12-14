#!/bin/bash
# Run the lyrics matching and playback clock tests offline.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
music="$root/TisaDynamicIsland/features/Music"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
swiftc "$music/Lyrics.swift" "$music/SpotifyLyrics.swift" "$music/NowPlayingUpdate.swift" "$root/TisaDynamicIsland/models/PlaybackState.swift" \
    "$root/Scripts/tests/LyricsTests.swift" -o "$tmp/test-lyrics"
"$tmp/test-lyrics"

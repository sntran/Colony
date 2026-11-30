#!/bin/sh
# Gets beam.com (Erlang/OTP and Elixir in one file) into a folder, and compares its SHA-256.
# The folder then has the links erl, elixir, mix and iex. The workflows of the apps use it.
#
#     sh scripts/beam.sh DIR
set -eu
DIR=$1
# beam.com 0.1.0-rc.8, as in scripts/play_session.sh and scripts/install.sh.
BEAM_VERSION=v0.1.0-rc.8
BEAM_SHA=6f0898976b4c51b0e7d4079bc421072c82e3c8c6d0334eb7becc17a1787dbc72
mkdir -p "$DIR"
curl -fsSL -o "$DIR/beam.com" "https://github.com/sntran/BEAM.com/releases/download/$BEAM_VERSION/beam.com"
got=$( (sha256sum < "$DIR/beam.com" 2>/dev/null || shasum -a 256 < "$DIR/beam.com") | cut -d' ' -f1)
if [ "$got" != "$BEAM_SHA" ]; then
    echo "beam: the SHA-256 of beam.com is $got, not $BEAM_SHA" >&2
    exit 1
fi
chmod +x "$DIR/beam.com"
for name in erl elixir mix iex; do ln -sf beam.com "$DIR/$name"; done
echo "beam: $DIR/beam.com"

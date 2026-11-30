#!/bin/sh
# Installs the game server on a new Debian machine or container, as a service of systemd
# that starts again after a stop with an error and after a reboot. See docs/deploy.md.
#
# Run it as root in a copy of the repository:
#
#     sh scripts/install.sh
#
# It gets beam.com (Erlang/OTP and Elixir in one file, with its SHA-256), makes the
# release, puts it in /opt/colony, and starts the service "colony". It keeps the world
# file, the copies and the settings of an earlier install. Run it again to install a new
# version.
#
# Environment: COLONY_PORT (4000), BEAM_DIR (a folder that has beam.com already; then
# the script does not get it), COLONY_SKIP_SYSTEMD=1 (make all, but do not start the
# service: for a machine with no systemd).
set -eu

: "${COLONY_PORT:=4000}"
SRC=$(cd "$(dirname "$0")/.." && pwd)
OPT=/opt/colony
DATA=/var/lib/colony
ETC=/etc/colony
ENV_FILE=$ETC/colony.env

# beam.com 0.1.0-rc.8, as in scripts/play_session.sh.
BEAM_VERSION=v0.1.0-rc.8
BEAM_SHA=6f0898976b4c51b0e7d4079bc421072c82e3c8c6d0334eb7becc17a1787dbc72

say() { echo "install: $*"; }

if [ "$(id -u)" != 0 ]; then
    echo "install: run this script as root" >&2
    exit 1
fi

say "the packages: curl, ca-certificates, git"
if command -v apt-get > /dev/null; then
    DEBIAN_FRONTEND=noninteractive apt-get update -q
    DEBIAN_FRONTEND=noninteractive apt-get install -y -q curl ca-certificates git
fi

say "the user colony"
if ! id colony > /dev/null 2>&1; then
    useradd --system --home-dir "$DATA" --shell /usr/sbin/nologin colony
fi
mkdir -p "$OPT" "$DATA/copies" "$DATA/tmp" "$ETC"

say "beam.com"
if [ -n "${BEAM_DIR:-}" ]; then
    mkdir -p "$OPT/beam"
    cp "$BEAM_DIR/beam.com" "$OPT/beam/beam.com.new"
    mv "$OPT/beam/beam.com.new" "$OPT/beam/beam.com"
else
    mkdir -p "$OPT/beam"
    curl -fsSL -o "$OPT/beam/beam.com.new" \
        "https://github.com/sntran/BEAM.com/releases/download/$BEAM_VERSION/beam.com"
    got=$(sha256sum < "$OPT/beam/beam.com.new" | cut -d' ' -f1)
    if [ "$got" != "$BEAM_SHA" ]; then
        rm -f "$OPT/beam/beam.com.new"
        echo "install: the SHA-256 of beam.com is $got, not $BEAM_SHA" >&2
        exit 1
    fi
    mv "$OPT/beam/beam.com.new" "$OPT/beam/beam.com"
fi
chmod 755 "$OPT/beam/beam.com"
for name in erl elixir mix iex; do ln -sf beam.com "$OPT/beam/$name"; done

say "the release"
# Not in /tmp: beam.com writes a small loader into HOME and runs it, and on some machines
# /tmp does not allow programs.
BUILD=$(mktemp -d "$OPT/build.XXXXXX")
# A copy of the repository with no build files, so that the release is new.
tar -C "$SRC" --exclude=./_build --exclude=./deps --exclude=./tmp --exclude=./app \
    --exclude=./.git -cf - . | tar -C "$BUILD" -xf -
(
    cd "$BUILD"
    export PATH="$OPT/beam:$PATH" MIX_ENV=prod HOME="$BUILD/home"
    mkdir -p "$HOME"
    mix local.hex --force > /dev/null
    mix deps.get --only prod
    mix release --overwrite --path "$BUILD/release"
)
rm -rf "$OPT/release.new"
mv "$BUILD/release" "$OPT/release.new"
rm -rf "$OPT/release.old"
[ -d "$OPT/release" ] && mv "$OPT/release" "$OPT/release.old"
mv "$OPT/release.new" "$OPT/release"
rm -rf "$BUILD"

say "the settings in $ENV_FILE"
if [ ! -f "$ENV_FILE" ]; then
    secret=$(head -c 48 /dev/urandom | base64 | tr -d '\n')
    cat > "$ENV_FILE" <<EOF
# The settings of the game server. Change them, then: systemctl restart colony
PORT=$COLONY_PORT
COLONY_HOST=localhost
COLONY_SAVE_FILE=$DATA/world.bin
COLONY_COPY_DIR=$DATA/copies
COLONY_MAX_PLAYERS=20
SECRET_KEY_BASE=$secret
COLONY_ERL=$OPT/beam/erl
HOME=$DATA
RELEASE_TMP=$DATA/tmp
EOF
fi
chmod 755 "$ETC" "$OPT"
chmod 640 "$ENV_FILE"
chown root:colony "$ENV_FILE"
chown -R colony:colony "$DATA"
chmod 750 "$DATA" "$DATA/copies" "$DATA/tmp"

say "the service"
cat > /etc/systemd/system/colony.service <<EOF
[Unit]
Description=Colony game server
After=network-online.target
Wants=network-online.target

[Service]
Type=exec
User=colony
Group=colony
EnvironmentFile=$ENV_FILE
WorkingDirectory=$DATA
ExecStart=$OPT/release/bin/server
# The server writes the world file when it stops: give it the time.
KillSignal=SIGTERM
TimeoutStopSec=30
Restart=always
RestartSec=3
LimitNOFILE=65536
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=full
ProtectHome=yes
ReadWritePaths=$DATA

[Install]
WantedBy=multi-user.target
EOF

# The logs keep the network address of each connection: they stay 14 days.
mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/colony.conf <<EOF
[Journal]
MaxRetentionSec=14day
EOF

if [ "${COLONY_SKIP_SYSTEMD:-0}" = 1 ]; then
    say "done, with no service: start $OPT/release/bin/server with the settings of $ENV_FILE"
    exit 0
fi

systemctl daemon-reload
systemctl restart systemd-journald || true
systemctl enable colony > /dev/null
systemctl restart colony

say "wait for /health"
port=$(sed -n 's/^PORT=//p' "$ENV_FILE")
n=0
until curl -fsS "http://127.0.0.1:$port/health"; do
    n=$((n + 1))
    if [ $n -ge 60 ]; then
        journalctl -u colony -n 30 --no-pager || true
        echo "install: the server does not answer on port $port" >&2
        exit 1
    fi
    sleep 1
done
echo
say "done: the service colony runs on port $port"

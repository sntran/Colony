# Deploy: the server that is always on

This tells each step to run the game server on its own machine: a Debian LXC container on
my Proxmox server, or a rented Linux machine with Debian. The server listens on one port of
the machine. A named tunnel of Cloudflare gives it an address on my domain, with HTTPS.

## 1. The container

On Proxmox, make an LXC container from the template of Debian 12 or 13:

- 1 or 2 processor cores, 1 GB of memory, 8 GB of disk.
- The network with DHCP, or a fixed address.
- An unprivileged container is correct. "Nesting" is not necessary.

Start it and open its console. All the next steps are as root in the container.

On a rented machine, use Debian 12 or 13 and connect with SSH.

## 2. The game server

Get the repository and run the install script:

```sh
apt-get update && apt-get install -y git
git clone --branch feat/0007-ready-for-the-stores https://github.com/sntran/Colony.git /root/colony
sh /root/colony/scripts/install.sh
```

The script:

1. Installs curl, ca-certificates and git.
2. Makes the user `colony`.
3. Gets beam.com (Erlang/OTP and Elixir in one file) and compares its SHA-256.
4. Makes the release (`mix release`) and puts it in `/opt/colony/release`. The release
   before it stays in `/opt/colony/release.old`.
5. Writes the settings to `/etc/colony/colony.env`, one time. A new install keeps them.
6. Writes the service `colony` of systemd and starts it. The service starts again after a
   stop with an error (in 3 seconds) and after a reboot.
7. Keeps the logs of the machine for 14 days (`/etc/systemd/journald.conf.d/colony.conf`).
   The privacy text says this.
8. Waits until `GET /health` answers.

### The settings

`/etc/colony/colony.env` has the settings. Change one, then run
`systemctl restart colony`.

| Setting | Meaning |
|---|---|
| `PORT` | The port of the server. The default is 4000. |
| `COLONY_HOST` | The name of the server in the addresses, for example `colony.example.org`. |
| `COLONY_SAVE_FILE` | The world file: `/var/lib/colony/world.bin`. |
| `COLONY_COPY_DIR` | The folder of the copies: `/var/lib/colony/copies`. Use another disk or a mounted bucket (section 4). |
| `COLONY_MAX_PLAYERS` | The most persons in the world. The default is 20. |
| `SECRET_KEY_BASE` | A random key. The script makes it. |
| `COLONY_ERL`, `HOME`, `RELEASE_TMP` | For beam.com. Do not change them. |

### A new version

```sh
cd /root/colony && git pull
sh scripts/install.sh
```

The service stops (it writes the world file), the new release starts, and the world stays.

### The commands

```sh
systemctl status colony           # does it run?
journalctl -u colony -f           # the log
systemctl restart colony          # stop and start: the world stays
curl -s localhost:4000/health     # the tick, the persons, the last copy
```

## 3. The tunnel of Cloudflare

The tunnel connects the server to my domain with HTTPS. The machine needs no open port.

1. In the dashboard of Cloudflare, open "Zero Trust", then "Networks", then "Tunnels".
   Make a tunnel of the kind "Cloudflared", with a name, for example `colony`.
2. Select "Debian" and "64-bit". The dashboard shows two commands: one installs
   `cloudflared`, one runs `cloudflared service install` with a token. Run the two
   commands in the container. Then `cloudflared` is a service of systemd too.
3. In the tunnel, add a "public hostname": the name, for example `colony.example.org`,
   with the service `http://localhost:4000`.
4. Put the same name in `COLONY_HOST` of `/etc/colony/colony.env`, and run
   `systemctl restart colony`.
5. Put the address `https://colony.example.org` in `app/app.config.json`, for the apps
   (docs/store.md).

The WebSocket of the game goes through the tunnel with no other setting.

## 4. The copies of the world

The world is the history of the game. The server writes the world file each 30 seconds and
when it stops. Each hour it copies the world file and the records (JSON) to
`COLONY_COPY_DIR`:

```
copies/hours/2026-11-30T14.bin   2026-11-30T14.json    (kept 7 days)
copies/days/2026-11-30.bin       2026-11-30.json       (kept 90 days)
```

Put the copies on another disk than the world file:

- **Another disk of Proxmox.** Add a mount point to the container in Proxmox (for example
  `/mnt/copies`, on another storage), then set `COLONY_COPY_DIR=/mnt/copies/colony` and
  run `chown colony:colony /mnt/copies/colony`.
- **A bucket.** Mount it with `rclone mount` or `s3fs` as a folder, and set
  `COLONY_COPY_DIR` to that folder.

After a change, run `systemctl restart colony`. The service may write only in
`/var/lib/colony`: for a copy folder at another place, add a line
`ReadWritePaths=/mnt/copies/colony` with `systemctl edit colony`.

### Start the server from a copy

```sh
systemctl stop colony
cp /var/lib/colony/world.bin /var/lib/colony/world.before-copy.bin
cp /var/lib/colony/copies/hours/2026-11-30T14.bin /var/lib/colony/world.bin
chown colony:colony /var/lib/colony/world.bin
systemctl start colony
journalctl -u colony -n 5        # "World loaded from /var/lib/colony/world.bin"
```

The `.json` file next to each copy has the records and the story as text: a person can read
them with no game.

## 5. Watch it from outside

`GET /health` answers 200 with JSON:

```json
{"version":"0.1.0","tick":5210,"persons":3,"last_copy":"2026-11-30T14:00:00Z"}
```

With no world process it answers 503. Use a watcher from outside, for example the free
plan of UptimeRobot or of Healthchecks.io, or the "Health Checks" of Cloudflare:

- Check `https://colony.example.org/health` each 5 minutes, and send me an email if it
  does not answer 200.
- Check the age of `last_copy`: older than 2 hours means that the copies stopped. A
  watcher with a keyword check can look for the date of today in the answer.

## 6. The limits

- One address gets 10 joins each minute. Behind the tunnel, the address is the first
  address of the header `X-Forwarded-For`.
- The world takes `COLONY_MAX_PLAYERS` persons. The next person sees "The world is full".
- The server logs the address of each join, for 14 days.

## 7. A test machine

The test of the plan used a Debian 12 container in Docker with systemd as its first
process: the steps of section 2, then `/health`, a client that joins
(`mix colony.join http://127.0.0.1:4000/ 10`), a restart with the same world, a stop of
the process with `kill -9` (systemd starts it again), a reboot of the container, and a start
from a copy (section 4). See the report of plan 0007.

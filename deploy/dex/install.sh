#!/usr/bin/env bash
# For a new dedicated Ubuntu VPS. No changes to Render or to the OS image.
set -euo pipefail
cd "$(dirname "$0")"
source_dir=$PWD
fail() { echo "$*" >&2; exit 1; }
[ "$EUID" = 0 ] || fail "Run with sudo."
. /etc/os-release
[[ "$ID" == ubuntu && "$VERSION_ID" =~ ^(22|24)\.04$ && "$(uname -m)" == x86_64 ]] || fail "Requires Ubuntu 22.04 or 24.04 x86_64."
ip=${1:?Supply the VPS public IPv4 address}
python3 - "$ip" <<'PY'
import ipaddress,sys
ip=ipaddress.IPv4Address(sys.argv[1])
if not ip.is_global or ip.is_multicast or str(ip)!=sys.argv[1]:sys.exit("Invalid public IP")
PY
ip -4 -o addr show | awk '{split($4,x,"/");print x[1]}' | grep -Fxq "$ip" || fail "Address is not assigned to this server."
[[ ! -e /opt/threeage-dex-runtime && ! -e /etc/systemd/system/threeage-renew.timer && ! -e /etc/systemd/system/threeage-renew.service ]] || fail "Already installed. Do not reinstall."
if ss -H -lnt '( sport = :80 or sport = :443 )' | grep -q .; then
    fail "Port 80 or 443 already in use. No changes made."
fi
if ! docker compose version >/dev/null 2>&1; then
    apt-get update
    apt-get install -y docker.io docker-compose-v2 ca-certificates curl
fi
systemctl enable --now docker
if docker volume inspect threeage-dex_world >/dev/null 2>&1 || [[ -n "$(docker ps -aq --filter label=com.docker.compose.project=threeage-dex)" ]]; then
    fail "Existing DEX data or containers detected. Inspect the installation before continuing."
fi
export GAME_IP="$ip"
docker compose config --quiet
docker build --build-arg PLAYER_MODE= -t threeage-local:preview -f ../../server/Player.Dockerfile ../..
docker compose pull edge certbot
docker volume create threeage-dex_challenges >/dev/null
# Serve only ACME challenges until Certbot succeeds. Keep normal traffic private.
bootstrap=$(docker run -d --rm -p 80:80 -v threeage-dex_challenges:/usr/share/nginx/html:ro nginx:stable-alpine)
trap 'docker stop "$bootstrap" >/dev/null 2>&1 || true' EXIT
# The operator reads and accepts the CA terms directly in Certbot.
docker compose run --rm --no-deps certbot certonly --preferred-profile shortlived \
    --cert-name threeage --webroot -w /acme --ip-address "$ip"
docker stop "$bootstrap" >/dev/null
trap - EXIT
install -d -m 700 /opt/threeage-dex-runtime
install -m 600 compose.yaml nginx.conf /opt/threeage-dex-runtime/
cd /opt/threeage-dex-runtime
umask 077
printf 'GAME_IP=%s\n' "$ip" >.env
umask 022
docker compose up -d --no-build --wait --wait-timeout 150 realm edge
cat > /etc/systemd/system/threeage-renew.service <<'UNIT'
[Unit]
Description=Check ThreeAge IP certificate
After=docker.service network-online.target
[Service]
Type=oneshot
WorkingDirectory=/opt/threeage-dex-runtime
ExecStart=/usr/bin/docker compose run -T --rm --no-deps certbot renew --quiet --cert-name threeage
ExecStart=/usr/bin/docker compose exec -T edge nginx -t
ExecStart=/usr/bin/docker compose exec -T edge nginx -s reload
UNIT
cat > /etc/systemd/system/threeage-renew.timer <<'UNIT'
[Unit]
Description=ThreeAge certificate checks
[Timer]
OnCalendar=*-*-* 00,08,16:00:00
RandomizedDelaySec=1800
Persistent=true
[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now threeage-renew.timer
curl --retry 4 --retry-connrefused --max-time 10 -fsS "https://$ip/healthz" | grep -Fx ready
python3 "$source_dir/probe.py" "https://$ip"
echo "READY https://$ip/"

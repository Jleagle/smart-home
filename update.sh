#!/usr/bin/env bash

cd /home/james/Repo

. ~/.bashrc

echo "Pulling git"
git fetch origin
git reset --hard origin/main

get_versions() {
	local cids
	cids=$(docker compose ps -a -q 2>/dev/null)
	[ -z "$cids" ] && return

	docker inspect --format '{{with index .Config.Labels "com.docker.compose.service"}}{{.}}{{else}}{{slice .Name 1}}{{end}}|{{or (index .Config.Labels "org.opencontainers.image.version") (index .Config.Labels "org.label-schema.version") (index .Config.Labels "io.hass.version") (index .Config.Labels "version")}}|{{.Image}}|{{or (index .Config.Labels "org.opencontainers.image.source") (index .Config.Labels "org.label-schema.vcs-url") (index .Config.Labels "org.opencontainers.image.url")}}|{{.Config.Image}}' $cids 2>/dev/null | while IFS="|" read -r name ver img src ref; do
		if [ -z "$ver" ]; then
			ver=$(docker image inspect --format '{{slice .Created 0 10}}' "$img" 2>/dev/null)
			[ -z "$ver" ] && ver="${img:7:12}"
		fi
		printf "%s\t%s\t%s\t%s\n" "$name" "$ver" "${src:--}" "${ref:--}"
	done
}

get_releases_url() {
	local name="$1" src="$2" ref="$3"
	case "$name" in
		adguard) echo "https://github.com/AdguardTeam/AdGuardHome/releases" ;;
		autoheal) echo "https://github.com/willfarrell/docker-autoheal/tags" ;;
		bazarr) echo "https://github.com/morpheus65535/bazarr/releases" ;;
		beszel|beszel-agent) echo "https://github.com/henrygd/beszel/releases" ;;
		blockbusterr) echo "https://github.com/mahcks/blockbusterr/releases" ;;
		fluent-bit) echo "https://github.com/fluent/fluent-bit/releases" ;;
		frigate) echo "https://github.com/blakeblackshear/frigate/releases" ;;
		frigate-share) echo "https://github.com/jleagle/frigate-share/commits/main" ;;
		hass) echo "https://github.com/home-assistant/core/releases" ;;
		infinidysk) echo "https://github.com/infinidysk/infinidysk/releases" ;;
		ipmaze) echo "https://github.com/amaze-labs/IPMaze/releases" ;;
		isponsorblocktv) echo "https://github.com/dmunozv04/iSponsorBlockTV/releases" ;;
		kometa) echo "https://github.com/Kometa-Team/Kometa/releases" ;;
		kometa-ui) echo "https://github.com/Kometa-Team/Quickstart/releases" ;;
		kuma) echo "https://github.com/louislam/uptime-kuma/releases" ;;
		mosquitto) echo "https://github.com/eclipse-mosquitto/mosquitto/tags" ;;
		nodered) echo "https://github.com/node-red/node-red/releases" ;;
		nzbget) echo "https://github.com/nzbgetcom/nzbget/releases" ;;
		plex) echo "https://github.com/linuxserver/docker-plex/releases" ;;
		profilarr) echo "https://github.com/Dictionarry-Hub/profilarr/releases" ;;
		prowlarr) echo "https://github.com/Prowlarr/Prowlarr/releases" ;;
		pulse) echo "https://github.com/jleagle/pulse/commits/main" ;;
		radarr) echo "https://github.com/Radarr/Radarr/releases" ;;
		redis) echo "https://github.com/redis/redis/releases" ;;
		seerr) echo "https://github.com/seerr-team/seerr/releases" ;;
		sonarr) echo "https://github.com/Sonarr/Sonarr/releases" ;;
		syncthing) echo "https://github.com/syncthing/syncthing/releases" ;;
		timemachine) echo "https://github.com/mbentley/docker-timemachine/commits" ;;
		tinyauth) echo "https://github.com/tinyauthapp/tinyauth/releases" ;;
		traefik) echo "https://github.com/traefik/traefik/releases" ;;
		unbound) echo "https://github.com/NLnetLabs/unbound/releases" ;;
		*)
			if [[ "$src" =~ ^https?://github\.com/([^/]+/[^/#?]+) ]]; then
				local repo="${BASH_REMATCH[1]%.git}"
				echo "https://github.com/${repo}/releases"
			elif [[ "$ref" =~ ^ghcr\.io/([^/]+/[^:@/]+) ]]; then
				echo "https://github.com/${BASH_REMATCH[1]}/releases"
			fi
			;;
	esac
}

BEFORE=$(get_versions)

echo "Pulling latest images..."
docker compose pull

echo "Building custom images..."
docker compose build --pull

echo "Starting services..."
docker compose up --detach --remove-orphans

echo "Restarting Traefik..."
docker compose restart traefik

AFTER=$(get_versions)

diff=$(LC_ALL=C join -t $'\t' -a 1 -a 2 -e "-" -o 0,1.2,2.2,2.3,1.3,2.4,1.4 \
	<([ -n "$BEFORE" ] && printf '%s\n' "$BEFORE" | LC_ALL=C sort) \
	<([ -n "$AFTER" ] && printf '%s\n' "$AFTER" | LC_ALL=C sort) 2>/dev/null | while IFS=$'\t' read -r name old new new_src old_src new_ref old_ref; do
	[ -z "$name" ] || [ "$old" = "$new" ] && continue
	src="$new_src"
	[ "$src" = "-" ] && src="$old_src"
	ref="$new_ref"
	[ "$ref" = "-" ] && ref="$old_ref"
	url=$(get_releases_url "$name" "$src" "$ref")
	printf "%s\t%s\t%s\t%s\n" "$name" "$old" "$new" "$url"
done | awk -F'\t' '
	{
		n[NR] = $1; o[NR] = $2; v[NR] = $3; u[NR] = $4
		if (length($1) > wn) wn = length($1)
		if (length($2) > wo) wo = length($2)
		if (length($3) > wv) wv = length($3)
	}
	END {
		for (i = 1; i <= NR; i++) {
			if (u[i] != "")
				printf "%-*s  %-*s  ->  %-*s  %s\n", wn, n[i], wo, o[i], wv, v[i], u[i]
			else
				printf "%-*s  %-*s  ->  %s\n", wn, n[i], wo, o[i], v[i]
		}
	}
')

if [ -n "$diff" ]; then
	echo -e "\n${diff}\n"
else
	echo -e "\nNo container updates.\n"
fi

echo "Cleaning up old images..."
docker system prune --force | grep "Total reclaimed space" || true

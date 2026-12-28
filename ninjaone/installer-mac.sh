#!/bin/bash
# Cliczen Assistance: NinjaOne script for Mac, run as root by NinjaOne, at installation and then every day.
#
# 1. Optionally installs or updates the app from a .pkg (local path or https address), checked against its SHA-256.
# 2. Creates a new secret of 32 random bytes from the system's secure generator.
# 3. Writes its fingerprint (lower-case hex SHA-256) to the NinjaOne custom field, with the local NinjaOne tool.
# 4. Only then replaces /Library/Application Support/Cliczen/enrol.json in one step.
# Any failure keeps the previous file and exits non-zero. The secret is never printed nor passed as an argument.
#
# Parameters (NinjaOne "preset parameters"), or the matching environment variables:
#   --server-url URL     CLICZEN_SERVER_URL        required, https:// (http:// only for 127.0.0.1)
#   --node-id N          CLICZEN_NODE_ID           NinjaOne device number; defaults to NINJA_AGENT_NODE_ID
#   --installer PATH|URL CLICZEN_INSTALLER         optional .pkg, local path or https:// address
#   --sha256 HEX         CLICZEN_INSTALLER_SHA256  required with --installer
#   --field NAME         CLICZEN_NINJA_FIELD       custom field, default cliczenFingerprint
#
# Tests only (never set by NinjaOne): CLICZEN_TEST_ENROL_DIR, CLICZEN_TEST_NINJA_CLI, CLICZEN_TEST_PKG_INSTALLER.
# With CLICZEN_TEST_ENROL_DIR the script runs without root and expects the folder to belong to the current user.

set -euo pipefail
umask 077
export LC_ALL=C

fail() { printf 'Cliczen : %s\n' "$1" >&2; exit "${2:-1}"; }
say() { printf 'Cliczen : %s\n' "$1"; }

server_url="${CLICZEN_SERVER_URL:-}"
node_id="${CLICZEN_NODE_ID:-${NINJA_AGENT_NODE_ID:-}}"
installer="${CLICZEN_INSTALLER:-}"
installer_sha="${CLICZEN_INSTALLER_SHA256:-}"
field="${CLICZEN_NINJA_FIELD:-cliczenFingerprint}"

while [ $# -gt 0 ]; do
  case "$1" in
    --server-url) server_url="${2:-}"; shift 2 ;;
    --node-id) node_id="${2:-}"; shift 2 ;;
    --installer) installer="${2:-}"; shift 2 ;;
    --sha256) installer_sha="${2:-}"; shift 2 ;;
    --field) field="${2:-}"; shift 2 ;;
    *) fail "paramètre inconnu." 2 ;;
  esac
done

# ---- checks, before anything changes ----
# Only characters that need no escaping in JSON, so the address can be written as is.
if ! [[ "$server_url" =~ ^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?(/[A-Za-z0-9._~/-]*)?$ ]] \
   && ! [[ "$server_url" =~ ^http://127\.0\.0\.1(:[0-9]{1,5})?(/[A-Za-z0-9._~/-]*)?$ ]]; then
  fail "adresse du serveur invalide : une adresse https:// est attendue." 2
fi
server_url="${server_url%/}"
[[ "$node_id" =~ ^[1-9][0-9]{0,15}$ ]] || fail "numéro d’appareil NinjaOne manquant ou invalide." 2
[[ "$field" =~ ^[A-Za-z][A-Za-z0-9_]{0,63}$ ]] || fail "nom du champ NinjaOne invalide." 2
if [ -n "$installer" ]; then
  [[ "$installer_sha" =~ ^[0-9A-Fa-f]{64}$ ]] || fail "l’empreinte SHA-256 de l’installateur est requise." 2
  installer_sha="$(printf '%s' "$installer_sha" | tr 'A-F' 'a-f')"
  if [[ "$installer" == *://* ]] && ! [[ "$installer" =~ ^https:// ]]; then fail "l’installateur doit être un chemin ou une adresse https://." 2; fi
fi

if [ -n "${CLICZEN_TEST_ENROL_DIR:-}" ]; then
  dir="$CLICZEN_TEST_ENROL_DIR"
  owner="$(id -u)"
  cli="${CLICZEN_TEST_NINJA_CLI:-}"
  pkg_installer="${CLICZEN_TEST_PKG_INSTALLER:-/usr/sbin/installer}"
else
  [ "$(id -u)" -eq 0 ] || fail "ce script doit être lancé par NinjaOne en tant que root." 2
  dir="/Library/Application Support/Cliczen"
  owner=0
  cli="/Applications/NinjaRMMAgent/programdata/ninjarmm-cli"
  pkg_installer="/usr/sbin/installer"
fi
[ -x "$cli" ] || fail "l’outil NinjaOne (ninjarmm-cli) est introuvable." 3

work="$(mktemp -d)"
tmp=""
cleanup() { [ -n "$tmp" ] && rm -f -- "$tmp"; rm -rf -- "$work"; }
trap cleanup EXIT

# ---- the folder: owned by root (here: the owner), writable by it only, readable by everyone ----
trusted() {
  [ -d "$1" ] && [ ! -L "$1" ] || return 1
  local uid mode
  uid="$(stat -f %u "$1")" || return 1
  mode="$(stat -f %Lp "$1")" || return 1
  [ "$uid" = "$owner" ] && [ $(( 8#$mode & 8#022 )) -eq 0 ]
}

parent="$(dirname "$dir")"
[ -d "$parent" ] && [ ! -L "$parent" ] || fail "dossier parent introuvable." 3
if [ -L "$dir" ] || { [ -e "$dir" ] && ! trusted "$dir"; }; then
  # Prepared by someone else beforehand: not trusted. Renaming moves the link or folder itself, never what it points to.
  aside="$dir.non-fiable-$(date +%Y%m%d%H%M%S)-$$"
  mv -- "$dir" "$aside" || fail "impossible de mettre de côté un dossier non fiable." 3
  say "un dossier Cliczen préparé par quelqu’un d’autre a été mis de côté."
fi
[ -e "$dir" ] || mkdir -m 755 -- "$dir" || fail "impossible de créer le dossier Cliczen." 3
if [ "$owner" = 0 ]; then chown root:wheel "$dir"; fi
chmod 755 "$dir"
trusted "$dir" || fail "le dossier Cliczen n’a pas les bons droits." 3

# Replaces $2 with $1 in one step. -h: a link at the destination is replaced, never followed.
replace() {
  if [ -d "$2" ] && [ ! -L "$2" ]; then return 1; fi
  mv -f -h -- "$1" "$2"
}

# ---- optional installation or update ----
if [ -n "$installer" ]; then
  marker="$dir/installed.sha256"
  current=""
  if [ -f "$marker" ] && [ ! -L "$marker" ]; then current="$(head -c 64 "$marker" || true)"; fi
  if [ "$current" = "$installer_sha" ]; then
    say "application déjà à jour."
  else
    pkg="$work/cliczen.pkg"
    if [[ "$installer" =~ ^https:// ]]; then
      curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --max-time 1800 -o "$pkg" "$installer" \
        || fail "téléchargement de l’installateur impossible." 4
    else
      [ -f "$installer" ] || fail "installateur introuvable." 4
      cp -- "$installer" "$pkg" || fail "copie de l’installateur impossible." 4
    fi
    # The copy is checked, then installed: the original cannot change in between.
    got="$(shasum -a 256 "$pkg" | awk '{print $1}')"
    [ "$got" = "$installer_sha" ] || fail "l’installateur ne correspond pas à son empreinte SHA-256 : rien n’a été installé." 4
    "$pkg_installer" -pkg "$pkg" -target / >/dev/null || fail "installation de l’application impossible." 4
    m="$(mktemp "$dir/.installed.XXXXXX")"
    printf '%s\n' "$installer_sha" > "$m"
    chmod 644 "$m"
    replace "$m" "$marker" || { rm -f -- "$m"; fail "impossible d’enregistrer la version installée." 4; }
    say "application installée."
  fi
fi

# ---- a new secret, its fingerprint in NinjaOne, then the file ----
secret="$(head -c 32 /dev/urandom | base64 | tr '+/' '-_' | tr -d '=\n')"
[[ "$secret" =~ ^[A-Za-z0-9_-]{43}$ ]] || fail "impossible de créer un secret." 5
fingerprint="$(printf '%s' "$secret" | shasum -a 256 | awk '{print $1}')"
[[ "$fingerprint" =~ ^[0-9a-f]{64}$ ]] || fail "impossible de calculer l’empreinte." 5

tmp="$(mktemp "$dir/.enrol.XXXXXX")"
printf '{"version":1,"nodeId":%s,"secret":"%s","serverUrl":"%s"}\n' "$node_id" "$secret" "$server_url" > "$tmp"
unset secret

# The fingerprint is harmless if read: it can check the secret, not reveal it.
"$cli" set "$field" "$fingerprint" >/dev/null 2>&1 || fail "impossible d’écrire l’empreinte dans NinjaOne : l’ancienne inscription est conservée." 6

chmod 644 "$tmp"
replace "$tmp" "$dir/enrol.json" || fail "impossible de remplacer le fichier d’inscription." 7
tmp=""
say "inscription renouvelée."

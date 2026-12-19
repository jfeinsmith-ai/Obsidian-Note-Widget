#!/usr/bin/env bash
# Create the release signing key, once, for a fork that publishes its own APKs.
#
#   scripts/make-release-key.sh
#
# Writes release.keystore and keystore.properties in the repo root (both
# git-ignored) and the certificate pin scripts/release-cert.sha256 (committed;
# release.sh checks every APK against it). Asks for the password itself, so it
# never appears in shell history or on the command line.
#
# Back up release.keystore and its password somewhere outside this folder,
# e.g. your password manager. Without them no future release can update an
# installed copy: users would have to uninstall, losing their widgets.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT"

[ ! -e release.keystore ] || die "release.keystore already exists: refusing to overwrite a signing key"
[ ! -e keystore.properties ] || die "keystore.properties already exists: refusing to overwrite it"
[ -t 0 ] || die "run this in a terminal: it asks for the key password"
command -v keytool >/dev/null || die "keytool not found: set JAVA_HOME to a JDK"

read -r -p "Name on the certificate (shown in APK details) [Obsidian Widget]: " cn
cn="${cn:-Obsidian Widget}"
while :; do
  read -r -s -p "Key password (at least 12 characters): " pw; echo
  [ ${#pw} -ge 12 ] || { echo "Too short."; continue; }
  read -r -s -p "Same password again: " pw2; echo
  [ "$pw" = "$pw2" ] && break
  echo "The passwords don't match."
done
case "$pw" in *\\*|" "*) die "use a password without backslashes or a leading space (keystore.properties can't hold them as typed)";; esac

export RELEASE_KEY_PW="$pw"
unset pw pw2
keytool -genkeypair -keystore release.keystore -storetype PKCS12 \
  -alias release -keyalg RSA -keysize 4096 -validity 10000 \
  -dname "CN=$cn" -storepass:env RELEASE_KEY_PW -keypass:env RELEASE_KEY_PW

umask 077
{
  echo "storeFile=release.keystore"
  echo "storePassword=$RELEASE_KEY_PW"
  echo "keyAlias=release"
  echo "keyPassword=$RELEASE_KEY_PW"
} > keystore.properties

keytool -list -v -keystore release.keystore -alias release -storepass:env RELEASE_KEY_PW |
  sed -n 's/^[[:space:]]*SHA256: //p' | tr -d ':' | tr 'A-F' 'a-f' > scripts/release-cert.sha256
unset RELEASE_KEY_PW
[ -s scripts/release-cert.sha256 ] || die "couldn't read the certificate fingerprint"

note "created release.keystore and keystore.properties (git-ignored)"
note "certificate SHA-256: $(cat scripts/release-cert.sha256), pinned in scripts/release-cert.sha256"
echo "Back up release.keystore and the password outside this folder now."

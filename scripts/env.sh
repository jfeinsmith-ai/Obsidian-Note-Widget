# Shared setup for the scripts in this folder: source it, don't run it.
# Sets ROOT, JAVA_HOME (when java isn't already usable), SDK, ADB, BUILD_TOOLS.
# Works with macOS's bash 3.2.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

die() { echo "error: $*" >&2; exit 1; }
note() { echo "==> $*"; }

# JDK 17+: keep JAVA_HOME if set, else a JDK 17+ java on PATH (macOS ships a
# stub that doesn't run; Windows PATHs often hold an old Oracle Java 8), else
# Android Studio's bundled JDK or a Homebrew JDK. Gradle 8.14 runs on JDK
# 17–24, so the unversioned (newest) Homebrew openjdk is the last resort.
jdk17() {  # $1: a java binary; true if it runs and is version 17 or newer
  local v
  v="$("$1" -version 2>&1 | sed -n 's/.*version "\([0-9][0-9]*\).*/\1/p' | sed -n 1p)" || return 1
  [ -n "$v" ] && [ "$v" -ge 17 ] && command -v "$(dirname "$1")/keytool" >/dev/null 2>&1
}
if [ -z "${JAVA_HOME:-}" ] && ! { command -v java >/dev/null && jdk17 "$(command -v java)"; }; then
  for c in "/c/Program Files/Android/Android Studio/jbr" \
           "/Applications/Android Studio.app/Contents/jbr/Contents/Home" \
           /opt/homebrew/opt/openjdk@21 /opt/homebrew/opt/openjdk@17 \
           /usr/local/opt/openjdk@21 /usr/local/opt/openjdk@17 \
           /opt/homebrew/opt/openjdk /usr/local/opt/openjdk; do
    if [ -x "$c/bin/java" ] && jdk17 "$c/bin/java"; then export JAVA_HOME="$c"; break; fi
  done
  [ -n "${JAVA_HOME:-}" ] || die "no JDK 17+ found: install one or set JAVA_HOME"
fi
if [ -n "${JAVA_HOME:-}" ]; then export PATH="$JAVA_HOME/bin:$PATH"; fi

# Android SDK: local.properties first (what Gradle uses), then the env vars.
# Properties escaping (C\:\\Users\\…) undone; cygpath turns a Windows path into a Git Bash one.
SDK="$(sed -n 's/^sdk\.dir=//p' "$ROOT/local.properties" 2>/dev/null | sed 's/\\\(.\)/\1/g')"
if [ -n "$SDK" ] && command -v cygpath >/dev/null; then SDK="$(cygpath -u "$SDK")"; fi
SDK="${SDK:-${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}}"
[ -n "$SDK" ] && [ -d "$SDK" ] ||
  die "Android SDK not found: set sdk.dir in local.properties or ANDROID_HOME"
ADB="$SDK/platform-tools/adb"
BUILD_TOOLS="$(ls -d "$SDK"/build-tools/*/ 2>/dev/null | sort -V | tail -1)"
BUILD_TOOLS="${BUILD_TOOLS%/}"

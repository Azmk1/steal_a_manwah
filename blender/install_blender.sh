#!/usr/bin/env bash
# Installs portable Blender 4.5.18 LTS into blender/bin + blender/bin/libs for a headless Linux cloud chat
# without root. Run from the repo root: bash blender/install_blender.sh
#   1. downloads the official tarball into blender/bin/ and extracts it
#   2. downloads the X11/GL shared libraries Blender needs (as .deb files) and extracts
#      them into blender/bin/libs (no root: apt-get download + dpkg-deb -x)
#   3. creates the blender/blender wrapper that sets LD_LIBRARY_PATH
# Usage: bash blender/install_blender.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # the blender/ folder
ROOT="$HERE"
mkdir -p "$HERE/bin"
VER="4.5.18"
DIR="$HERE/bin/blender-$VER-linux-x64"
TAR="$HERE/bin/blender-$VER-linux-x64.tar.xz"
URL="https://download.blender.org/release/Blender4.5/blender-$VER-linux-x64.tar.xz"

if [ ! -x "$DIR/blender" ]; then
  if [ ! -f "$TAR" ]; then
    echo "Downloading Blender $VER LTS..."
    curl -fsSL -o "$TAR" "$URL"
  fi
  echo "Extracting..."
  tar -xf "$TAR" -C "$HERE/bin"
fi

# Libraries Blender links against that a bare Ubuntu cloud image often misses.
if [ ! -d "$HERE/bin/libs/usr/lib/x86_64-linux-gnu" ]; then
  echo "Fetching X11/GL libraries (no root)..."
  STATE="$(mktemp -d)"; CACHE="$(mktemp -d)"; DEBS="$(mktemp -d)"
  mkdir -p "$STATE/lists/partial" "$CACHE/archives/partial"
  apt-get -o "Dir::State=$STATE" -o "Dir::Cache=$CACHE" -o Debug::NoLocking=1 update >/dev/null
  APT="apt-get -o Dir::State=$STATE -o Dir::Cache=$CACHE -o Debug::NoLocking=1"
  AC="apt-cache -o Dir::State=$STATE -o Dir::Cache=$CACHE"
  PKGS=$(for p in libx11-6 libxrender1 libxfixes3 libxi6 libxkbcommon0 libsm6 libice6 \
                  libxext6 libxxf86vm1 libxrandr2 libxinerama1 libxcursor1 libxt6t64 \
                  libgl1 libglx0 libglvnd0 libegl1 libopengl0; do
    $AC depends --recurse --no-recommends --no-suggests --no-conflicts --no-breaks \
        --no-replaces --no-enhances "$p" 2>/dev/null \
      | grep -oE '(Depends: |^)[a-z0-9][a-z0-9+.-]*' | sed 's/Depends: //'
  done | sort -u | grep -vE '^(libc6|libgcc-s1|libstdc\+\+6|libcrypt1|libselinux1|libpcre2-8-0|libtinfo6|liblz4-1|libzstd1|libcap2|libgcrypt20|libgpg-error0|libsystemd0|liblzma5|zlib1g)$')
  (cd "$DEBS" && for p in $PKGS; do $APT download "$p" >/dev/null 2>&1 || true; done)
  mkdir -p "$HERE/bin/libs"
  for d in "$DEBS"/*.deb; do dpkg-deb -x "$d" "$HERE/bin/libs"; done
  rm -rf "$STATE" "$CACHE" "$DEBS"
fi

cat > "$ROOT/blender" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
B="$HERE/bin/blender-4.5.18-linux-x64"
export LD_LIBRARY_PATH="$HERE/bin/libs/usr/lib/x86_64-linux-gnu:$HERE/bin/libs/lib/x86_64-linux-gnu:$B/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$B/blender" "$@"
EOF
chmod +x "$ROOT/blender"
"$ROOT/blender" --version | head -3
echo "Installed. Run: blender/blender --background --python <script.py>"

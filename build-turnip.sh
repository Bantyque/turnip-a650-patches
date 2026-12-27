#!/usr/bin/env bash
# build-turnip.sh - build the "Banty" Turnip (Mesa main + Adreno 650 fixes from Armada) for Pocknix / Retroid Pocket 5
#
# The result goes to ~/.local/share/pocknix/turnip/<NAME>/ (a place Pocknix keeps across updates and
# rollbacks). Afterwards pick it per game in Pocknix Control -> the game -> Mesa Version.
#
# Usage:
#   ./build-turnip.sh                     # build the A650 set (patches 0030-0034)
#   DRY_RUN=1 ./build-turnip.sh           # only download, verify and test-apply the patches (a few minutes)
#   PATCH_SET=a650+coherent ./build-turnip.sh   # A650 set plus the host-coherent memory flush skip (0025)
#   PATCH_SET=a650+autotune ./build-turnip.sh   # A650 set plus the GMEM/sysmem autotune tweak (0010)
#   PATCH_SET=max ./build-turnip.sh       # everything relevant for Adreno 650: 0010 + 0025 + 0030-0034
#   PATCH_SET=ultra+ubwc ./build-turnip.sh  # ultra + 0011/0012 (mutable UBWC): makes TU_Z_MUTABLE=2 work, which is
#                                             # Pocknix Control's "Keep Images Compressed" (it ignores custom drivers)
#   PATCH_SET=ultra ./build-turnip.sh     # max + 0019 (speculatable descriptor loads: up to ~10% in DX12 games,
#                                             # but out-of-range descriptor indices can fault; TU_DEBUG=strictspec turns the checks back on)
#   OPT=O3 ./build-turnip.sh              # compile with -O3 instead of -O2
#   MESON_EXTRA="-Db_lto=true" ./build-turnip.sh   # extra meson options (LTO needs a lot of RAM: JOBS=2)
#   BASE=custom MESA_SHA=<40 hex> MESA_SHA256=<hash of the gitlab archive> ./build-turnip.sh
#   PATCH_SET=armada ./build-turnip.sh    # all 24 Armada patches, exactly Armada's tested recipe
#   TUNABLES=0 ./build-turnip.sh          # skip the autotune tunables (on by default, harmless when unset)
#   BANTY_BW_MULT=9 BANTY_SMALL_RP=7 ./build-turnip.sh   # bake other defaults into the driver (BANTY_BIG_GMEM_DC too)
#   (extra patches: put any *.patch files into patches-extra/ - they are applied after the chosen set)
#   BASE=pocknix ./build-turnip.sh        # start from Pocknix's own Turnip snapshot (+ its two patches)
#                                             # and add the Armada fixes on top (only with a650 sets)
#   NAME=my-turnip JOBS=3 ./build-turnip.sh
#   DEPS=pacman|dnf|skip (default: auto-detect)  - dnf is used by the GitHub Actions workflow
#
# Remove the driver again: rm -rf ~/.local/share/pocknix/turnip/<NAME>
set -euo pipefail

say() { printf '\n==> %s\n' "$*"; }
die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

PATCH_SET="${PATCH_SET:-a650}"      # a650 | a650+coherent | armada
BASE="${BASE:-armada}"              # armada | pocknix
NAME="${NAME:-banty-a650}"
JOBS="${JOBS:-3}"                   # 4 cores but little RAM: 3 compile jobs are the safe default
WORK="${WORK:-$HOME/turnip-build}"
OUT="$HOME/.local/share/pocknix/turnip/$NAME"
HERE="$(cd "$(dirname "$0")" && pwd)"

case "$BASE" in
  armada)   # Armada's base: a Mesa main snapshot (their BASE.env)
    MESA_SHA=3cab3758c7c12fccd7beaa23a1e1101f4f6efb82
    MESA_SHA256=4ebba46cb370d231eafb415838178d9da4f1f618c66dc03a334a0098aed842a8
    base_patches=() ;;
  pocknix)  # Pocknix's pinned snapshot for its "git" Mesa Version entry, with its own two patches
    MESA_SHA=d5381d540534f46308b6a3b0ea05252c3bfa8f63
    MESA_SHA256=d370fd2bd38a9f8e775db8d7f6b5425863ec5a062bf26248406670f93797b76b
    base_patches=( "$HERE"/patches-pocknix/0011-*.patch "$HERE"/patches-pocknix/0012-*.patch ) ;;
  custom)   # any Mesa commit: you provide MESA_SHA and MESA_SHA256 (sha256sum of the gitlab archive tarball)
    [ -n "${MESA_SHA:-}" ] && [ -n "${MESA_SHA256:-}" ] || die "BASE=custom needs MESA_SHA and MESA_SHA256"
    base_patches=() ;;
  *) die "BASE must be armada, pocknix or custom" ;;
esac
MESA_URL="https://gitlab.freedesktop.org/mesa/mesa/-/archive/$MESA_SHA/mesa-$MESA_SHA.tar.gz"

# Same compiler tuning Pocknix uses for sm8250
TUNE="${POCKNIX_TUNE_CFLAGS:--march=armv8.2-a+crypto+crc+fp+simd -mtune=cortex-a76.cortex-a55 -mno-outline-atomics}"


[ "$(uname -m)" = aarch64 ] || die "run this on the Retroid Pocket 5 (aarch64), not on a PC"

case "$PATCH_SET" in
  a650)           patches=( "$HERE"/patches/003[0-4]-*.patch ) ;;
  a650+coherent)  patches=( "$HERE"/patches/0025-*.patch "$HERE"/patches/003[0-4]-*.patch ) ;;
  a650+autotune)  patches=( "$HERE"/patches/0010-*.patch "$HERE"/patches/003[0-4]-*.patch ) ;;
  max)            patches=( "$HERE"/patches/0010-*.patch "$HERE"/patches/0025-*.patch "$HERE"/patches/003[0-4]-*.patch ) ;;
  ultra+ubwc)     patches=( "$HERE"/patches/0010-*.patch "$HERE"/patches/0011-*.patch "$HERE"/patches/0012-*.patch "$HERE"/patches/0019-*.patch "$HERE"/patches/0025-*.patch "$HERE"/patches/003[0-4]-*.patch ) ;;
  ultra)          patches=( "$HERE"/patches/0010-*.patch "$HERE"/patches/0019-*.patch "$HERE"/patches/0025-*.patch "$HERE"/patches/003[0-4]-*.patch ) ;;
  armada)         patches=( "$HERE"/patches/0*.patch ) ;;
  *) die "PATCH_SET must be a650, a650+coherent, a650+autotune, max, ultra, ultra+ubwc or armada" ;;
esac
if [ "$BASE" = pocknix ] && [ "$PATCH_SET" = armada ]; then
  die "BASE=pocknix works with the a650 sets only (Armada's 0010-0012 would clash with Pocknix's own versions)"
fi
# your own extra patches: drop .patch files into patches-extra/ (they are applied last, in name order)
extra=( )
if compgen -G "$HERE/patches-extra/*.patch" > /dev/null; then extra=( "$HERE"/patches-extra/*.patch ); fi
patches=( "${base_patches[@]}" "${patches[@]}" "${extra[@]}" )
[ -e "${patches[0]}" ] || die "patch files not found next to this script (patches/)"

say "checking resources"
mem_kb=$(awk '/MemAvailable/ {print $2}' /proc/meminfo); swap_kb=$(awk '/SwapFree/ {print $2}' /proc/meminfo)
echo "available memory: $((mem_kb/1024)) MiB, free swap: $((swap_kb/1024)) MiB"
[ $((mem_kb + swap_kb)) -gt 3000000 ] || die "less than ~3 GiB of memory+swap free: close the game/Steam and retry"
mkdir -p "$WORK"
free_kb=$(df -Pk "$WORK" | awk 'NR==2 {print $4}')
[ "$free_kb" -gt 3000000 ] || die "less than 3 GiB free in $WORK"

install_deps() {
  local sudo=""; [ "$(id -u)" -eq 0 ] || sudo="sudo"
  case "${DEPS:-auto}" in
    skip) return 0 ;;
    auto) if command -v pacman >/dev/null; then DEPS=pacman; elif command -v dnf >/dev/null; then DEPS=dnf; else die "no pacman or dnf found: install the build dependencies yourself and use DEPS=skip"; fi ;;
  esac
  case "$DEPS" in
    pacman) $sudo pacman -S --needed --noconfirm base-devel meson ninja python-mako python-packaging \
      python-yaml python-ply glslang bison flex expat libdrm libglvnd libdisplay-info spirv-tools \
      systemd-libs vulkan-icd-loader wayland wayland-protocols zlib zstd xorgproto libx11 libxcb \
      libxext libxshmfence libxxf86vm libxrandr xcb-util-keysyms ;;
    dnf) $sudo dnf -y install gcc gcc-c++ patch curl tar gzip xz which findutils meson ninja-build \
      python3-mako python3-pyyaml python3-ply python3-packaging glslang bison flex expat-devel \
      libdrm-devel libdisplay-info-devel spirv-tools-devel systemd-devel vulkan-loader-devel \
      wayland-devel wayland-protocols-devel zlib-devel libzstd-devel xorg-x11-proto-devel libX11-devel \
      libxcb-devel libXext-devel libxshmfence-devel libXxf86vm-devel libXrandr-devel xcb-util-keysyms-devel ;;
    *) die "DEPS must be auto, pacman, dnf or skip" ;;
  esac
}
if [ -z "${DRY_RUN:-}" ]; then
  say "installing build dependencies"
  install_deps
fi

say "downloading Mesa $MESA_SHA"
tarball="$WORK/mesa.tar.gz"
if ! { [ -f "$tarball" ] && echo "$MESA_SHA256  $tarball" | sha256sum --check --status; }; then
  curl --fail --location --retry 3 "$MESA_URL" --output "$tarball"
  echo "$MESA_SHA256  $tarball" | sha256sum --check --status --strict || die "checksum mismatch for the Mesa tarball"
fi
echo "checksum OK"

src="$WORK/src"
rm -rf "$src" && mkdir -p "$src"
tar xf "$tarball" -C "$src" --strip-components=1

say "applying patches (base $BASE, set $PATCH_SET): ${#patches[@]} files"
for p in "${patches[@]}"; do
  printf '  %s ... ' "$(basename "$p")"
  if out=$(patch -d "$src" -p1 --fuzz=0 --forward --no-backup-if-mismatch < "$p" 2>&1); then
    echo ok
  else
    echo FAILED
    echo "$out" | head -20
    die "patch $(basename "$p") does not apply. Send me this output. (Try the default BASE=armada, or PATCH_SET=armada: the whole series in Armada's order.)"
  fi
done
echo "all patches apply cleanly"
if [ "${TUNABLES:-1}" = 1 ]; then
  say "adding runtime tunables for the GMEM/sysmem autotune heuristic (TUNABLES=0 to skip)"
  python3 - "$src/src/freedreno/vulkan/tu_autotune.cc" <<'PY'
import os, re, sys
path = sys.argv[1]
s = open(path).read()
# (environment variable, helper name, regex: group 1 = text before the number, group 2 = the default, group 3 = text after)
specs = [
    ("TU_AUTOTUNE_BW_MULT",    "banty_bw_mult",    r"(gmem_bandwidth \* )(\d+)( \+ total_draw_call_bandwidth)"),
    ("TU_AUTOTUNE_SMALL_RP",   "banty_small_rp",   r"(rp_state->drawcall_count < )(\d+)( &&)"),
    ("TU_AUTOTUNE_BIG_GMEM_DC", "banty_big_gmem_dc", r"(config\.test\(mod_flag::BIG_GMEM\) && rp_state->drawcall_count >= )(\d+)(\))"),
    ("TU_AUTOTUNE_DRAWCALLS",  "banty_drawcalls",  r"(drawcall_count\s*>\s*)(\d+)(\))"),   # older Mesa versions
]
helper = """
/* Banty tunables: override autotune thresholds while testing. Lookup order: environment variable,
 * then a line NAME=value in ~/.config/banty-turnip.conf, then the built-in default. */
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
static inline unsigned banty_lookup_uint(const char *name, unsigned def) {
   const char *v = getenv(name);
   if (v && *v)
      return (unsigned)strtoul(v, NULL, 10);
   const char *home = getenv("HOME");
   if (home && *home) {
      char path[512];
      snprintf(path, sizeof(path), "%s/.config/banty-turnip.conf", home);
      FILE *f = fopen(path, "r");
      if (f) {
         char line[128];
         size_t n = strlen(name);
         while (fgets(line, sizeof(line), f)) {
            if (strncmp(line, name, n) == 0 && line[n] == '=') {
               def = (unsigned)strtoul(line + n + 1, NULL, 10);
               break;
            }
         }
         fclose(f);
      }
   }
   return def;
}
static inline unsigned banty_env_uint(const char *name, unsigned def) {
   unsigned value = banty_lookup_uint(name, def);
   mesa_logi("banty-turnip: %s=%u (built-in default %u)", name, value, def);
   return value;
}
"""
added = []
for env, fn, rx in specs:
    m = re.search(rx, s)
    if not m:
        continue
    default = os.environ.get("BANTY_" + env[len("TU_AUTOTUNE_"):], m.group(2))   # build-time override of the default
    helper += 'static inline unsigned %s() { static const unsigned v = banty_env_uint("%s", %s); return v; }\n' % (fn, env, default)
    s = s[:m.start()] + m.group(1) + fn + "()" + m.group(3) + s[m.end():]
    added.append("%s (default %s%s)" % (env, default, "" if default == m.group(2) else ", source value %s" % m.group(2)))
if not added:
    print("  WARNING: no known autotune anchors in this Mesa version - tunables skipped")
    sys.exit(0)
# insert after the last #include of the file header (first 100 lines)
ends = [m.end() for m in re.finditer(r"^#include[^\n]*\n", s, re.M) if s.count("\n", 0, m.start()) < 100]
if not ends:
    print("  WARNING: no #include found - tunables skipped"); sys.exit(0)
s = s[:ends[-1]] + helper + s[ends[-1]:]
open(path, "w").write(s)
print("  tunables added:")
for a in added:
    print("    " + a)
PY
fi

[ -z "${DRY_RUN:-}" ] || { say "DRY_RUN finished: nothing was built or installed"; exit 0; }

say "configuring (Turnip only, same options as Pocknix's own turnip package)"
export CFLAGS="-${OPT:-O2} $TUNE" CXXFLAGS="-${OPT:-O2} $TUNE"
meson setup "$src/build" "$src" --prefix=/usr --buildtype=plain -Db_ndebug=true \
  -Dplatforms=x11,wayland -Dglx=disabled -Degl=disabled -Dgbm=disabled -Dopengl=false \
  -Dgles1=disabled -Dgles2=disabled -Dgallium-drivers= -Dvulkan-drivers=freedreno \
  -Dfreedreno-kmds=msm -Dvulkan-layers= -Dllvm=disabled -Dshader-cache=enabled \
  -Dandroid-libbacktrace=disabled -Dlibunwind=disabled -Dvalgrind=disabled -Dbuild-tests=false ${MESON_EXTRA:-}

say "building with $JOBS jobs (expect roughly 30-90 minutes; it is safe to leave it running)"
ninja -C "$src/build" -j "$JOBS"

lib="$src/build/src/freedreno/vulkan/libvulkan_freedreno.so"
[ -f "$lib" ] || die "build finished but $lib is missing"

say "checking the library"
if ldd -r "$lib" 2>&1 | grep -E "not found|undefined symbol"; then die "the library has unresolved dependencies"; fi
echo "no unresolved dependencies"

say "installing to $OUT"
mkdir -p "$OUT"
install -m 0755 "$lib" "$OUT/libvulkan_freedreno.so"
ver=$(tr -d '[:space:]' < "$src/VERSION")
printf '{"schemaVersion": 1, "name": "Banty Turnip (%s)", "author": "Banty (patches from Armada and Mesa contributors)", "packageVersion": "0.2.0", "libc": "glibc", "mesaVersion": "%s", "mesaCommit": "%s"}\n' \
  "$NAME" "$ver" "$MESA_SHA" > "$OUT/meta.json"
ls -l "$OUT"

cat <<MSG

Done. Next:
  1. Open Pocknix Control -> pick a game -> Mesa Version -> "Banty Turnip ($NAME)" (reopen the app if it is not listed yet)
  2. Start the game. If it does not start, set Mesa Version back to the default - nothing else was changed.
  3. Remove it completely with:  rm -rf "$OUT"
MSG

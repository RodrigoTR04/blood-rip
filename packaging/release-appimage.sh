#!/bin/sh
# Builds a release AppImage from the current commit.
#
#   packaging/release-appimage.sh [--output DIR] [--skip-tests]
#
# The build runs in a temporary copy of the committed files, so local changes
# and leftovers never end up in a release. It writes
# blood-rip-VERSION-ARCH.AppImage and its .sha256 to DIR (default: dist).
# Without the tag vVERSION on the commit, the name has the commit's hash too.
#
# APPIMAGETOOL and APPIMAGE_RUNTIME use local files instead of the pinned
# downloads, which are kept in the cache directory.
set -eu
unset CDPATH

tool_version=1.9.1
runtime_version=20251108

die() { echo "error: $*" >&2; exit 1; }
step() { echo "==> $*"; }

output=dist
tests=yes
while [ $# -gt 0 ]; do
	case $1 in
		--output) [ $# -ge 2 ] || die "--output needs a directory"; output=$2; shift ;;
		--output=*) output=${1#*=} ;;
		--skip-tests) tests=no ;;
		-h|--help) sed -n '2,/^set /{/^set /d;s/^# \{0,1\}//;p;}' "$0"; exit 0 ;;
		*) die "unknown option $1, see --help" ;;
	esac
	shift
done
[ -n "$output" ] || die "--output needs a directory"

for command in git tar blood clang curl unzip sha256sum realpath objdump readelf timeout; do
	command -v "$command" >/dev/null 2>&1 || die "$command is not installed"
done

# tools/setup.sh fetches wgpu-native for this processor only.
arch=$(uname -m)
[ "$arch" = x86_64 ] || die "releases can only be built on x86_64, not on $arch"
tool_sum=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
runtime_sum=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d

mkdir -p -- "$output"
output=$(cd -- "$output" && pwd)
# The build changes the folder, so relative names have to be resolved here.
if [ -n "${APPIMAGETOOL:-}" ]; then APPIMAGETOOL=$(realpath -- "$APPIMAGETOOL"); fi
if [ -n "${APPIMAGE_RUNTIME:-}" ]; then APPIMAGE_RUNTIME=$(realpath -- "$APPIMAGE_RUNTIME"); fi
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
git rev-parse --verify -q HEAD >/dev/null || die "$root is not a git checkout"
head=$(git rev-parse HEAD)
commit=$(git rev-parse --short "$head")
[ -z "$(git status --porcelain)" ] || echo "note: uncommitted changes are not part of this build" >&2

work=$(mktemp -d "${TMPDIR:-/var/tmp}/blood-rip-release.XXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
# The compiler and the unpacked AppImages leave files behind, too.
mkdir "$work/tmp"
export TMPDIR="$work/tmp"
source="$work/source"
mkdir "$source"
git archive -o "$work/source.tar" "$head"
tar -xf "$work/source.tar" -C "$source"
cd "$source"

version=$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' rip/rip.blood)
case $version in ''|*[!0-9A-Za-z.+-]*) die "no usable version in rip/rip.blood" ;; esac
if git -C "$root" tag --points-at "$head" | grep -Fxq "v$version"; then
	name="blood-rip-$version-$arch.AppImage"
else
	name="blood-rip-$version-g$commit-$arch.AppImage"
	echo "note: this commit is not tagged v$version" >&2
fi
step "Building $name"

# fetch FILE SUM URL: a pinned download, checked every time it is used.
cache="${XDG_CACHE_HOME:-$HOME/.cache}/blood-rip-release"
fetch() {
	if ! printf '%s  %s\n' "$2" "$cache/$1" | sha256sum -c --status 2>/dev/null; then
		step "Downloading $1"
		mkdir -p "$cache"
		curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 -o "$work/download" "$3"
		printf '%s  %s\n' "$2" "$work/download" | sha256sum -c --status || die "$1 does not match its checksum"
		mv "$work/download" "$cache/$1"
	fi
}
releases=https://github.com/AppImage
if [ -z "${APPIMAGETOOL:-}" ]; then
	file="appimagetool-$tool_version-$arch.AppImage"
	fetch "$file" "$tool_sum" "$releases/appimagetool/releases/download/$tool_version/appimagetool-$arch.AppImage"
	APPIMAGETOOL="$work/appimagetool"
	install -m755 "$cache/$file" "$APPIMAGETOOL"
fi
if [ -z "${APPIMAGE_RUNTIME:-}" ]; then
	file="runtime-$runtime_version-$arch"
	fetch "$file" "$runtime_sum" "$releases/type2-runtime/releases/download/$runtime_version/runtime-$arch"
	APPIMAGE_RUNTIME="$cache/$file"
fi

step "Fetching the build dependencies"
tools/setup.sh

# Blood targets recent processors unless told otherwise. A release has to run
# on any of them.
export BLOOD_CPU=generic
export BLOOD_CC="$source/tools/wgpu-clang"
SOURCE_DATE_EPOCH=$(git -C "$root" log -1 --format=%ct "$head")
export SOURCE_DATE_EPOCH

if [ "$tests" = yes ]; then
	step "Testing"
	blood test rip app --timeout 60
fi

step "Compiling"
# The program looks for wgpu-native in the AppImage, not in this temporary copy.
WGPU_RPATH='$ORIGIN/../lib' blood build app.main -o "$work/blood-rip"
readelf -d "$work/blood-rip" | grep -q 'RUNPATH.*\[$ORIGIN/../lib[]:]' || die "the program does not look for its library in the AppImage"

step "Packaging"
app="$work/AppDir"
install -Dm755 "$work/blood-rip" "$app/usr/bin/blood-rip"
install -Dm755 .deps/wgpu-native/lib/libwgpu_native.so "$app/usr/lib/libwgpu_native.so"
install -Dm644 packaging/blood-rip.desktop "$app/usr/share/applications/blood-rip.desktop"
install -Dm644 packaging/blood-rip.svg "$app/usr/share/icons/hicolor/scalable/apps/blood-rip.svg"
install -Dm644 LICENSE "$app/usr/share/licenses/blood-rip/LICENSE"
install -Dm644 .deps/blood/LICENSE "$app/usr/share/licenses/blood-rip/LICENSE.blood"
install -Dm644 packaging/LICENSE.wgpu-native "$app/usr/share/licenses/blood-rip/LICENSE.wgpu-native"
cp packaging/blood-rip.desktop packaging/blood-rip.svg "$app/"
ln -s usr/bin/blood-rip "$app/AppRun"
# Without -no-xattrs the security labels of this machine end up in the file.
# The tools are AppImages themselves. Unpacking them works without FUSE.
APPIMAGE_EXTRACT_AND_RUN=1 ARCH=$arch VERSION=$version "$APPIMAGETOOL" --no-appstream \
	--mksquashfs-opt -no-xattrs \
	--runtime-file "$APPIMAGE_RUNTIME" "$app" "$work/$name" >"$work/log" 2>&1 || { cat "$work/log" >&2; die "appimagetool failed"; }

step "Trying it out"
chmod 755 "$work/$name"
# Another folder and no build copy, so that a path into it can't go unnoticed.
mv "$source" "$work/unused"
said=$(cd / && APPIMAGE_EXTRACT_AND_RUN=1 timeout 60 "$work/$name" --version) || die "the AppImage does not run"
[ "$said" = "blood-rip $version" ] || die "the AppImage says \"$said\" instead of \"blood-rip $version\""
glibc=$(objdump -T "$app/usr/bin/blood-rip" "$app/usr/lib/libwgpu_native.so" | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1)
[ -n "$glibc" ] || die "could not tell which glibc the program needs"

(cd "$work" && sha256sum "$name" >"$name.sha256")
mv "$work/$name" "$work/$name.sha256" "$output/"
step "Done"
echo "$output/$name"
echo "Needs glibc ${glibc#GLIBC_} or newer, Vulkan, and the libraries of a Linux desktop on the user's system."

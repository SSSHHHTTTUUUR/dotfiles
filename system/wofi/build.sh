#!/usr/bin/env bash
set -euo pipefail

source_dir=$(dirname "$(realpath "$0")")
version=1.5.3
target="$HOME/.local/libexec/dotfiles"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Use Fedora's signed source RPM. The generated upstream archive can change
# byte-for-byte even when the release tag stays the same.
dnf download --srpm --destdir="$work" "wofi-$version"
srpms=("$work"/wofi-"$version"-*.src.rpm)
rpmkeys --define '_pkgverify_level signature' --checksig "${srpms[0]}"
mkdir "$work/srpm" "$work/source"
rpm2cpio "${srpms[0]}" | (
    cd "$work/srpm"
    cpio --extract --quiet --no-absolute-filenames
)
archives=("$work/srpm"/*"$version"*.tar.*)
tar -xf "${archives[0]}" --strip-components=1 -C "$work/source"

patches=(expand-arrows style-priority ellipsize-labels uniform-rows delete-key)
for name in "${patches[@]}"; do
    git -C "$work/source" apply --whitespace=nowarn "$source_dir/patches/wofi-$name.patch"
done

meson setup --buildtype=release "$work/build" "$work/source"
meson compile -C "$work/build"
"$work/build/wofi" --version

mkdir -p "$target"
stage=$(mktemp -d "$target/.wofi-stage.XXXXXXXXXX")
trap 'rm -rf "$work" "$stage"' EXIT
install -m 755 "$work/build/wofi" "$stage/wofi"
mv -f "$stage/wofi" "$target/wofi"

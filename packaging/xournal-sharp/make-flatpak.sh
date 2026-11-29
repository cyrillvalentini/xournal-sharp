#!/bin/bash
# Builds the Xournal# Flatpak bundle from the committed state of this repository (uncommitted changes are not included),
# like make-rpm.sh.
# Needs flatpak and, from Flathub (for the user, no root needed):
#   flatpak install --user flathub org.flatpak.Builder org.gnome.Sdk//51 org.gnome.Platform//51
# The first run downloads and builds the libraries that are not in the GNOME runtime (poppler, qpdf, ...); later runs
# reuse them from the cache in ~/flatpakbuild.
# Result: ~/flatpakbuild/xournal-sharp-<version>.flatpak (install with: flatpak install --user <file>)
set -euo pipefail
cd "$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
manifest=packaging/xournal-sharp/flatpak/io.github.cyrillvalentini.XournalSharp.yml
app_id=io.github.cyrillvalentini.XournalSharp
outdir="${XOURNAL_SHARP_FLATPAK_OUTDIR:-$HOME/flatpakbuild}"
version=$(rpmspec -q --qf '%{version}\n' packaging/xournal-sharp/xournal-sharp.spec 2>/dev/null | head -1 | tr '~' '-' ||
          sed -n 's/^Version: *//p' packaging/xournal-sharp/xournal-sharp.spec | tr '~' '-')

grep -q -- "-DXOURNALPP_VERSION=$version\$" "$manifest" ||
    { echo "Version $version of the spec is not the one in $manifest" >&2; exit 1; }

mkdir -p "$outdir"
flatpak run --filesystem="$outdir" --filesystem="$PWD" org.flatpak.Builder \
    --force-clean --ccache --state-dir="$outdir/state" --repo="$outdir/repo" \
    --default-branch=stable "$outdir/build" "$manifest"
flatpak build-bundle --runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo \
    "$outdir/repo" "$outdir/xournal-sharp-$version.flatpak" "$app_id" stable
ls -l "$outdir/xournal-sharp-$version.flatpak"

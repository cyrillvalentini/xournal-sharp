#!/bin/bash
# Builds the Xournal# Windows installer from a finished MSYS2 build (see .github/workflows/xournal-sharp-windows.yml).
# Based on windows-setup/package.sh of Xournal++, for GTK 4 / libadwaita:
# 1. Install the build into the setup folder
# 2. Copy the runtime dependencies (DLLs, GTK data, icons, translations)
# 3. Run NSIS to create the installer
# Usage: package.sh <build dir> <version>
set -euo pipefail

build_dir="$(cd "$1"; pwd)"
version="$2"
script_dir=$(dirname "$(readlink -f "$0")")
prefix=${MSYSTEM_PREFIX:-/ucrt64}
setup_dir="$build_dir/dist"
installer="$build_dir/xournal-sharp-$version-windows-setup.exe"
echo "Installing to $setup_dir and making installer $installer (MSYS2 prefix $prefix)"

rm -rf "$setup_dir" "$installer"
mkdir -p "$setup_dir/lib" "$setup_dir/share"

echo "copy installed files"
cmake --install "$build_dir" --prefix "$setup_dir"
# Linux desktop integration files are of no use on Windows
rm -rf "$setup_dir/share/applications" "$setup_dir/share/mime" "$setup_dir/share/metainfo" \
       "$setup_dir/share/thumbnailers" "$setup_dir/share/man"

# The executables keep their names (the wrapper starts "xournalpp" next to it), but the program is registered as
# xournal-sharp.exe, so that it does not take over the registry entries of an installed Xournal++
cp "$setup_dir/bin/xournalpp-wrapper.exe" "$setup_dir/bin/xournal-sharp.exe"

# Copies the MSYS2 DLLs a binary needs, following their own dependencies
declare -A copied
copy_dependencies() {
    local queue=("$@") i dll
    for ((i = 0; i < ${#queue[@]}; ++i)); do
        while IFS= read -r dll; do
            [[ -n ${copied[$dll]+x} ]] && continue
            copied[$dll]=1
            # Only bundle libraries from MSYS2, not Windows system DLLs
            if [[ -f "$prefix/bin/$dll" ]]; then
                cp "$prefix/bin/$dll" "$setup_dir/bin/"
                queue+=("$prefix/bin/$dll")
            fi
        done < <(objdump -p "${queue[$i]}" | sed -n 's/^\s*DLL Name: //p' | sort -u)
    done
}

echo "copy gdk-pixbuf loaders"
cp -r "$prefix/lib/gdk-pixbuf-2.0" "$setup_dir/lib/"
mapfile -d '' pixbuf_loaders < <(find "$setup_dir/lib/gdk-pixbuf-2.0" -type f -name "*.dll" -print0)

echo "copy libraries"
copy_dependencies "$setup_dir"/bin/*.exe "${pixbuf_loaders[@]}"

echo "copy helpers"
cp "$prefix"/bin/gspawn-win64-helper{,-console}.exe "$setup_dir/bin/"
cp "$prefix/bin/gdbus.exe" "$setup_dir/bin/"
copy_dependencies "$setup_dir/bin/gdbus.exe"

echo "copy shared data"
cp -r "$prefix/share/glib-2.0" "$setup_dir/share/"
glib-compile-schemas "$setup_dir/share/glib-2.0/schemas"
cp -r "$prefix/share/poppler" "$setup_dir/share/"
cp -r "$prefix/share/gtksourceview-5" "$setup_dir/share/"
mkdir -p "$setup_dir/share/icons"
for theme in Adwaita hicolor; do
    [ -d "$prefix/share/icons/$theme" ] && cp -r "$prefix/share/icons/$theme" "$setup_dir/share/icons/"
done
# Our own application icon, for the window and the About dialog
icon_id=io.github.cyrillvalentini.XournalSharp
install -Dm644 "$script_dir/../$icon_id.svg" "$setup_dir/share/icons/hicolor/scalable/apps/$icon_id.svg"
install -Dm644 "$script_dir/../$icon_id-symbolic.svg" "$setup_dir/share/icons/hicolor/symbolic/apps/$icon_id-symbolic.svg"
gtk4-update-icon-cache -q -t -f "$setup_dir/share/icons/hicolor" || true
gtk4-update-icon-cache -q -t -f "$setup_dir/share/icons/Adwaita" || true

echo "copy GTK / GLib translations"
for trans in "$build_dir"/po/*.gmo; do
    [ -f "$trans" ] || break
    locale=$(basename -s .gmo "$trans")
    locale_no_country=${locale%%_*}
    for f in glib20.mo gdk-pixbuf.mo gtk40.mo gtk40-properties.mo libadwaita.mo gtksourceview-5.mo; do
        for l in "$locale" "$locale_no_country"; do
            if [ -f "$prefix/share/locale/$l/LC_MESSAGES/$f" ]; then
                install -Dm644 "$prefix/share/locale/$l/LC_MESSAGES/$f" "$setup_dir/share/locale/$l/LC_MESSAGES/$f"
                break
            fi
        done
    done
done

echo "create installer"
makensis -NOCD \
    -DXOURNALPP_VERSION="$version" \
    -DSETUP_DIR="$(cygpath -w "$setup_dir")" \
    -DOUTPUT_INSTALLER_FILE="$(cygpath -w "$installer")" \
    -DSCRIPT_DIR="$(cygpath -w "$script_dir")" \
    -DLICENSE_FILE="$(cygpath -w "$script_dir/../../../LICENSE")" \
    "$(cygpath -w "$script_dir/xournal-sharp.nsi")"
ls -l "$installer"

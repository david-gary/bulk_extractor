#!/bin/bash
# In a container where bulk_extractor was built as a package and installed: compare the license texts in
# the package, and the installed ones, with those in the source tree ($1).
set -euo pipefail
tree=$1
unpacked=$(mktemp -d)
if command -v dpkg-deb > /dev/null; then
    package=$(ls /bulk-extractor_*_*.deb | grep -v dbgsym)
    dpkg-deb -I "$package" | sed -n '/Package:/,$p'
    echo "--- files"; dpkg-deb -c "$package"
    dpkg-deb -x "$package" "$unpacked"
    textdir=/usr/share/doc/bulk_extractor
else
    package=
    for file in /artifacts/bulk_extractor-*.rpm; do
        case "$(rpm -qp --qf '%{NAME}|%{SOURCERPM}' "$file")" in
            "bulk_extractor|(none)") ;;         # the source package
            "bulk_extractor|"*) package=$file ;;
        esac
    done
    test -n "$package"
    rpm -qpi "$package"
    echo "--- files"; rpm -qpl "$package"
    license_files=$(rpm -qp --licensefiles "$package")
    echo "--- license files"; echo "$license_files"
    doc_files=$(rpm -qpd "$package")
    echo "--- documentation files"; echo "$doc_files"
    echo "--- documentation left out here: macro '$(rpm --eval '%{?_excludedocs}')'," \
        "$(grep -hsiE 'tsflags|excludedocs' /etc/dnf/dnf.conf /usr/share/dnf5/libdnf.conf.d/* /etc/zypp/zypp.conf || echo 'nothing in dnf or zypp')"
    if command -v cpio > /dev/null; then
        (cd "$unpacked" && rpm2cpio "$package" | cpio -idm --quiet)
    else
        rpm2archive - < "$package" | tar -xzf - -C "$unpacked"
    fi
    textdir=/usr/share/licenses/bulk_extractor
    rpm -qp --qf '%{LICENSE}\n' "$package" | grep -q ' AND BSD-3-Clause$'
    docdir=$(rpm --eval '%{_defaultdocdir}')/bulk_extractor
    for doc in ChangeLog README.md COPYING; do  # from the spec's %doc line
        cmp "$tree/$doc" "$unpacked$docdir/$doc"
    done
fi
echo "--- comparing $textdir with the source tree"
count=0
for text in LICENSE.md $(cd "$tree" && echo licenses/*) src/third_party/lzfse/LICENSE; do
    for root in "$unpacked" ""; do              # in the package, and installed
        if [ -e "$root$textdir/$text" ]; then
            cmp "$tree/$text" "$root$textdir/$text"
        else                                    # debhelper compresses documents over 4 KiB
            gzip -dc "$root$textdir/$text.gz" | cmp "$tree/$text" -
        fi
    done
    if ! command -v dpkg-deb > /dev/null; then
        grep -qxF "$textdir/$text" <<< "$license_files"
        if grep -qxF "$textdir/$text" <<< "$doc_files"; then echo "$text is marked as documentation too"; exit 1; fi
    fi
    count=$((count + 1))
    echo "same: $text"
done
test "$count" -eq 8
grep -q 'Apple Inc' "$textdir/src/third_party/lzfse/LICENSE"
echo "all $count license texts are in the package and installed"

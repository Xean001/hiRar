#!/bin/zsh
# Installs two Finder context-menu services (WinRAR-style):
#   - "Extraer aquí"                    -> extracts next to the archive
#   - "Extraer en carpeta con su nombre" -> extracts into <archive-name>/
# They appear when right-clicking archive files in Finder.
set -euo pipefail

SERVICES_DIR="$HOME/Library/Services"
mkdir -p "$SERVICES_DIR"

# Shell snippet each service runs. $dest_expr computes the destination.
make_workflow() {
    local name="$1" dest_expr="$2" ok_msg="$3"
    local wf="$SERVICES_DIR/$name.workflow"
    rm -rf "$wf"
    mkdir -p "$wf/Contents"

    # NOTE: don't name any variable "status" — it's read-only in zsh.
    local script='BIN="/Applications/hiRar.app/Contents/MacOS/hiRar"
[[ -x "$BIN" ]] || BIN="'"$HOME"'/Downloads/aaaea/Descomprimir/hiRar.app/Contents/MacOS/hiRar"
rc=0
for f in "$@"; do
  dest='"$dest_expr"'
  if "$BIN" --extract "$f" "$dest" >/dev/null 2>&1; then
    osascript -e "display notification \"'"$ok_msg"'\" with title \"hiRar\"" >/dev/null 2>&1 || true
  else
    rc=1
    osascript -e "display notification \"Error al extraer $(basename \"$f\")\" with title \"hiRar\"" >/dev/null 2>&1 || true
  fi
done
exit $rc'

    # XML-escape the script for embedding in the plist.
    local script_xml
    script_xml=$(print -r -- "$script" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')

    cat > "$wf/Contents/document.wflow" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>AMApplicationBuild</key><string>528</string>
    <key>AMApplicationVersion</key><string>2.10</string>
    <key>AMDocumentVersion</key><string>2</string>
    <key>actions</key>
    <array>
        <dict>
            <key>action</key>
            <dict>
                <key>AMAccepts</key>
                <dict>
                    <key>Container</key><string>List</string>
                    <key>Optional</key><true/>
                    <key>Types</key><array><string>com.apple.cocoa.string</string></array>
                </dict>
                <key>AMActionVersion</key><string>2.0.3</string>
                <key>AMProvides</key>
                <dict>
                    <key>Container</key><string>List</string>
                    <key>Types</key><array><string>com.apple.cocoa.string</string></array>
                </dict>
                <key>ActionBundlePath</key>
                <string>/System/Library/Automator/Run Shell Script.action</string>
                <key>ActionName</key><string>Run Shell Script</string>
                <key>ActionParameters</key>
                <dict>
                    <key>COMMAND_STRING</key>
                    <string>$script_xml</string>
                    <key>CheckedForUserDefaultShell</key><true/>
                    <key>inputMethod</key><integer>1</integer>
                    <key>shell</key><string>/bin/zsh</string>
                    <key>source</key><string></string>
                </dict>
                <key>BundleIdentifier</key><string>com.apple.RunShellScript</string>
                <key>CFBundleVersion</key><string>2.0.3</string>
                <key>CanShowSelectedItemsWhenRun</key><false/>
                <key>CanShowWhenRun</key><true/>
                <key>InputUUID</key><string>7A46D6C4-0000-0000-0000-00000000000A</string>
                <key>Keywords</key><array><string>Shell</string></array>
                <key>OutputUUID</key><string>7A46D6C4-0000-0000-0000-00000000000B</string>
                <key>UUID</key><string>7A46D6C4-0000-0000-0000-00000000000C</string>
                <key>isViewVisible</key><integer>1</integer>
            </dict>
        </dict>
    </array>
    <key>connectors</key><dict/>
    <key>workflowMetaData</key>
    <dict>
        <key>applicationBundleIDsByPath</key><dict/>
        <key>applicationPaths</key><array/>
        <key>inputTypeIdentifier</key><string>com.apple.Automator.fileSystemObject</string>
        <key>outputTypeIdentifier</key><string>com.apple.Automator.nothing</string>
        <key>presentationMode</key><integer>15</integer>
        <key>processesInput</key><integer>0</integer>
        <key>serviceApplicationBundleID</key><string>com.apple.finder</string>
        <key>serviceApplicationPath</key><string>/System/Library/CoreServices/Finder.app</string>
        <key>serviceInputTypeIdentifier</key><string>com.apple.Automator.fileSystemObject</string>
        <key>serviceOutputTypeIdentifier</key><string>com.apple.Automator.nothing</string>
        <key>serviceProcessesInput</key><integer>0</integer>
        <key>systemImageName</key><string>NSTouchBarDownloadTemplate</string>
        <key>useAutomaticInputType</key><integer>0</integer>
        <key>workflowTypeIdentifier</key><string>com.apple.Automator.servicesMenu</string>
    </dict>
</dict>
</plist>
EOF

    cat > "$wf/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$name</string>
    <key>NSServices</key>
    <array>
        <dict>
            <key>NSBackgroundColorName</key><string>background</string>
            <key>NSIconName</key><string>NSTouchBarDownloadTemplate</string>
            <key>NSMenuItem</key>
            <dict>
                <key>default</key><string>$name</string>
            </dict>
            <key>NSMessage</key><string>runWorkflowAsService</string>
            <key>NSRequiredContext</key>
            <dict>
                <key>NSApplicationIdentifier</key><string>com.apple.finder</string>
            </dict>
            <key>NSSendFileTypes</key>
            <array>
                <string>com.rarlab.rar-archive</string>
                <string>public.zip-archive</string>
                <string>org.7-zip.7-zip-archive</string>
                <string>public.tar-archive</string>
                <string>org.gnu.gnu-zip-archive</string>
                <string>org.gnu.gnu-zip-tar-archive</string>
                <string>public.bzip2-archive</string>
                <string>org.tukaani.xz-archive</string>
                <string>public.archive</string>
            </array>
            <key>NSSendTypes</key><array/>
        </dict>
    </array>
</dict>
</plist>
EOF

    echo "creado: $wf"
}

# "Extraer aquí": destination = the folder the archive is already in.
make_workflow "Extraer aquí" \
    '"$(dirname "$f")"' \
    'Extraído aquí: $(basename \"$f\")'

# "Extraer en carpeta con su nombre": destination = archive path without
# extension (x.tar.gz -> x), i.e. a folder named after the archive.
make_workflow "Extraer en carpeta con su nombre" \
    '"${f%.*}"; [[ "$dest" == *.tar ]] && dest="${dest%.tar}"' \
    'Extraído en carpeta: $(basename \"${f%.*}\")'

echo "==> Refrescando servicios del Finder…"
/System/Library/CoreServices/pbs -update 2>/dev/null || true

echo "Listo. Si no aparecen aún al hacer clic derecho, cierra sesión y vuelve a entrar."

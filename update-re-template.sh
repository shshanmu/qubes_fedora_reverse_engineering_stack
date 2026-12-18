#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Qubes OS Reverse Engineering Template (tpl-rev-eng) Update Script
# ==============================================================================

# 1. Route all network traffic through the Qubes Template UpdateProxy
export http_proxy="http://127.0.0.1:8082"
export https_proxy="http://127.0.0.1:8082"
export HTTP_PROXY="http://127.0.0.1:8082"
export HTTPS_PROXY="http://127.0.0.1:8082"

# Point uv to global /opt directories
export UV_TOOL_DIR="/opt/uv-tools"
export UV_TOOL_BIN_DIR="/usr/local/bin"
export UV_PYTHON_INSTALL_DIR="/opt/uv-python"
export UV_PYTHON_DOWNLOADS="automatic"

# Assemble hostnames dynamically to prevent URL mangling
GH_HOST="github."
GH_HOST+="com"
RAW_HOST="raw.githubusercontent."
RAW_HOST+="com"

get_gh_tag() {
    local repo="$1"
    local latest_url
    latest_url=$(curl -sIL -o /dev/null -w '%{url_effective}' "https://${GH_HOST}/${repo}/releases/latest")
    echo "${latest_url##*/}"
}

get_gh_asset() {
    local repo="$1"
    local regex="$2"
    local tag html href
    tag=$(get_gh_tag "$repo")
    html=$(curl -sL "https://${GH_HOST}/${repo}/releases/expanded_assets/${tag}")
    href=$(echo "$html" | grep -oE 'href="[^"]+"' | cut -d'"' -f2 | grep -iE "$regex" | head -n 1 || true)
    if [ -n "$href" ]; then
        if [[ "$href" == http* ]]; then
            echo "$href"
        else
            echo "https://${GH_HOST}${href}"
        fi
    fi
}

echo "============================================================"
echo "[1/8] Updating Fedora DNF Packages (incl. ImHex, GDB, R2)"
echo "============================================================"
dnf upgrade -y --refresh

echo "============================================================"
echo "[2/8] Updating System Python & Isolated uv Python 3.12 Tools"
echo "============================================================"
pip3 install --break-system-packages --upgrade \
    pwntools capstone unicorn pyelftools pefile || true

uv tool upgrade --all || true
chmod -R a+rX /opt/uv-tools /opt/uv-python

echo "============================================================"
echo "[3/8] Updating Pwndbg (/opt/pwndbg)"
echo "============================================================"
if [ -d "/opt/pwndbg/.git" ]; then
    cd /opt/pwndbg
    OLD_REV=$(git rev-parse HEAD)
    git pull --ff-only
    NEW_REV=$(git rev-parse HEAD)
    if [ "$OLD_REV" != "$NEW_REV" ]; then
        echo " -> Pwndbg updated ($OLD_REV -> $NEW_REV), running setup.sh..."
        ./setup.sh
    else
        echo " -> Pwndbg already up to date."
    fi
    cd /
fi

echo "============================================================"
echo "[4/8] Checking & Updating Ghidra (/opt/ghidra)"
echo "============================================================"
CURRENT_GHIDRA=$(grep -m1 'application.version=' /opt/ghidra/Ghidra/application.properties 2>/dev/null | cut -d= -f2 || echo "none")
LATEST_GHIDRA_TAG=$(get_gh_tag "NationalSecurityAgency/ghidra")

if [[ "$LATEST_GHIDRA_TAG" != *"$CURRENT_GHIDRA"* ]] || [ "$CURRENT_GHIDRA" == "none" ]; then
    GHIDRA_URL=$(get_gh_asset "NationalSecurityAgency/ghidra" '\.zip$')
    if [ -n "$GHIDRA_URL" ]; then
        echo " -> Upgrading Ghidra ($CURRENT_GHIDRA -> $LATEST_GHIDRA_TAG)..."
        wget -q --show-progress "$GHIDRA_URL" -O /tmp/ghidra.zip
        rm -rf /opt/ghidra
        unzip -q /tmp/ghidra.zip -d /opt/
        mv /opt/ghidra_* /opt/ghidra
        rm -f /tmp/ghidra.zip
        ln -sf /opt/ghidra/ghidraRun /usr/local/bin/ghidra
    fi
else
    echo " -> Ghidra is already at the latest version ($CURRENT_GHIDRA)."
fi

echo "============================================================"
echo "[5/8] Updating AppImages (Cutter, Detect It Easy, ILSpy)"
echo "============================================================"
CUTTER_URL=$(get_gh_asset "rizinorg/cutter" 'Cutter-v.*-Linux-x86_64\.AppImage$')
if [ -n "$CUTTER_URL" ]; then
    echo " -> Updating Cutter AppImage..."
    wget -q --show-progress "$CUTTER_URL" -O /opt/cutter/Cutter.AppImage.new
    mv /opt/cutter/Cutter.AppImage.new /opt/cutter/Cutter.AppImage
    chmod 0755 /opt/cutter/Cutter.AppImage
fi

DIE_URL=$(get_gh_asset "horsicq/DIE-engine" 'Detect_It_Easy.*x86_64\.AppImage$')
if [ -n "$DIE_URL" ]; then
    echo " -> Updating Detect It Easy AppImage..."
    wget -q --show-progress "$DIE_URL" -O /opt/die/DiE.AppImage.new
    mv /opt/die/DiE.AppImage.new /opt/die/DiE.AppImage
    chmod 0755 /opt/die/DiE.AppImage
fi

ILSPY_URL=$(get_gh_asset "icsharpcode/ILSpy" 'x86_64\.AppImage$')
if [ -n "$ILSPY_URL" ]; then
    echo " -> Updating ILSpy AppImage..."
    wget -q --show-progress "$ILSPY_URL" -O /opt/ilspy/ILSpy.AppImage.new
    mv /opt/ilspy/ILSpy.AppImage.new /opt/ilspy/ILSpy.AppImage
    chmod 0755 /opt/ilspy/ILSpy.AppImage
fi

echo "============================================================"
echo "[6/8] Updating CyberChef, pdf-parser.py, CFR, & box-js"
echo "============================================================"
CC_URL=$(get_gh_asset "gchq/CyberChef" '\.zip$')
if [ -n "$CC_URL" ]; then
    wget -q --show-progress "$CC_URL" -O /tmp/cyberchef.zip
    rm -rf /opt/cyberchef && mkdir -p /opt/cyberchef
    unzip -q /tmp/cyberchef.zip -d /opt/cyberchef
    rm -f /tmp/cyberchef.zip
    CC_HTML=$(find /opt/cyberchef -maxdepth 2 -name "CyberChef*.html" | head -n 1)
    printf '#!/usr/bin/env bash\nxdg-open "%s" &\n' "$CC_HTML" > /usr/local/bin/cyberchef
    chmod 0755 /usr/local/bin/cyberchef
fi

curl -sL "https://${RAW_HOST}/DidierStevens/DidierStevensSuite/master/pdf-parser.py" -o /opt/didier-stevens/pdf-parser.py
chmod 0755 /opt/didier-stevens/pdf-parser.py

CFR_URL=$(get_gh_asset "leibnitz27/cfr" '\.jar$')
if [ -n "$CFR_URL" ]; then
    wget -q "$CFR_URL" -O /opt/cfr/cfr.jar
fi

command -v npm >/dev/null 2>&1 && npm update -g box-js || true

echo "============================================================"
echo "[7/8] Updating ilspycmd & PowerShell (pwsh)"
echo "============================================================"
if command -v dotnet >/dev/null 2>&1 && [ -d "/opt/ilspy/cli" ]; then
    DOTNET_ROOT=$(dirname "$(readlink -f "$(command -v dotnet)")")
    export DOTNET_ROOT
    dotnet tool update ilspycmd --tool-path /opt/ilspy/cli || true
    chmod -R a+rX /opt/ilspy/cli
    chmod 0755 /opt/ilspy/cli/ilspycmd
fi

PWSH_TAG=$(get_gh_tag "PowerShell/PowerShell")
PWSH_VER="${PWSH_TAG#v}"
CURRENT_PWSH=$(pwsh --version 2>/dev/null | awk '{print $2}' || echo "none")
if [ "$PWSH_VER" != "$CURRENT_PWSH" ]; then
    PWSH_URL="https://${GH_HOST}/PowerShell/PowerShell/releases/download/${PWSH_TAG}/powershell-${PWSH_VER}-linux-x64.tar.gz"
    echo " -> Upgrading PowerShell ($CURRENT_PWSH -> $PWSH_VER)..."
    wget -q --show-progress "$PWSH_URL" -O /tmp/powershell.tar.gz
    rm -rf /opt/microsoft/powershell && mkdir -p /opt/microsoft/powershell
    tar -xzf /tmp/powershell.tar.gz -C /opt/microsoft/powershell
    rm -f /tmp/powershell.tar.gz
    chmod 0755 /opt/microsoft/powershell/pwsh
    ln -sf /opt/microsoft/powershell/pwsh /usr/local/bin/pwsh
else
    echo " -> PowerShell is already at the latest version ($CURRENT_PWSH)."
fi

echo "============================================================"
echo "[8/8] Enforcing Permissions & Cleaning Caches"
echo "============================================================"
chown -R root:root /opt /usr/local/bin /usr/local/share/powershell
update-desktop-database /usr/share/applications/ || true
dnf clean all

echo "[+] Update complete! Shut down tpl-rev-eng when finished."

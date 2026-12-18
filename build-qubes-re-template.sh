#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Qubes OS Fedora 45 GNOME Reverse Engineering Template Master Build Script
# ==============================================================================

# 1. Route all network traffic through the Qubes Template UpdateProxy
export http_proxy="http://127.0.0.1:8082"
export https_proxy="http://127.0.0.1:8082"
export HTTP_PROXY="http://127.0.0.1:8082"
export HTTPS_PROXY="http://127.0.0.1:8082"

# Put uv tools and Python 3.12 globally in /opt and /usr/local/bin for all AppVMs
export UV_TOOL_DIR="/opt/uv-tools"
export UV_TOOL_BIN_DIR="/usr/local/bin"
export UV_PYTHON_INSTALL_DIR="/opt/uv-python"
export UV_PYTHON_DOWNLOADS="automatic"

# Assemble hostnames dynamically to prevent URL mangling
GH_HOST="github."
GH_HOST+="com"
RAW_HOST="raw.githubusercontent."
RAW_HOST+="com"
INETSIM_HOST="www.inetsim."
INETSIM_HOST+="org"

# Helper to fetch latest GitHub release asset URL without API rate limits
get_gh_asset() {
    local repo="$1"
    local regex="$2"
    local latest_url tag html href
    latest_url=$(curl -sIL -o /dev/null -w '%{url_effective}' "https://${GH_HOST}/${repo}/releases/latest")
    tag="${latest_url##*/}"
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
echo "[1/11] Debloating Fedora 45 GNOME Desktop Apps"
echo "============================================================"
dnf remove -y \
    libreoffice\* \
    showtime totem \
    decibels rhythmbox \
    snapshot cheese \
    shotwell simple-scan \
    gnome-boxes gnome-maps gnome-weather gnome-clocks \
    gnome-contacts gnome-calendar gnome-connections \
    gnome-tour gnome-characters gnome-font-viewer \
    gnome-calculator \
    gnome-logs gnome-system-monitor gnome-disk-utility \
    baobab evince loupe eog yelp \
    mediawriter transmission\* thunderbird\* \
    malcontent malcontent-control malcontent-ui-libs || true

dnf autoremove -y

echo "============================================================"
echo "[2/11] Masking Unnecessary GNOME & System Background Services"
echo "============================================================"
USER_SERVICES=(
    "localsearch-3.service"
    "tinysparql-xdg-portal-3.service"
    "tracker-miner-fs-3.service"
    "tracker-extract-3.service"
    "tracker-writeback-3.service"
    "gnome-software.service"
    "evolution-addressbook-factory.service"
    "evolution-calendar-factory.service"
    "evolution-source-registry.service"
    "org.gnome.SettingsDaemon.Housekeeping.service"
    "org.gnome.SettingsDaemon.Sharing.service"
    "org.gnome.SettingsDaemon.PrintNotifications.service"
    "org.gnome.SettingsDaemon.Smartcard.service"
    "org.gnome.SettingsDaemon.Wacom.service"
)
for svc in "${USER_SERVICES[@]}"; do
    systemctl --global mask "$svc" 2>/dev/null || true
done
rm -f /etc/xdg/autostart/org.gnome.Software.desktop

SYS_SERVICES=(
    "packagekit.service"
    "packagekit-offline-update.service"
    "cups.service"
    "cups.socket"
    "cups.path"
    "bluetooth.service"
    "ModemManager.service"
    "avahi-daemon.service"
    "avahi-daemon.socket"
    "abrtd.service"
    "abrt-oops.service"
    "abrt-xorg.service"
    "geoclue.service"
    "switcheroo-control.service"
    "thermald.service"
)
for svc in "${SYS_SERVICES[@]}"; do
    systemctl disable --now "$svc" 2>/dev/null || true
    systemctl mask "$svc" 2>/dev/null || true
done

echo "============================================================"
echo "[3/11] Installing Base DNF RE, Forensic, & Build Packages"
echo "============================================================"
dnf upgrade -y
dnf install -y --skip-unavailable \
    git curl wget unzip jq uv fuse fuse-libs \
    gcc gcc-c++ make cmake autoconf automake libtool flex pkgconf-pkg-config \
    gdb binutils elfutils strace ltrace patchelf upx binwalk \
    radare2 radare2-devel \
    wireshark tcpdump nmap iptables openssl \
    yara yara-devel perl-Image-ExifTool ssdeep ssdeep-devel \
    clamav clamav-update p7zip p7zip-plugins \
    qemu-user-static wine \
    jadx apktool \
    nodejs npm \
    python3 python3-pip python3-devel python3-virtualenv \
    java-latest-openjdk java-latest-openjdk-devel \
    capstone-devel unicorn-devel boost-devel graphviz-devel double-conversion-devel \
    qt6-qtbase-devel qt6-qtsvg-devel qt6-qt5compat-devel qt6-qttools-devel \
    abseil-cpp-devel expat-devel libgcrypt-devel libgpg-error-devel re2-devel openssl-devel zlib-devel \
    perl perl-Net-Server perl-Net-DNS perl-IPC-Shareable perl-Digest-SHA perl-IO-Socket-SSL \
    libicu openssl-libs krb5-libs zlib

echo "============================================================"
echo "[4/11] Installing Python 3.15 & Isolated Python 3.12 RE Tools"
echo "============================================================"
pip3 install --break-system-packages --upgrade \
    pwntools capstone unicorn pyelftools pefile

uv python install 3.12
UV_PY312_TOOLS=(
    "flare-capa"
    "flare-floss"
    "frida-tools"
    "qiling"
    "oletools"
    "xortool"
    "volatility3"
    "mitmproxy"
)
for pkg in "${UV_PY312_TOOLS[@]}"; do
    uv tool install --python 3.12 "$pkg" || echo "[!] Warning: Failed to install $pkg"
done
chmod -R a+rX /opt/uv-tools /opt/uv-python

echo "============================================================"
echo "[5/11] Installing Pwndbg & Configuring Offline GDB"
echo "============================================================"
rm -rf /opt/pwndbg
git clone "https://${GH_HOST}/pwndbg/pwndbg.git" /opt/pwndbg
cd /opt/pwndbg
./setup.sh

grep -q "/opt/pwndbg/gdbinit.py" /etc/gdbinit 2>/dev/null || echo "source /opt/pwndbg/gdbinit.py" >> /etc/gdbinit
grep -q "PWNDBG_NO_AUTOUPDATE" /etc/environment 2>/dev/null || echo "PWNDBG_NO_AUTOUPDATE=1" >> /etc/environment

echo "============================================================"
echo "[6/11] Installing Ghidra & ImHex"
echo "============================================================"
GHIDRA_URL=$(get_gh_asset "NationalSecurityAgency/ghidra" '\.zip$')
if [ -n "$GHIDRA_URL" ]; then
    wget -q --show-progress "$GHIDRA_URL" -O /tmp/ghidra.zip
    rm -rf /opt/ghidra
    unzip -q /tmp/ghidra.zip -d /opt/
    mv /opt/ghidra_* /opt/ghidra
    rm -f /tmp/ghidra.zip
    ln -sf /opt/ghidra/ghidraRun /usr/local/bin/ghidra
    cat << 'GHIDRA_DESKTOP' > /usr/share/applications/ghidra.desktop
[Desktop Entry]
Name=Ghidra
Comment=Software Reverse Engineering Suite
Exec=/opt/ghidra/ghidraRun
Icon=/opt/ghidra/support/ghidra.ico
Terminal=false
Type=Application
Categories=Development;Security;
StartupWMClass=ghidra-Ghidra
GHIDRA_DESKTOP
fi

dnf install -y imhex


echo "============================================================"
echo "[7/11] Installing INetSim (1.3.2 Tarball)"
echo "============================================================"
getent group inetsim >/dev/null || groupadd inetsim
wget -q --show-progress "https://${INETSIM_HOST}/downloads/inetsim-1.3.2.tar.gz" -O /tmp/inetsim.tar.gz
rm -rf /opt/inetsim && mkdir -p /opt/inetsim
tar -xzf /tmp/inetsim.tar.gz -C /opt/inetsim --strip-components=1
rm -f /tmp/inetsim.tar.gz
cd /opt/inetsim && ./setup.sh

cat << 'INETSIM_WRAP' > /usr/local/bin/inetsim
#!/usr/bin/env bash
cd /opt/inetsim || exit 1
exec ./inetsim "$@"
INETSIM_WRAP
chmod 0755 /usr/local/bin/inetsim

echo "============================================================"
echo "[8/11] Compiling EDB Debugger, Bulk Extractor, & pycdc"
echo "============================================================"
EDB_URL=$(get_gh_asset "eteran/edb-debugger" 'edb-debugger-.*\.tgz$')
if [ -n "$EDB_URL" ]; then
    wget -q --show-progress "$EDB_URL" -O /tmp/edb.tgz
    rm -rf /tmp/edb-src && mkdir -p /tmp/edb-src
    tar -xzf /tmp/edb.tgz -C /tmp/edb-src --strip-components=1
    rm -f /tmp/edb.tgz
    cmake -S /tmp/edb-src -B /tmp/edb-src/build -DCMAKE_INSTALL_PREFIX=/usr/local
    cmake --build /tmp/edb-src/build -j"$(nproc)"
    cmake --install /tmp/edb-src/build
    rm -rf /tmp/edb-src
    ldconfig
fi

rm -rf /tmp/bulk_extractor
git clone --recursive "https://${GH_HOST}/simsong/bulk_extractor.git" /tmp/bulk_extractor
cd /tmp/bulk_extractor
./bootstrap.sh
./configure --prefix=/usr/local --enable-libewf=no CXXFLAGS="-O2 -g -Wno-error=deprecated-declarations"
make -j"$(nproc)"
make install
cd / && rm -rf /tmp/bulk_extractor

rm -rf /tmp/pycdc
git clone "https://${GH_HOST}/zrax/pycdc.git" /tmp/pycdc
cmake -S /tmp/pycdc -B /tmp/pycdc/build
cmake --build /tmp/pycdc/build -j"$(nproc)"
cp /tmp/pycdc/build/pycdc /tmp/pycdc/build/pycdas /usr/local/bin/
chmod 0755 /usr/local/bin/pycdc /usr/local/bin/pycdas
rm -rf /tmp/pycdc

echo "============================================================"
echo "[9/11] Installing AppImages (Cutter, Detect It Easy, ILSpy)"
echo "============================================================"
CUTTER_URL=$(get_gh_asset "rizinorg/cutter" 'Cutter-v.*-Linux-x86_64\.AppImage$')
if [ -n "$CUTTER_URL" ]; then
    rm -rf /opt/cutter && mkdir -p /opt/cutter
    wget -q --show-progress "$CUTTER_URL" -O /opt/cutter/Cutter.AppImage
    chmod 0755 /opt/cutter/Cutter.AppImage
    printf '#!/usr/bin/env bash\nexport APPIMAGE_EXTRACT_AND_RUN=1\nexec /opt/cutter/Cutter.AppImage "$@"\n' > /usr/local/bin/cutter
    chmod 0755 /usr/local/bin/cutter
    cat << 'CUTTER_DESKTOP' > /usr/share/applications/cutter.desktop
[Desktop Entry]
Name=Cutter
Comment=Reverse Engineering Platform powered by Rizin
Exec=/usr/local/bin/cutter %F
Icon=utilities-terminal
Terminal=false
Type=Application
Categories=Development;Security;
StartupWMClass=Cutter
CUTTER_DESKTOP
fi
DIE_URL=$(get_gh_asset "horsicq/DIE-engine" 'Detect_It_Easy.*x86_64.AppImage$')
if [ -n "$DIE_URL" ]; then
rm -rf /opt/die && mkdir -p /opt/die
wget -q --show-progress "$DIE_URL" -O /opt/die/DiE.AppImage
chmod 0755 /opt/die/DiE.AppImage
printf '#!/usr/bin/env bash\nexport APPIMAGE_EXTRACT_AND_RUN=1\nexec /opt/die/DiE.AppImage "$@"\n' > /usr/local/bin/die
chmod 0755 /usr/local/bin/die
ln -sf /usr/local/bin/die /usr/local/bin/diec
fi
ILSPY_URL=$(get_gh_asset "icsharpcode/ILSpy" 'x86_64.AppImage$')
if [ -n "$ILSPY_URL" ]; then
rm -rf /opt/ilspy && mkdir -p /opt/ilspy
wget -q --show-progress "$ILSPY_URL" -O /opt/ilspy/ILSpy.AppImage
chmod 0755 /opt/ilspy/ILSpy.AppImage
printf '#!/usr/bin/env bash\nexport APPIMAGE_EXTRACT_AND_RUN=1\nexec /opt/ilspy/ILSpy.AppImage "$@"\n' > /usr/local/bin/ilspy
chmod 0755 /usr/local/bin/ilspy
cat << 'ILSPY_DESKTOP' > /usr/share/applications/ilspy.desktop
[Desktop Entry]
Name=ILSpy
Comment=.NET Assembly Browser and Decompiler
Exec=/usr/local/bin/ilspy %F
Icon=utilities-terminal
Terminal=false
Type=Application
Categories=Development;Security;
StartupWMClass=ILSpy
ILSPY_DESKTOP
fi
echo "============================================================"
echo "[10/11] Installing CyberChef, pdf-parser, CFR, box-js, & ilspycmd"
echo "============================================================"
CC_URL=$(get_gh_asset "gchq/CyberChef" '.zip$')
if [ -n "$CC_URL" ]; then
wget -q --show-progress "$CC_URL" -O /tmp/cyberchef.zip
rm -rf /opt/cyberchef && mkdir -p /opt/cyberchef
unzip -q /tmp/cyberchef.zip -d /opt/cyberchef
rm -f /tmp/cyberchef.zip
CC_HTML=$(find /opt/cyberchef -maxdepth 2 -name "CyberChef*.html" | head -n 1)
printf '#!/usr/bin/env bash\nxdg-open "%s" &\n' "$CC_HTML" > /usr/local/bin/cyberchef
chmod 0755 /usr/local/bin/cyberchef
fi
mkdir -p /opt/didier-stevens
curl -sL "https://${RAW_HOST}/DidierStevens/DidierStevensSuite/master/pdf-parser.py" -o /opt/didier-stevens/pdf-parser.py
chmod 0755 /opt/didier-stevens/pdf-parser.py
ln -sf /opt/didier-stevens/pdf-parser.py /usr/local/bin/pdf-parser.py
CFR_URL=$(get_gh_asset "leibnitz27/cfr" '.jar$')
if [ -n "$CFR_URL" ]; then
mkdir -p /opt/cfr
wget -q "$CFR_URL" -O /opt/cfr/cfr.jar
printf '#!/usr/bin/env bash\nexec java -jar /opt/cfr/cfr.jar "$@"\n' > /usr/local/bin/cfr
chmod 0755 /usr/local/bin/cfr
fi
command -v npm >/dev/null 2>&1 && npm install -g box-js || true
for pkg in dotnet-sdk-10.0 dotnet-sdk-9.0 dotnet-sdk-8.0; do
dnf install -y "$pkg" && break || true
done
if command -v dotnet >/dev/null 2>&1; then
DOTNET_ROOT=$(dirname "$(readlink -f "$(command -v dotnet)")")
export DOTNET_ROOT
dotnet tool install ilspycmd --tool-path /opt/ilspy/cli || true
if [ -f "/opt/ilspy/cli/ilspycmd" ]; then
chmod -R a+rX /opt/ilspy/cli
chmod 0755 /opt/ilspy/cli/ilspycmd
printf '#!/usr/bin/env bash\nexport DOTNET_ROOT="%s"\nexec /opt/ilspy/cli/ilspycmd "$@"\n' "$DOTNET_ROOT" > /usr/local/bin/ilspycmd
chmod 0755 /usr/local/bin/ilspycmd
fi
fi
echo "============================================================"
echo "[11/11] Installing PowerShell (pwsh) & Custom ILSpy Module"
echo "============================================================"
PWSH_LATEST=$(curl -sIL -o /dev/null -w '%{url_effective}' "https://${GH_HOST}/PowerShell/PowerShell/releases/latest")
PWSH_TAG="${PWSH_LATEST##*/}"
PWSH_VER="${PWSH_TAG#v}"
PWSH_URL="https://${GH_HOST}/PowerShell/PowerShell/releases/download/${PWSH_TAG}/powershell-${PWSH_VER}-linux-x64.tar.gz"
wget -q --show-progress "$PWSH_URL" -O /tmp/powershell.tar.gz
rm -rf /opt/microsoft/powershell && mkdir -p /opt/microsoft/powershell
tar -xzf /tmp/powershell.tar.gz -C /opt/microsoft/powershell
rm -f /tmp/powershell.tar.gz
chmod 0755 /opt/microsoft/powershell/pwsh
ln -sf /opt/microsoft/powershell/pwsh /usr/local/bin/pwsh
mkdir -p /usr/local/share/powershell/Modules/ILSpy
cat << 'PWSH_MOD' > /usr/local/share/powershell/Modules/ILSpy/ILSpy.psm1
function Get-DecompiledSource {
[CmdletBinding()]
param(
[Parameter(Mandatory = $true, Position = 0)]
[string]$Path,
[Parameter(Mandatory = $false, Position = 1)]
[string]$OutputPath = "./decompiled",
[switch]$Project
)
if (-not (Test-Path -Path $Path)) { throw "Assembly not found: $Path" }
$resolvedPath = (Resolve-Path -Path $Path).Path
if ($Project) { & ilspycmd -p -o $OutputPath $resolvedPath }
else { & ilspycmd -o $OutputPath $resolvedPath }
}
Export-ModuleMember -Function Get-DecompiledSource
PWSH_MOD
chown -R root:root /opt /usr/local/bin /usr/local/share/powershell
update-desktop-database /usr/share/applications/ || true
dnf clean all
echo "[+] Master Reverse Engineering Template build complete!"

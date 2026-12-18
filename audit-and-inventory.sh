#!/usr/bin/env bash
set -u

REPORT="re-template-inventory.md"
PASS=0
FAIL=0
INVENTORY_ROWS=()

# Helper: extract version string safely without hanging or failing
get_ver() {
    local cmd="$1"
    local out
    out=$(timeout 4s bash -c "$cmd" 2>&1 | head -n 1 | tr -d '\r' | sed 's/|/\\|/g' || true)
    if [ -z "$out" ]; then
        echo "Installed (no --version output)"
    else
        echo "$out"
    fi
}

# Helper: verify tool existence, extract version, and record in inventory
check_tool() {
    local category="$1"
    local name="$2"
    local check_type="$3" # cmd | path | py
    local target="$4"
    local ver_cmd="$5"

    local found=0
    case "$check_type" in
        cmd)  command -v "$target" >/dev/null 2>&1 && found=1 ;;
        path) [ -e "$target" ] && found=1 ;;
        py)   python3 -c "import $target" >/dev/null 2>&1 && found=1 ;;
    esac

    if [ "$found" -eq 1 ]; then
        local ver
        ver=$(get_ver "$ver_cmd")
        echo "[PASS] $name -> $ver"
        INVENTORY_ROWS+=("| $category | **$name** | \`$target\` | $ver |")
        ((PASS++))
    else
        echo "[FAIL] $name ($target missing)"
        INVENTORY_ROWS+=("| $category | **$name** | \`$target\` | **MISSING** |")
        ((FAIL++))
    fi
}

echo "============================================================"
echo " Auditing Reverse Engineering Stack & Collecting Versions"
echo "============================================================"

# --- 1. Disassemblers & Decompilers ---
check_tool "Disassemblers & Decompilers" "Ghidra" "path" "/opt/ghidra/ghidraRun" "grep -m1 'application.version=' /opt/ghidra/Ghidra/application.properties | cut -d= -f2"
check_tool "Disassemblers & Decompilers" "radare2" "cmd" "r2" "r2 -v"
check_tool "Disassemblers & Decompilers" "Cutter" "cmd" "cutter" "cutter -v"
check_tool "Disassemblers & Decompilers" "GNU Binutils (objdump)" "cmd" "objdump" "objdump --version"
check_tool "Disassemblers & Decompilers" "capa" "cmd" "capa" "capa --version"
check_tool "Disassemblers & Decompilers" "FLOSS" "cmd" "floss" "floss --version"
check_tool "Disassemblers & Decompilers" "Detect It Easy (diec)" "cmd" "diec" "diec --version"
check_tool "Disassemblers & Decompilers" "JADX" "cmd" "jadx" "jadx --version"
check_tool "Disassemblers & Decompilers" "Apktool" "cmd" "apktool" "apktool --version"
check_tool "Disassemblers & Decompilers" "CFR (Java Decompiler)" "cmd" "cfr" "cfr --version"
check_tool "Disassemblers & Decompilers" "ILSpy CLI (ilspycmd)" "cmd" "ilspycmd" "ilspycmd --version"
check_tool "Disassemblers & Decompilers" "ILSpy GUI" "path" "/opt/ilspy/ILSpy.AppImage" "ls -lh /opt/ilspy/ILSpy.AppImage | awk '{print \"AppImage (\"\$5\")\"}'"
check_tool "Disassemblers & Decompilers" "pycdc (Decompyle++)" "cmd" "pycdc" "pycdc --help 2>&1 | head -n 1"

# --- 2. Debuggers, Tracers & Emulators ---
check_tool "Debuggers & Emulators" "GDB" "cmd" "gdb" "gdb --version"
check_tool "Debuggers & Emulators" "Pwndbg" "path" "/opt/pwndbg/gdbinit.py" "git -C /opt/pwndbg describe --tags --always"
check_tool "Debuggers & Emulators" "EDB Debugger" "cmd" "edb" "edb --version"
check_tool "Debuggers & Emulators" "strace" "cmd" "strace" "strace -V"
check_tool "Debuggers & Emulators" "ltrace" "cmd" "ltrace" "ltrace -V"
check_tool "Debuggers & Emulators" "Frida" "cmd" "frida" "frida --version"
check_tool "Debuggers & Emulators" "Qiling Framework" "cmd" "qltool" "qltool --version"
check_tool "Debuggers & Emulators" "Unicorn Engine" "py" "unicorn" "python3 -c 'import unicorn; print(unicorn.__version__)'"
check_tool "Debuggers & Emulators" "Capstone Engine" "py" "capstone" "python3 -c 'import capstone; print(capstone.__version__)'"
check_tool "Debuggers & Emulators" "Wine" "cmd" "wine" "wine --version"
check_tool "Debuggers & Emulators" "QEMU User Static" "cmd" "qemu-x86_64-static" "qemu-x86_64-static --version"

# --- 3. Binary Triage, Hex Editors & Signatures ---
check_tool "Triage & Hex Editors" "ImHex" "cmd" "imhex" "rpm -q imhex"
check_tool "Triage & Hex Editors" "Binwalk" "cmd" "binwalk" "binwalk --help | head -n 2 | tail -n 1"
check_tool "Triage & Hex Editors" "UPX" "cmd" "upx" "upx --version"
check_tool "Triage & Hex Editors" "patchelf" "cmd" "patchelf" "patchelf --version"
check_tool "Triage & Hex Editors" "YARA" "cmd" "yara" "yara --version"
check_tool "Triage & Hex Editors" "ExifTool" "cmd" "exiftool" "exiftool -ver"
check_tool "Triage & Hex Editors" "ssdeep" "cmd" "ssdeep" "ssdeep -V"
check_tool "Triage & Hex Editors" "ClamAV" "cmd" "clamscan" "clamscan --version"
check_tool "Triage & Hex Editors" "7-Zip" "cmd" "7z" "7z i | grep -m1 '7-Zip'"

# --- 4. Scripting, Documents & Deobfuscation ---
check_tool "Scripting & Deobfuscation" "pwntools" "py" "pwn" "python3 -c 'import pwn; print(pwn.__version__)'"
check_tool "Scripting & Deobfuscation" "ROPgadget" "cmd" "ROPgadget" "ROPgadget --version"
check_tool "Scripting & Deobfuscation" "pefile" "py" "pefile" "python3 -c 'import pefile; print(pefile.__version__)'"
check_tool "Scripting & Deobfuscation" "pyelftools" "py" "elftools" "python3 -c 'import elftools; print(elftools.__version__)'"
check_tool "Scripting & Deobfuscation" "oletools (olevba)" "cmd" "olevba" "olevba --version"
check_tool "Scripting & Deobfuscation" "pdf-parser.py" "cmd" "pdf-parser.py" "pdf-parser.py --version"
check_tool "Scripting & Deobfuscation" "CyberChef" "path" "/opt/cyberchef" "find /opt/cyberchef -maxdepth 2 -name 'CyberChef*.html' -exec basename {} \;"
check_tool "Scripting & Deobfuscation" "xortool" "cmd" "xortool" "xortool --version"
check_tool "Scripting & Deobfuscation" "box-js" "cmd" "box-js" "box-js --version"
check_tool "Scripting & Deobfuscation" "PowerShell (pwsh)" "cmd" "pwsh" "pwsh --version"

# --- 5. Memory Forensics & Network Simulation ---
check_tool "Memory & Network" "Volatility 3" "cmd" "vol" "vol --version"
check_tool "Memory & Network" "Bulk Extractor" "cmd" "bulk_extractor" "bulk_extractor -V"
check_tool "Memory & Network" "Wireshark" "cmd" "wireshark" "wireshark --version"
check_tool "Memory & Network" "tcpdump" "cmd" "tcpdump" "tcpdump --version"
check_tool "Memory & Network" "Nmap" "cmd" "nmap" "nmap --version"
check_tool "Memory & Network" "INetSim" "cmd" "inetsim" "inetsim --version"
check_tool "Memory & Network" "mitmproxy" "cmd" "mitmproxy" "mitmproxy --version"

echo -e "\n============================================================"
echo " Checking AppImage Permissions & System Runtimes"
echo "============================================================"
APPIMAGE_ROWS=()
while IFS= read -r img; do
    perms=$(stat -c "%a %U:%G" "$img")
    arch=$(file -b "$img" | cut -d',' -f1,2)
    echo "[APPIMAGE] $img -> ($perms) | $arch"
    APPIMAGE_ROWS+=("| \`$img\` | \`$perms\` | $arch |")
done < <(find /opt -type f -iname "*.AppImage" 2>/dev/null)

# Gather base system runtimes
OS_INFO=$(grep PRETTY_NAME /etc/os-release | cut -d'"' -f2)
KERNEL_VER=$(uname -r)
GCC_VER=$(gcc --version | head -n 1)
PY_VER=$(python3 --version)
JAVA_VER=$(java -version 2>&1 | head -n 1)
NODE_VER=$(node --version 2>/dev/null || echo "Not installed")
DOTNET_VER=$(dotnet --version 2>/dev/null || echo "Not installed")

# Write Markdown Inventory Report
cat << REPORT_EOF > "$REPORT"
# Qubes Reverse Engineering Template (\`$(hostname)\`) — System Inventory & Audit
Generated on: $(date -u +"%Y-%m-%d %H:%M UTC")

## Audit Summary
- **Passed Checks:** $PASS
- **Failed Checks:** $FAIL

## Base System & Core Runtimes

| Component | Version |
| :--- | :--- |
| **OS Release** | $OS_INFO |
| **Kernel** | \`$KERNEL_VER\` |
| **GCC Compiler** | $GCC_VER |
| **System Python** | $PY_VER |
| **Java Runtime** | $JAVA_VER |
| **Node.js** | $NODE_VER |
| **.NET SDK** | $DOTNET_VER |
| **Root Volume Usage** | $(df -h / | awk 'NR==2 {print $3 " used / " $2 " total (" $5 ")"}') |

## AppImage Permissions & Architecture Audit

| AppImage Path | Permissions & Owner | Architecture |
| :--- | :--- | :--- |
$(printf "%s\n" "${APPIMAGE_ROWS[@]}")

## Reverse Engineering Tool Inventory

| Category | Tool | Command / Path | Installed Version |
| :--- | :--- | :--- | :--- |
$(printf "%s\n" "${INVENTORY_ROWS[@]}")
REPORT_EOF

echo -e "\n[+] Audit complete: $PASS passed, $FAIL failed."
echo "[+] Full software inventory saved to ./$REPORT"

#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Qubes OS dom0 Deployment Helper for Reverse Engineering Template & DispVM
# ==============================================================================
# Usage:
#   ./deploy-dom0.sh --prepare   # Step 1: Clone fedora-45-gnome & resize root
#   ./deploy-dom0.sh --finalize  # Step 2: Sync menus & create offline dvm-rev-eng
# ==============================================================================

BASE_TPL="fedora-45-gnome"
RE_TPL="tpl-rev-eng"
RE_DVM="dvm-rev-eng"
ROOT_SIZE="30G"

if [ "$(hostname)" != "dom0" ]; then
    echo "[!] Error: This script must be executed in dom0."
    exit 1
fi

usage() {
    echo "Usage: $0 [--prepare | --finalize]"
    echo "  --prepare   Clone ${BASE_TPL} -> ${RE_TPL}, extend root to ${ROOT_SIZE}, and start VM"
    echo "  --finalize  Sync appmenus and create offline DisposableVM template (${RE_DVM})"
    exit 1
}

[ $# -ne 1 ] && usage

case "$1" in
    --prepare)
        echo "[1/3] Checking base template '${BASE_TPL}'..."
        if ! qvm-check "$BASE_TPL" >/dev/null 2>&1; then
            echo "[!] Base template '${BASE_TPL}' not found."
            echo "    Install it first with: sudo qubes-dom0-update qubes-template-${BASE_TPL}"
            exit 1
        fi

        if qvm-check "$RE_TPL" >/dev/null 2>&1; then
            echo "[!] Template '${RE_TPL}' already exists. Remove or rename it first."
            exit 1
        fi

        echo "[2/3] Cloning '${BASE_TPL}' to '${RE_TPL}' and extending root volume to ${ROOT_SIZE}..."
        qvm-clone "$BASE_TPL" "$RE_TPL"
        qvm-volume extend "${RE_TPL}:root" "$ROOT_SIZE"

        echo "[3/3] Starting '${RE_TPL}'..."
        qvm-start "$RE_TPL"

        echo ""
        echo "[+] Preparation complete!"
        echo "    Next steps:"
        echo "    1. Copy 'build-qubes-re-template.sh' into '${RE_TPL}' and run: sudo ./build-qubes-re-template.sh"
        echo "    2. Run './audit-and-inventory.sh' to verify and export your inventory"
        echo "    3. Shut down '${RE_TPL}' (sudo poweroff)"
        echo "    4. Run '$0 --finalize' in dom0"
        ;;

    --finalize)
        echo "[1/4] Verifying '${RE_TPL}' is shut down..."
        if qvm-check --running "$RE_TPL" >/dev/null 2>&1; then
            echo "[*] Shutting down '${RE_TPL}'..."
            qvm-shutdown --wait "$RE_TPL"
        fi

        echo "[2/4] Syncing Qubes Application Menus for '${RE_TPL}'..."
        qvm-sync-appmenus "$RE_TPL"

        echo "[3/4] Creating offline DisposableVM template '${RE_DVM}'..."
        if qvm-check "$RE_DVM" >/dev/null 2>&1; then
            echo "[!] '${RE_DVM}' already exists; skipping creation and updating preferences..."
        else
            qvm-create --template "$RE_TPL" --label red --class AppVM "$RE_DVM"
        fi

        qvm-prefs "$RE_DVM" template_for_dispvms True
        qvm-prefs "$RE_DVM" netvm ""
        qvm-prefs "$RE_DVM" memory 2048
        qvm-prefs "$RE_DVM" maxmem 6144
        qvm-features "$RE_DVM" appmenus-dispvm 1

        echo "[4/4] Configuring default Qubes App Menu shortcuts for '${RE_DVM}'..."
        qvm-appmenus --set-whitelist - "$RE_DVM" << 'MENUS_EOF' || true
org.gnome.Ptyxis.desktop
org.gnome.Terminal.desktop
org.gnome.Nautilus.desktop
ghidra.desktop
cutter.desktop
imhex.desktop
ilspy.desktop
edb.desktop
org.wireshark.Wireshark.desktop
MENUS_EOF

        echo ""
        echo "[+] Finalization complete!"
        echo "    You can now launch disposable reverse engineering sandboxes from your Qubes Menu under '${RE_DVM}'."
        ;;

    *)
        usage
        ;;
esac
DOM0_EOF


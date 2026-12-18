# Qubes OS Reverse Engineering Template (`tpl-rev-eng`)

Automated build, deployment, update, and verification scripts for creating a hardened, debloated **Fedora 45 GNOME** Reverse Engineering & Malware Analysis TemplateVM and offline DisposableVM sandbox on **Qubes OS**.

This template combines Linux ELF/exploit analysis tools, Windows PE/.NET/Java/Android decompilers, document/script deobfuscators, memory forensics, and offline network simulators—all installed globally under `/opt` and `/usr/local/bin` so every AppVM and DisposableVM inherits them cleanly.

---

## Prerequisites & Requirements

Before running the scripts, ensure your Qubes OS environment meets the following requirements:

1. **Base Template Installed:**
   * `fedora-45-gnome` must be installed in `dom0`. (If missing, install it via `sudo qubes-dom0-update qubes-template-fedora-45-gnome` in `dom0`).
2. **Root Volume Disk Space:**
   * The full toolchain (Ghidra, Java, Wine, .NET SDK, Volatility 3, isolated Python 3.12 runtimes, and AppImages) requires **~16–18 GB** of root filesystem space.
   * The `deploy-dom0.sh --prepare` script automatically extends the cloned template's `root` volume to **`30G`**.
3. **Working Qubes Template UpdateProxy:**
   * TemplateVMs do not have direct network access in Qubes OS. Ensure your default update proxy (`sys-firewall` or `sys-whonix`) is running and reachable inside TemplateVMs at `http://127.0.0.1:8082`.
4. **Memory Allocation (for Running AppVMs/DispVMs):**
   * Because GNOME + Java (Ghidra/JADX) + AppImages are memory-intensive, `deploy-dom0.sh --finalize` configures `dvm-rev-eng` with **2048 MB** initial RAM and **6144 MB** max RAM. Use similar memory settings for any custom AppVM based on `tpl-rev-eng`.

---

## Repository Contents

* `deploy-dom0.sh` — `dom0` helper script that clones `fedora-45-gnome`, resizes the root volume (`--prepare`), syncs app menus, and creates the offline `dvm-rev-eng` DisposableVM template (`--finalize`).
* `build-qubes-re-template.sh` — Master provisioning script run inside `tpl-rev-eng` that debloats GNOME, masks background services, and installs the full 45+ tool RE stack.
* `update-re-template.sh` — Maintenance script run inside `tpl-rev-eng` that updates Fedora packages, `uv`/Python tools, Pwndbg, Ghidra, AppImages, CyberChef, and PowerShell without rebuilding from scratch.
* `audit-and-inventory.sh` — Verification and version-auditing script that validates permissions/architectures and generates `re-template-inventory.md`.

---

## Step-by-Step Setup Instructions

### 1. Prepare the Template in `dom0`
Transfer `deploy-dom0.sh` to **`dom0`** (or inspect and copy it there), make it executable, and run `--prepare` to clone `fedora-45-gnome` into `tpl-rev-eng`, extend the root volume to `30G`, and start the template:

```bash
chmod +x deploy-dom0.sh
./deploy-dom0.sh --prepare
```

### 2. Provision the Template Inside `tpl-rev-eng`
1. Copy `build-qubes-re-template.sh` and `audit-and-inventory.sh` into `tpl-rev-eng` (e.g., via `qvm-copy` from your development qube).
2. Open a terminal inside `tpl-rev-eng` and run the master build script as `root`:

```bash
chmod +x build-qubes-re-template.sh
sudo ./build-qubes-re-template.sh
```

> **Note:** The script routes all `dnf`, `curl`, `wget`, `git`, `pip`, `uv`, `npm`, and `dotnet` traffic through `http://127.0.0.1:8082` and isolates older Python dependencies into a `uv`-managed Python 3.12 environment under `/opt/uv-tools` to avoid conflicts with Fedora 45's native Python 3.15.

### 3. Verify Installation & Export Software Inventory
Once the build completes, run the audit script inside `tpl-rev-eng` to verify tool availability, AppImage `0755` permissions, and generate a Markdown version inventory:

```bash
chmod +x audit-and-inventory.sh
./audit-and-inventory.sh
```

Export the generated `re-template-inventory.md` to your documentation/vault qube, clean up temporary scripts, and shut down `tpl-rev-eng`:

```bash
qvm-copy re-template-inventory.md
rm -f ~/*.sh ~/re-template-inventory.md
sudo poweroff
```

### 4. Finalize & Create Offline DisposableVM Template in `dom0`
Back in **`dom0`**, run `--finalize` to synchronize the Qubes Application Menus and create your red-labeled, offline DisposableVM template (`dvm-rev-eng`) with pre-configured menu shortcuts:

```bash
./deploy-dom0.sh --finalize
```

You can now launch disposable reverse engineering sandboxes directly from your Qubes Menu under **`dvm-rev-eng`**.

---

## Updating the Template

Because tools installed under `/opt` (such as Ghidra, Pwndbg, Cutter, Detect It Easy, ILSpy, CyberChef, PowerShell, and `uv`-isolated Python packages) are not managed by `dnf`, use `update-re-template.sh` to keep everything current:

1. Start `tpl-rev-eng` and copy `update-re-template.sh` into it.
2. Run the update script as `root`:
   ```bash
   chmod +x update-re-template.sh
   sudo ./update-re-template.sh
   ```
3. *(Optional)* Re-run `./audit-and-inventory.sh` to export an updated `re-template-inventory.md`.
4. Clean up temporary scripts (`rm -f ~/*.sh ~/re-template-inventory.md`), shut down `tpl-rev-eng` (`sudo poweroff`), and run `qvm-sync-appmenus tpl-rev-eng` in **`dom0`** if any desktop entries changed.

---

## Included Tool Stack Overview

| Domain | Tools Included |
| :--- | :--- |
| **Disassemblers & Decompilers** | Ghidra, radare2, Cutter (AppImage), GNU Binutils, capa, FLOSS, Detect It Easy (`die`/`diec`), JADX, Apktool, CFR (Java), ILSpy GUI & `ilspycmd` (.NET), `pycdc` (Python) |
| **Debuggers & Emulators** | GDB + Pwndbg (offline mode enabled), EDB Debugger, `strace`, `ltrace`, Frida, Qiling Framework, Unicorn Engine, Capstone, Wine, `qemu-user-static` |
| **Triage, Hex & Signatures** | ImHex (native Fedora package), Binwalk, UPX, `patchelf`, YARA, ExifTool, `ssdeep`, ClamAV, 7-Zip |
| **Scripting & Deobfuscation** | Python 3.15 + `pwntools`, `ROPgadget`, `pefile`, `pyelftools`, `oletools` (`olevba`), `pdf-parser.py`, Offline CyberChef, `xortool`, `box-js`, PowerShell (`pwsh`) + custom `ILSpy` module |
| **Memory & Network Forensics** | Volatility 3 (`vol`), Bulk Extractor, Wireshark, `tcpdump`, Nmap, INetSim (`1.3.2`), `mitmproxy` |

---

## Hardening & Debloating Applied
* **Removed Desktop Bloat:** Strips LibreOffice, GNOME media/camera/calculator/PIM apps, and `malcontent` parental controls while keeping Nautilus (for Qubes RPC file transfers) and GNOME Terminal intact.
* **Masked Background Services:** Globally masks `localsearch`/`tracker` file indexers (preventing disk thrashing on unpacked firmware), `gnome-software`/`packagekit`, Bluetooth, CUPS, Avahi, Geoclue, and ABRT.
* **Offline Sandbox Readiness:** Sets `PWNDBG_NO_AUTOUPDATE=1` in `/etc/environment`, configures `APPIMAGE_EXTRACT_AND_RUN=1` wrappers in `/usr/local/bin`, and enforces `netvm ""` on `dvm-rev-eng` so all analysis happens in complete network isolation.
# Qubes OS Reverse Engineering Template (`tpl-rev-eng`)

Automated build, update, and verification scripts for creating a hardened, debloated **Fedora 45 GNOME** Reverse Engineering & Malware Analysis TemplateVM on **Qubes OS**.

This template combines Linux ELF/exploit analysis tools, Windows PE/.NET/Java/Android decompilers, document/script deobfuscators, memory forensics, and offline network simulators—all installed globally under `/opt` and `/usr/local/bin` so every AppVM and DisposableVM inherits them cleanly.

---

## Prerequisites & Requirements

Before running the build script, ensure your Qubes OS environment meets the following requirements:

1. **Base Template Installed:**
   * `fedora-45-gnome` must be installed in `dom0`. (If missing, install it via `sudo qubes-dom0-update qubes-template-fedora-45-gnome` in `dom0`).
2. **Root Volume Disk Space:**
   * The full toolchain (Ghidra, Java, Wine, .NET SDK, Volatility 3, isolated Python 3.12 runtimes, and AppImages) requires **~16–18 GB** of root filesystem space.
   * You **must** extend the cloned template's `root` volume to at least **`30G`** before running the script.
3. **Working Qubes Template UpdateProxy:**
   * TemplateVMs do not have direct network access in Qubes OS. Ensure your default update proxy (`sys-firewall` or `sys-whonix`) is running and reachable inside TemplateVMs at `http://127.0.0.1:8082`.
4. **Memory Allocation (for Running AppVMs/DispVMs):**
   * Because GNOME + Java (Ghidra/JADX) + AppImages are memory-intensive, assign at least **4096 MB – 6144 MB** of max RAM to any AppVM or DisposableVM based on this template.

---

## Repository Contents

* `build-qubes-re-template.sh` — Master provisioning script that debloats GNOME, masks background services, and installs the full 45+ tool RE stack.
* `update-re-template.sh` — Maintenance script that updates Fedora packages, `uv`/Python tools, Pwndbg, Ghidra, AppImages, CyberChef, and PowerShell without rebuilding from scratch.
* `audit-and-inventory.sh` — Verification and version-auditing script that validates permissions/architectures and generates `re-template-inventory.md`.

---

## Step-by-Step Setup Instructions

### 1. Clone and Resize the Template in `dom0`
Open a **`dom0` terminal** and clone `fedora-45-gnome` into a new template named `tpl-rev-eng`, then expand its root volume to `30G`:

```bash
qvm-clone fedora-45-gnome tpl-rev-eng
qvm-volume extend tpl-rev-eng:root 30G
```

### 2. Transfer & Run the Master Build Script
1. Start `tpl-rev-eng` and open a terminal inside it.
2. Copy `build-qubes-re-template.sh` into `tpl-rev-eng` (via `qvm-copy` from your working qube or by pasting it directly).
3. Run the master script as `root`:

```bash
chmod +x build-qubes-re-template.sh
sudo ./build-qubes-re-template.sh
```

> **Note:** The script routes all `dnf`, `curl`, `wget`, `git`, `pip`, `uv`, `npm`, and `dotnet` traffic through `http://127.0.0.1:8082` and isolates older Python dependencies into a `uv`-managed Python 3.12 environment under `/opt/uv-tools` to avoid conflicts with Fedora 45's native Python 3.15.

### 3. Verify Installation & Export Software Inventory
Once the build completes, run the audit script to verify tool availability, AppImage `0755` permissions, and generate a Markdown version inventory:

```bash
chmod +x audit-and-inventory.sh
./audit-and-inventory.sh
```

Export the generated `re-template-inventory.md` to your documentation/vault qube, then clean up temporary files:

```bash
qvm-copy re-template-inventory.md
rm -f ~/*.sh ~/re-template-inventory.md
```

### 4. Shut Down & Sync App Menus in `dom0`
1. Power off `tpl-rev-eng`:
   ```bash
   sudo poweroff
   ```
2. In a **`dom0` terminal**, synchronize the new `.desktop` entries (**Ghidra**, **Cutter**, **ImHex**, **EDB**, **ILSpy**, **Wireshark**) into the Qubes Application Menu:
   ```bash
   qvm-sync-appmenus tpl-rev-eng
   ```

---

## Updating the Template

Because tools installed under `/opt` (such as Ghidra, Pwndbg, Cutter, Detect It Easy, ILSpy, CyberChef, PowerShell, and `uv`-isolated Python packages) are not managed by `dnf`, use `update-re-template.sh` to keep everything current:

1. Start `tpl-rev-eng` and copy `update-re-template.sh` into it (or keep a copy stored in `/usr/local/sbin/`).
2. Run the update script as `root`:
   ```bash
   chmod +x update-re-template.sh
   sudo ./update-re-template.sh
   ```
3. *(Optional)* Re-run `./audit-and-inventory.sh` to export an updated `re-template-inventory.md`.
4. Shut down `tpl-rev-eng` (`sudo poweroff`) and run `qvm-sync-appmenus tpl-rev-eng` in `dom0` if any desktop entries changed.

---

## Included Tool Stack Overview

| Domain | Tools Included |
| :--- | :--- |
| **Disassemblers & Decompilers** | Ghidra, radare2, Cutter (AppImage), GNU Binutils, capa, FLOSS, Detect It Easy (`die`/`diec`), JADX, Apktool, CFR (Java), ILSpy GUI & `ilspycmd` (.NET), `pycdc` (Python) |
| **Debuggers & Emulators** | GDB + Pwndbg (offline mode enabled), EDB Debugger, `strace`, `ltrace`, Frida, Qiling Framework, Unicorn Engine, Capstone, Wine, `qemu-user-static` |
| **Triage, Hex & Signatures** | ImHex (native Fedora package), Binwalk, UPX, `patchelf`, YARA, ExifTool, `ssdeep`, ClamAV, 7-Zip |
| **Scripting & Deobfuscation** | Python 3.15 + `pwntools`, `ROPgadget`, `pefile`, `pyelftools`, `oletools` (`olevba`), `pdf-parser.py`, Offline CyberChef, `xortool`, `box-js`, PowerShell (`pwsh`) + custom `ILSpy` module |
| **Memory & Network Forensics** | Volatility 3 (`vol`), Bulk Extractor, Wireshark, `tcpdump`, Nmap, INetSim (`1.3.2`), `mitmproxy` |

---

## Hardening & Debloating Applied
* **Removed Desktop Bloat:** Strips LibreOffice, GNOME media/camera/calculator/PIM apps, and `malcontent` parental controls while keeping Nautilus (for Qubes RPC file transfers) and GNOME Terminal intact.
* **Masked Background Services:** Globally masks `localsearch`/`tracker` file indexers (preventing disk thrashing on unpacked firmware), `gnome-software`/`packagekit`, Bluetooth, CUPS, Avahi, Geoclue, and ABRT.
* **Offline Sandbox Readiness:** Sets `PWNDBG_NO_AUTOUPDATE=1` in `/etc/environment` and configures `APPIMAGE_EXTRACT_AND_RUN=1` wrappers in `/usr/local/bin` so all tools launch reliably inside network-isolated AppVMs and DisposableVMs.

---

## Recommended Usage: Offline Disposable Sandbox
For analyzing untrusted binaries, create a DisposableVM template based on `tpl-rev-eng` in **`dom0`** with networking completely disabled:

```bash
qvm-create --template tpl-rev-eng --label red --class AppVM dvm-rev-eng
qvm-prefs dvm-rev-eng template_for_dispvms True
qvm-prefs dvm-rev-eng netvm ""
qvm-prefs dvm-rev-eng memory 2048
qvm-prefs dvm-rev-eng maxmem 6144
qvm-features dvm-rev-eng appmenus-dispvm 1
```
# Qubes OS Reverse Engineering Template (`tpl-rev-eng`)

Automated build and verification scripts for creating a hardened, debloated **Fedora 45 GNOME** Reverse Engineering & Malware Analysis TemplateVM on **Qubes OS**.

This template combines Linux ELF/exploit analysis tools, Windows PE/.NET/Java/Android decompilers, document/script deobfuscators, memory forensics, and offline network simulators—all installed globally under `/opt` and `/usr/local/bin` so every AppVM and DisposableVM inherits them cleanly.

---

## Prerequisites & Requirements

Before running the build script, ensure your Qubes OS environment meets the following requirements:

1. **Base Template Installed:**
   * `fedora-45-gnome` must be installed in `dom0`. (If missing, install it via `sudo qubes-dom0-update qubes-template-fedora-45-gnome` in `dom0`).
2. **Root Volume Disk Space:**
   * The full toolchain (Ghidra, Java, Wine, .NET SDK, Volatility 3, isolated Python 3.12 runtimes, and AppImages) requires **~16–18 GB** of root filesystem space.
   * You **must** extend the cloned template's `root` volume to at least **`30G`** before running the script.
3. **Working Qubes Template UpdateProxy:**
   * TemplateVMs do not have direct network access in Qubes OS. Ensure your default update proxy (`sys-firewall` or `sys-whonix`) is running and reachable inside TemplateVMs at `http://127.0.0.1:8082`.
4. **Memory Allocation (for Running AppVMs/DispVMs):**
   * Because GNOME + Java (Ghidra/JADX) + AppImages are memory-intensive, assign at least **4096 MB – 6144 MB** of max RAM to any AppVM or DisposableVM based on this template.

---

## Repository Contents

* `build-qubes-re-template.sh` — Master provisioning script that debloats GNOME, masks background services, and installs the full 45+ tool RE stack.
* `audit-and-inventory.sh` — Verification and version-auditing script that validates permissions/architectures and generates `re-template-inventory.md`.

---

## Step-by-Step Setup Instructions

### 1. Clone and Resize the Template in `dom0`
Open a **`dom0` terminal** and clone `fedora-45-gnome` into a new template named `tpl-rev-eng`, then expand its root volume to `30G`:

```bash
qvm-clone fedora-45-gnome tpl-rev-eng
qvm-volume extend tpl-rev-eng:root 30G
```

### 2. Transfer & Run the Master Build Script
1. Start `tpl-rev-eng` and open a terminal inside it.
2. Copy `build-qubes-re-template.sh` into `tpl-rev-eng` (via `qvm-copy` from your working qube or by pasting it directly).
3. Run the master script as `root`:

```bash
chmod +x build-qubes-re-template.sh
sudo ./build-qubes-re-template.sh
```

> **Note:** The script routes all `dnf`, `curl`, `wget`, `git`, `pip`, `uv`, `npm`, and `dotnet` traffic through `http://127.0.0.1:8082` and isolates older Python dependencies into a `uv`-managed Python 3.12 environment under `/opt/uv-tools` to avoid conflicts with Fedora 45's native Python 3.15.

### 3. Verify Installation & Export Software Inventory
Once the build completes, run the audit script to verify tool availability, AppImage `0755` permissions, and generate a Markdown version inventory:

```bash
chmod +x audit-and-inventory.sh
./audit-and-inventory.sh
```

Export the generated `re-template-inventory.md` to your documentation/vault qube, then clean up temporary files:

```bash
qvm-copy re-template-inventory.md
rm -f ~/*.sh ~/re-template-inventory.md
```

### 4. Shut Down & Sync App Menus in `dom0`
1. Power off `tpl-rev-eng`:
   ```bash
   sudo poweroff
   ```
2. In a **`dom0` terminal**, synchronize the new `.desktop` entries (**Ghidra**, **Cutter**, **ImHex**, **EDB**, **ILSpy**, **Wireshark**) into the Qubes Application Menu:
   ```bash
   qvm-sync-appmenus tpl-rev-eng
   ```

---

## Included Tool Stack Overview

| Domain | Tools Included |
| :--- | :--- |
| **Disassemblers & Decompilers** | Ghidra, radare2, Cutter (AppImage), GNU Binutils, capa, FLOSS, Detect It Easy (`die`/`diec`), JADX, Apktool, CFR (Java), ILSpy GUI & `ilspycmd` (.NET), `pycdc` (Python) |
| **Debuggers & Emulators** | GDB + Pwndbg (offline mode enabled), EDB Debugger, `strace`, `ltrace`, Frida, Qiling Framework, Unicorn Engine, Capstone, Wine, `qemu-user-static` |
| **Triage, Hex & Signatures** | ImHex (native Fedora package), Binwalk, UPX, `patchelf`, YARA, ExifTool, `ssdeep`, ClamAV, 7-Zip |
| **Scripting & Deobfuscation** | Python 3.15 + `pwntools`, `ROPgadget`, `pefile`, `pyelftools`, `oletools` (`olevba`), `pdf-parser.py`, Offline CyberChef, `xortool`, `box-js`, PowerShell (`pwsh`) + custom `ILSpy` module |
| **Memory & Network Forensics** | Volatility 3 (`vol`), Bulk Extractor, Wireshark, `tcpdump`, Nmap, INetSim (`1.3.2`), `mitmproxy` |

---

## Hardening & Debloating Applied
* **Removed Desktop Bloat:** Strips LibreOffice, GNOME media/camera/calculator/PIM apps, and `malcontent` parental controls while keeping Nautilus (for Qubes RPC file transfers) and GNOME Terminal intact.
* **Masked Background Services:** Globally masks `localsearch`/`tracker` file indexers (preventing disk thrashing on unpacked firmware), `gnome-software`/`packagekit`, Bluetooth, CUPS, Avahi, Geoclue, and ABRT.
* **Offline Sandbox Readiness:** Sets `PWNDBG_NO_AUTOUPDATE=1` in `/etc/environment` and configures `APPIMAGE_EXTRACT_AND_RUN=1` wrappers in `/usr/local/bin` so all tools launch reliably inside network-isolated AppVMs and DisposableVMs.

---

## Recommended Usage: Offline Disposable Sandbox
For analyzing untrusted binaries, create a DisposableVM template based on `tpl-rev-eng` in **`dom0`** with networking completely disabled:

```bash
qvm-create --template tpl-rev-eng --label red --class AppVM dvm-rev-eng
qvm-prefs dvm-rev-eng template_for_dispvms True
qvm-prefs dvm-rev-eng netvm ""
qvm-prefs dvm-rev-eng memory 2048
qvm-prefs dvm-rev-eng maxmem 6144
qvm-features dvm-rev-eng appmenus-dispvm 1
```

#!/usr/bin/env bash

# FSR4 Proton Util
# logic: Detects CPU Level, Scrapes AMD DLL, fetches Proton,
#        and injects PYTHON code to force-copy the DLL while preserving version names.

# --- Configuration ---
PRO_REPO="CachyOS/proton-cachyos"
AMD_PRODUCT_PAGE="https://www.amd.com/en/support/downloads/drivers.html/graphics/radeon-rx/radeon-rx-9000-series/amd-radeon-rx-9070-xt.html"

# Unified Naming & Dynamic Paths
FSR_CACHE="$HOME/.cache/fsr4"
FSR_DLL="$FSR_CACHE/amdxcffx64.dll"
AMD_DL_DIR="$HOME/AMD/driver-dl"

# Steam Path Detection
if [[ -d "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/compatibilitytools.d" ]]; then
    CTD="$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/compatibilitytools.d"
else
    CTD="$HOME/.local/share/Steam/compatibilitytools.d"
fi

# ─────────────────────────────────────────────────────────────────────────
# Helper: CPU Microarchitecture Level Detection
# ─────────────────────────────────────────────────────────────────────────
get_cpu_level() {
    local flags=$(grep -m1 "flags" /proc/cpuinfo)
    local v4_found=0
    local v3_found=0

    if echo "$flags" | grep -qw "avx512f" && echo "$flags" | grep -qw "avx512bw" && \
       echo "$flags" | grep -qw "avx512dq" && echo "$flags" | grep -qw "avx512vl" && \
       echo "$flags" | grep -qw "avx512cd"; then
        v4_found=1
    fi

    if echo "$flags" | grep -qw "avx2" && echo "$flags" | grep -qw "fma" && \
       echo "$flags" | grep -qw "bmi1" && echo "$flags" | grep -qw "bmi2"; then
        v3_found=1
    fi

    if [[ $v4_found -eq 1 ]]; then
        echo "v4|Found v4 set: AVX512F, AVX512BW, AVX512DQ, AVX512VL, AVX512CD"
    elif [[ $v3_found -eq 1 ]]; then
        echo "v3|Found v3 set: AVX2, FMA, BMI1, BMI2"
    else
        echo "v2|Fallback: Standard x86-64 detected."
    fi
}

# ─────────────────────────────────────────────────────────────────────────
# Helper: Absolute Purge
# ─────────────────────────────────────────────────────────────────────────
cleanup_system() {
    local current_build_folder="$1"
    [[ -z "$current_build_folder" ]] && return

    # Matches the new suffix format
    local active_fsr_clone="${current_build_folder}-forced-fsr4"

    echo "[CLEANUP] Performing deep purge of legacy builds..."
    for d in "$CTD"/proton-cachyos-*; do
        [[ -d "$d" ]] || continue
        local base_name=$(basename "$d")

        if [[ "$base_name" != "$current_build_folder" && "$base_name" != "$active_fsr_clone" ]]; then
            echo "  [PURGE] Removing legacy build: $base_name"
            rm -rf "$d"
        fi
    done

    if [[ -d "$AMD_DL_DIR" ]]; then
        echo "[CLEANUP] Rotating AMD installers..."
        cd "$AMD_DL_DIR" && ls -t | tail -n +2 | xargs rm -rf 2>/dev/null
    fi
}

# ─────────────────────────────────────────────────────────────────────────
# Logic: Fetch Latest AMD DLL
# ─────────────────────────────────────────────────────────────────────────
fetch_dll() {
    echo "[AMD] Scraping RX 9070 XT page for latest driver..."
    local url=$(curl -s -L -A "Mozilla/5.0" "$AMD_PRODUCT_PAGE" | \
        grep -oP 'https://drivers.amd.com/drivers/whql-amd-software-adrenalin-edition-.*?\.exe' | \
        grep -v "minimalsetup" | head -n 1)

    [[ -z "$url" ]] && { echo "[ERROR] Could not find driver URL."; return 1; }

    mkdir -p "$AMD_DL_DIR" "$FSR_CACHE"
    local exe_path="$AMD_DL_DIR/$(basename "$url")"

    if [[ ! -f "$exe_path" ]]; then
        echo "[AMD] Downloading Full Driver..."
        curl -L -f -A "Mozilla/5.0" -e "$AMD_PRODUCT_PAGE" "$url" -o "$exe_path" || { echo "[ERROR] Download failed."; return 1; }
    fi

    echo "[AMD] Extracting DLL to $FSR_DLL..."
    local tmp_extract=$(mktemp -d)
    7z e "$exe_path" -o"$tmp_extract" "amdxcffx64.dll" -r -y > /dev/null

    local picked=$(find "$tmp_extract" -name "amdxcffx64.dll" | head -n 1)
    if [[ -n "$picked" ]]; then
        cp -v "$picked" "$FSR_DLL"
        chmod 644 "$FSR_DLL"
        echo "[AMD] DLL stashed: $FSR_DLL"
        rm -rf "$tmp_extract"
    else
        echo "[ERROR] DLL not found in the EXE."; rm -rf "$tmp_extract"; return 1
    fi
}

# ─────────────────────────────────────────────────────────────────────────
# Logic: Proton Rebuild & PYTHON RUNTIME INJECTION
# ─────────────────────────────────────────────────────────────────────────
rebuild_proton() {
    if [[ ! -f "$FSR_DLL" ]]; then
        echo "[ERROR] DLL is missing at $FSR_DLL. Run --fetch-dll first."
        return 1
    fi
    if [[ ! -r "$FSR_DLL" ]]; then
        echo "[PERMISSIONS] DLL is not readable. Attempting fix..."
        chmod 644 "$FSR_DLL" || { echo "[ERROR] Failed to fix permissions."; return 1; }
    fi

    IFS='|' read -r cpu_lv cpu_msg < <(get_cpu_level)
    echo "[DISPLAY] Probing Hardware Capabilities:"
    echo "  [FLAGS] $cpu_msg"
    echo "[CPU] Target: x86-64-$cpu_lv"

    echo "[PROTON] Checking GitHub for latest Proton-CachyOS $cpu_lv..."
    local json=$(curl -s "https://api.github.com/repos/$PRO_REPO/releases/latest")
    local asset_url=$(echo "$json" | jq -r --arg LV "$cpu_lv" '.assets[] | select(.name | contains($LV) and contains("slr") and endswith(".tar.xz")) | .browser_download_url' | head -n 1)

    [[ -z "$asset_url" || "$asset_url" == "null" ]] && { echo "[ERROR] No valid asset found."; return 1; }

    local filename="${asset_url##*/}"; local folder="${filename%.tar.xz}"

    if [[ ! -d "$CTD/$folder" ]]; then
        echo "[PROTON] Downloading: $filename"
        curl -L -f "$asset_url" -o "/tmp/proton.tar.xz"
        tar -xf "/tmp/proton.tar.xz" -C "$CTD"
        rm "/tmp/proton.tar.xz"
    fi

    # Create distinct folder name: preserves original version + appends suffix
    local dst="$CTD/$folder-forced-fsr4"
    echo "[BUILD] Syncing clone: $(basename "$dst")"
    rm -rf "$dst" && cp -a "$CTD/$folder" "$dst"

    # 4. PYTHON INJECTION via user_settings.py
    echo "[PATCH] Injecting Python Runtime Copy command..."
    cat > "$dst/user_settings.py" <<EOF
import os
import shutil
import sys

# [FSR4-AUTO-INJECTOR]
try:
    fsr_dll_source = r"$FSR_DLL"
    compat_data = os.environ.get("STEAM_COMPAT_DATA_PATH")

    if compat_data and os.path.exists(fsr_dll_source):
        target_dir = os.path.join(compat_data, "pfx", "drive_c", "windows", "system32")
        target_file = os.path.join(target_dir, "amdxcffx64.dll")

        if not os.path.exists(target_dir):
            os.makedirs(target_dir, exist_ok=True)

        shutil.copy2(fsr_dll_source, target_file)

except Exception as e:
    sys.stderr.write(f"[FSR4-INJECT-ERROR] {e}\\n")
EOF

    # Update VDF Name to include [FORCED_FSR4] tag
    vdf="$dst/compatibilitytool.vdf"
    if [[ -f "$vdf" ]]; then
        # 1. Update internal folder reference
        sed -i "s/$folder/$(basename "$dst")/g" "$vdf"

        # 2. Append tag to existing display name (keeping version info)
        # Replaces "Name" with "Name [FORCED_FSR4]"
        sed -i 's/\("display_name"\s*"[^"]*\)"/\1 [FORCED_FSR4]"/g' "$vdf"
    fi

    cleanup_system "$folder"

    echo -e "\n[SUCCESS] Build complete for $folder ($cpu_lv)."
    echo "[INFO] Steam Selection: ... [FORCED_FSR4]"
    echo "[INFO] Launch Options: None required (Auto-Injection Active)."
}

# --- Main Entry ---
case "$1" in
    --fetch-dll)     fetch_dll ;;
    --rebuild)       rebuild_proton ;;
    --full)          fetch_dll && rebuild_proton ;;
    --clean-drivers) rm -rf "$AMD_DL_DIR"/* && echo "[PURGE] All drivers purged." ;;
    *) echo "Usage: ./fsr4_util.sh [--fetch-dll | --rebuild | --full | --clean-drivers]" ;;
esac

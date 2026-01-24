# FSR4 Proton Util

FSR4 Proton Util is a maintenance utility that automates the retrieval of AMD FSR4 components and integrates them into optimized, hardware-aware Proton builds from the CachyOS project.

It uses runtime injection (`user_settings.py`) to force-copy the FSR4 DLL into the game prefix on every launch. This bypasses filesystem immutability issues on distros like **Bazzite** and ensures the local DLL is always used.

## Core Functionality

* **Hardware Probe**: Detects if the CPU supports **x86-64-v4** (AVX-512) or **x86-64-v3** (AVX2) to ensure the optimal Proton build is used.
* **Driver Scraping**: Targets the latest AMD GPU product pages to locate and download full WHQL driver installers.
* **DLL Extraction**: Recovers `amdxcffx64.dll` from Windows installers for local injection.
* **Runtime Injection**: Creates a `user_settings.py` script inside Proton that physically overwrites the game's `amdxcffx64.dll` with your local copy every time the game launches.
* **System Cleanup**: Maintains a "Latest-Only" directory structure for both Proton tools and AMD installers.

## Usage

* **Full Setup**: `./fsr4_util.sh --full`
* **DLL Fetch**: `./fsr4_util.sh --fetch-dll`
* **Proton Rebuild**: `./fsr4_util.sh --rebuild`
* **Storage Purge**: `./fsr4_util.sh --clean-drivers`
<!--  -->
## Steam Configuration

1.  **Restart Steam**.
2.  **Enable Compatibility**: Right-click game > Properties > Compatibility.
    * Select the version labeled: **Proton-CachyOS [VERSION] [FORCED_FSR4]**
3.  **Launch Options**:
    * **None required.** The script now auto-injects the DLL.
    * *Optional:* To see the FSR debugging text:
        ```bash
        PROTON_FSR4_INDICATOR=1 %command%
        ```

## Technical Paths (Standardized)

* **FSR DLL**: `~/.cache/fsr4/amdxcffx64.dll`
* **Driver Cache**: `~/AMD/driver-dl`
* **Proton Tools**: `~/.local/share/Steam/compatibilitytools.d/`

# FSR4 Proton Util

FSR4 Proton Util is a maintenance utility that automates the retrieval of AMD FSR4 components and integrates them into optimized, hardware-aware Proton builds from the CachyOS project.



## Core Functionality

* **Hardware Probe**: Detects if the CPU supports **x86-64-v4** (AVX-512) or **x86-64-v3** (AVX2) to ensure the optimal Proton build is used.
* **Driver Scraping**: Targets the latest RX 9000 series product pages to locate and download full WHQL driver installers.
* **DLL Extraction**: Recovers `amdxcffx64.dll` from Windows installers for local injection.
* **Proton Integration**: Patches the internal `upscalers.py` and `compatibilitytool.vdf` files of a cloned Proton build.
* **System Cleanup**: Maintains a "Latest-Only" directory structure for both Proton tools and AMD installers.

## Usage

* **Full Setup**: `./fsr4_util.sh --full`
* **DLL Fetch**: `./fsr4_util.sh --fetch-dll`
* **Proton Rebuild**: `./fsr4_util.sh --rebuild`
* **Storage Purge**: `./fsr4_util.sh --clean-drivers`



## Steam Configuration

1.  **Restart Steam**.
2.  **Enable Compatibility**: Right-click game > Properties > Compatibility. Select the version labeled **[FSR4 Local]**.
3.  **Apply Launch Options**:
    ```bash
    PROTON_FSR4_UPGRADE=local %command%
    ```



## Technical Paths (Standardized)

* **FSR DLL**: `~/.cache/fsr4/amdxcffx64.dll`
* **Driver Cache**: `~/AMD/driver-dl`
* **Proton Tools**: `~/.local/share/Steam/compatibilitytools.d/` (or Flatpak equivalent)

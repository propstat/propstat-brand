#!/bin/sh
set -eu

# CI COLORS
PS_DARK_BLUE=$(printf '\033[38;2;0;40;85m')       # #002855
PS_LIGHT_BLUE=$(printf '\033[38;2;94;147;219m')   # #5E93DB
PS_GREY=$(printf '\033[38;2;63;68;68m')           # #3F4444
PS_SKY_BLUE=$(printf '\033[38;2;221;229;237m')    # #DDE5ED

# INTERFACE COLORS
PS_RED=$(printf '\033[38;2;218;41;28m')            # #DA291C
PS_ORANGE=$(printf '\033[38;2;253;170;99m')        # #FDAA63
PS_YELLOW=$(printf '\033[38;2;250;224;83m')        # #FAE053
PS_GREEN=$(printf '\033[38;2;92;170;127m')         # #5CAA7F

# TERMINAL FORMATTING
PS_BOLD=$(printf '\033[1m')
PS_DIM=$(printf '\033[2m')
NC=$(printf '\033[0m')

#=========================================================
# Branding Element and License Declaration
#=========================================================

cat << EOF
=========================================================

            ${PS_DARK_BLUE}${PS_BOLD}ii${PS_LIGHT_BLUE}%%%%%%%             ${PS_DARK_BLUE}i${PS_LIGHT_BLUE}%%%%%%%${NC}           
           ${PS_DARK_BLUE}${PS_BOLD}iiii${PS_LIGHT_BLUE}%%%%%%%           ${PS_DARK_BLUE}iii${PS_LIGHT_BLUE}%%%%%%%${NC}          
          ${PS_DARK_BLUE}${PS_BOLD}iiiiii${PS_LIGHT_BLUE}%%%%%%%         ${PS_DARK_BLUE}iiiii${PS_LIGHT_BLUE}%%%%%%%${NC}         
         ${PS_DARK_BLUE}${PS_BOLD}iiiiiii ${PS_LIGHT_BLUE}%%%%%%%       ${PS_DARK_BLUE}iiiiii ${PS_LIGHT_BLUE}%%%%%%%${NC}        
        ${PS_DARK_BLUE}${PS_BOLD}iiiiiii   ${PS_LIGHT_BLUE}%%%%%%%    ${PS_DARK_BLUE}iiiiiii   ${PS_LIGHT_BLUE}%%%%%%%${NC}       
       ${PS_DARK_BLUE}${PS_BOLD}iiiiiii     ${PS_LIGHT_BLUE}%%%%%%%  ${PS_DARK_BLUE}iiiiiii     ${PS_LIGHT_BLUE}%%%%%%%${NC}      
      ${PS_DARK_BLUE}${PS_BOLD}iiiiiii       ${PS_LIGHT_BLUE}%%%%%%%${PS_DARK_BLUE}iiiiii        ${PS_LIGHT_BLUE}%%%%%%%${NC}     
     ${PS_DARK_BLUE}${PS_BOLD}iiiiiii         ${PS_LIGHT_BLUE}%%%%%%%${PS_DARK_BLUE}iiii          ${PS_LIGHT_BLUE}%%%%%%%${NC}    
    ${PS_DARK_BLUE}${PS_BOLD}iiiiiii           ${PS_LIGHT_BLUE}%%%%%%%${PS_DARK_BLUE}ii            ${PS_LIGHT_BLUE}%%%%%%%${NC}   
   ${PS_DARK_BLUE}${PS_BOLD}iiiiiiiiiiiiiiiiiiii${PS_LIGHT_BLUE}%%%%%%*%%%%%%%%%%%%%%%%%%%%%${NC}  
  ${PS_DARK_BLUE}${PS_BOLD}iiiiiiiiiiiiiiiiiiiiii${PS_LIGHT_BLUE}%%%%%%%%%%%%%%%%%%%%%%%%%%%%${NC}
 ${PS_DARK_BLUE}${PS_BOLD}iiiiiiiiiiiiiiiiiiiiiiii${PS_LIGHT_BLUE}%%%%%%%%%%%%%%%%%%%%%%%%%%%%${NC}
                                                   
${PS_DARK_BLUE}${PS_BOLD}iiiii  iiiiii iiiiii  iiiii  iiiiii iiiiii  iii  iiiiii${NC}
${PS_DARK_BLUE}${PS_BOLD}ii  ii ii  ii ii  ii  ii  ii  ii     ii    ii ii   ii${NC}  
${PS_DARK_BLUE}${PS_BOLD}iiiii  iiiiii ii  ii  iiiii     ii   ii   iiiiiii  ii${NC}  
${PS_DARK_BLUE}${PS_BOLD}ii     ii  ii iiiiii  ii     iiiiii  ii   ii   ii  ii${NC}  

=========================================================
${PS_GREEN}${PS_BOLD}Tailwind CSS CLI Installer${NC}
=========================================================
Non-Commercial use is free of charge, please consult our
license for commercial use.
Please use the following link to view the license:
https://github.com/propstat/server-templates?tab=License-1-ov-file
=========================================================
${PS_RED}${PS_BOLD}YOU ARE DOWNLOADING MATERIAL COVERED BY COPYRIGHT AND${NC}
${PS_RED}${PS_BOLD}LICENSED UNDER THE PROPSTAT LICENSE. IF YOU CONTINUE${NC}
${PS_RED}${PS_BOLD}YOU AGREE TO THE LICENSE TERMS.${NC}
=========================================================

EOF

REPO="tailwindlabs/tailwindcss"
INSTALL_DIR="/usr/local/bin"
BINARY_NAME="tailwind-cli"
TARGET_PATH="${INSTALL_DIR}/${BINARY_NAME}"

# Ensure required tools are available
for cmd in curl uname awk grep; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        printf "Error: Required command '%s' is not installed.\n" "$cmd" >&2
        exit 1
    fi
done

# Helper to compute SHA-256 across Linux and macOS
get_sha256() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        printf "Error: Neither sha256sum nor shasum found.\n" >&2
        exit 1
    fi
}

# 1. Detect OS and Architecture
OS=$(uname -s)
ARCH=$(uname -m)

case "$OS" in
    Linux)  OS_TAG="linux" ;;
    Darwin) OS_TAG="macos" ;;
    *)
        printf "Error: Unsupported OS '%s'. Only Linux and macOS are supported.\n" "$OS" >&2
        exit 1
        ;;
esac

case "$ARCH" in
    x86_64|amd64)  ARCH_TAG="x64" ;;
    arm64|aarch64) ARCH_TAG="arm64" ;;
    *)
        printf "Error: Unsupported architecture '%s'.\n" "$ARCH" >&2
        exit 1
        ;;
esac

ASSET_NAME="tailwindcss-${OS_TAG}-${ARCH_TAG}"

# 2. Fetch the latest release tag via GitHub redirect (avoids API rate limits)
printf "Checking latest Tailwind CSS release...\n"
LATEST_URL=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest")
VERSION=$(printf "%s" "$LATEST_URL" | awk -F'/' '{print $NF}')

if [ -z "$VERSION" ] || [ "$VERSION" = "latest" ]; then
    printf "Error: Could not determine the latest release version.\n" >&2
    exit 1
fi

printf "Latest version: %s (Target asset: %s)\n" "$VERSION" "$ASSET_NAME"

# 3. Create temporary workspace and ensure cleanup on exit
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

# 4. Download sha256sums.txt from the release
CHECKSUMS_URL="https://github.com/${REPO}/releases/download/${VERSION}/sha256sums.txt"
CHECKSUMS_FILE="${TMP_DIR}/sha256sums.txt"

if ! curl -fsSL "$CHECKSUMS_URL" -o "$CHECKSUMS_FILE"; then
    printf "Error: Failed to download sha256sums.txt from %s\n" "$CHECKSUMS_URL" >&2
    exit 1
fi

# Extract expected checksum (strips leading './' if present in sha256sums.txt)
EXPECTED_HASH=$(awk -v asset="$ASSET_NAME" '{
    sub(/^\.\//, "", $2)
    if ($2 == asset) print $1
}' "$CHECKSUMS_FILE")

if [ -z "$EXPECTED_HASH" ]; then
    printf "Error: Checksum for '%s' not found in sha256sums.txt.\n" "$ASSET_NAME" >&2
    exit 1
fi

# 5. Check if existing binary is present and already matches the latest checksum
if [ -f "$TARGET_PATH" ]; then
    CURRENT_HASH=$(get_sha256 "$TARGET_PATH")
    if [ "$CURRENT_HASH" = "$EXPECTED_HASH" ]; then
        printf "tailwind-cli is already up to date (%s).\n" "$VERSION"
        exit 0
    fi
    printf "Existing binary checksum differs. Updating...\n"
else
    printf "tailwind-cli not found in %s. Installing...\n" "$INSTALL_DIR"
fi

# 6. Download binary to temporary directory
DOWNLOAD_URL="https://github.com/${REPO}/releases/download/${VERSION}/${ASSET_NAME}"
DOWNLOAD_PATH="${TMP_DIR}/${ASSET_NAME}"

printf "Downloading %s...\n" "$DOWNLOAD_URL"
curl -fL --progress-bar "$DOWNLOAD_URL" -o "$DOWNLOAD_PATH"

# 7. Verify checksum of the downloaded binary
DOWNLOADED_HASH=$(get_sha256 "$DOWNLOAD_PATH")

if [ "$DOWNLOADED_HASH" != "$EXPECTED_HASH" ]; then
    printf "Error: Checksum mismatch!\n  Expected: %s\n  Actual:   %s\n" "$EXPECTED_HASH" "$DOWNLOADED_HASH" >&2
    exit 1
fi

printf "Checksum verified (%s).\n" "$DOWNLOADED_HASH"

# 8. Install to /usr/local/bin and make executable (use sudo if not writable)
chmod +x "$DOWNLOAD_PATH"

if [ -w "$INSTALL_DIR" ]; then
    mv "$DOWNLOAD_PATH" "$TARGET_PATH"
else
    printf "Elevated permissions required to write to %s...\n" "$INSTALL_DIR"
    sudo mv "$DOWNLOAD_PATH" "$TARGET_PATH"
fi

printf "Successfully installed %s (%s) to %s\n" "$BINARY_NAME" "$VERSION" "$TARGET_PATH"
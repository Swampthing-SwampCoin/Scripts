#!/bin/bash

# Install_Update_Swamp-linux-x86_64.sh
#
# Installs and updates the SwampCoin binaries (swamp, swampd, etc.) as
# system-wide commands in /usr/local/bin by downloading the latest
# linux-x86_64 release zip from the Swampthing-SwampCoin/swamp GitHub repo.
#
# Run with -h or --help for usage information.

# Show help message
show_help() {
    cat <<EOF
Usage: $(basename "$0") [-install | -update | -h | --help]

This script installs or updates SwampCoin on Linux x86_64 systems.
The -install and -update options perform the same actions; both
download the latest release and overwrite any existing binaries in
/usr/local/bin.

It performs the following steps:
  1. Ensures required dependencies are installed (unzip, jq, curl, wget).
  2. Prompts you to choose between the main repo and the beta/mirror
     repo (defaults to the main repo).
  3. Queries the GitHub API for the latest release of the chosen repo
     and locates the linux-x86_64.zip asset.
  4. Downloads and extracts the release archive.
  5. Makes any extracted files starting with 'swamp' executable and
     installs them system-wide to /usr/local/bin (requires sudo),
     overwriting any existing versions.
  6. Cleans up the downloaded archive and prints the installed version.

After running, the 'swampd' and 'swamp-cli' commands will be available
on your PATH from /usr/local/bin.

When run with -update, after installing the new binaries the script
will print a notice telling you to stop the running daemon with
'swamp-cli stop', wait 15-30 seconds for it to shut down cleanly,
and then start the new swampd.

Options:
  -install      Install or update SwampCoin (same as -update).
  -update       Update or install SwampCoin (same as -install).
  -h, --help    Show this help message and exit.
EOF
}

# Parse arguments. Running with no arguments prints help and exits.
case "$1" in
    -h|--help|-help)
        show_help
        exit 0
        ;;
    -install|-update)
        MODE="$1"
        ;;
    "")
        show_help
        exit 0
        ;;
    *)
        echo "Unknown option: $1"
        echo
        show_help
        exit 1
        ;;
esac

# Configuration
MAIN_REPO="Swampthing-SwampCoin/swamp"
BETA_REPO="Swampthing-SwampCoin/swamp"
TARGET_DIR="/usr/local/bin"

# Prompt for which repo to use. Default is the main repo.
echo "----------------------------------------"
echo "Select which repository to use:"
echo "  1) Main repo   ($MAIN_REPO) [default]"
echo "  2) Beta/mirror ($BETA_REPO)"
echo "----------------------------------------"
read -r -p "Enter choice [1/2] (default 1): " REPO_CHOICE
case "$REPO_CHOICE" in
    2|b|B|beta|BETA)
        REPO="$BETA_REPO"
        echo "Using beta/mirror repo: $REPO"
        ;;
    *)
        REPO="$MAIN_REPO"
        echo "Using main repo: $REPO"
        ;;
esac

# 1. Ensure dependencies are installed
echo "Checking for dependencies..."
for pkg in unzip jq curl wget; do
    if ! command -v $pkg &> /dev/null; then
        echo "$pkg not found. Installing..."
        sudo apt-get update -qq
        sudo apt-get install -y $pkg
    fi
done

echo "Fetching latest release metadata from GitHub..."

# 2. Get the download URL for the linux-x86_64 zip
LATEST_URL=$(curl -s https://api.github.com/repos/$REPO/releases/latest | \
             jq -r '.assets[] | select(.name | contains("linux-x86_64.zip")) | .browser_download_url')

if [ -z "$LATEST_URL" ] || [ "$LATEST_URL" == "null" ]; then
    echo "Error: Could not find the latest linux-x86_64.zip release."
    exit 1
fi

FILE=$(basename "$LATEST_URL")

# 3. Download
echo "Downloading $FILE..."
wget -q --show-progress "$LATEST_URL"

# 4. Extract and Move
echo "Extracting and installing..."
unzip -o "$FILE"

# Make any file starting with 'swamp' executable
chmod +x swamp*

# Move to bin (requires sudo for system-wide access)
# Note: This will overwrite existing files in /usr/local/bin
sudo mv -f swamp* "$TARGET_DIR/"

# 5. Cleanup
rm "$FILE"

echo "----------------------------------------"
echo "Success! Latest version installed to $TARGET_DIR."
swampd --version 2>/dev/null || swamp --version

# If updating, notify the user how to restart the daemon with the new binary.
if [ "$MODE" = "-update" ]; then
    echo "----------------------------------------"
    echo "NOTICE: To finish the update, stop the running daemon with:"
    echo "    swamp-cli stop"
    echo "Wait 15-30 seconds for it to shut down cleanly, then start the"
    echo "new daemon, for example:"
    echo "    swampd"
    echo "----------------------------------------"
fi
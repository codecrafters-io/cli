#!/usr/bin/env bash

set -euo pipefail

# allow overriding the version
VERSION=${CODECRAFTERS_CLI_VERSION:-v54}

MUTED='\033[0;2m'
GREEN='\033[0;32m'
NC='\033[0m' # No Color

PLATFORM=$(uname -s)
ARCH=$(uname -m)

if [ "$PLATFORM" = "Darwin" ]; then
	OS=darwin
	OS_NAME=macOS
elif [ "${PLATFORM%% *}" = "Linux" ]; then
	OS=linux
	OS_NAME=Linux
else
	echo "This installer is only supported on Linux and MacOS."
	exit 1
fi

case "$ARCH" in
x86_64)
	ARCH=amd64
	;;
armv8* | arm64* | aarch64*)
	ARCH=arm64
	;;
*)
	echo "unsupported arch: $ARCH"
	exit 1
	;;
esac

if CURR_INSTALL=$(command -v codecrafters 2>/dev/null); then
	CURR_INSTALL_DIR=$(dirname "$CURR_INSTALL")
fi

INSTALL_DIR=${INSTALL_DIR:-${CURR_INSTALL_DIR:-/usr/local/bin}}
INSTALL_PATH=${INSTALL_PATH:-$INSTALL_DIR/codecrafters}
INSTALL_DIR=$(dirname "$INSTALL_PATH")

if command -v brew >/dev/null 2>&1 &&
	BREW_CELLAR=$(brew --cellar codecrafters 2>/dev/null); then
	for keg in "$BREW_CELLAR"/*/bin/codecrafters; do
		if [[ "$INSTALL_PATH" -ef "$keg" ]]; then
			cat >&2 <<-'EOF'
			Your existing CodeCrafters CLI installation is managed by Homebrew.

			To upgrade it, run:

			    brew upgrade codecrafters

			If Homebrew reports a trust error, first run:

			    brew trust --formula codecrafters-io/tap/codecrafters
			EOF
			exit 1
		fi
	done
fi

DOWNLOAD_URL="https://github.com/codecrafters-io/cli/releases/download/${VERSION}/${VERSION}_${OS}_${ARCH}.tar.gz"

echo -e "Downloading ${GREEN}CodeCrafters CLI ${MUTED}(${VERSION})${NC}..."

if [ "$(id -u)" = "0" ]; then
	echo "Warning: this script is currently running as root. This is dangerous. "
	echo "         Instead run it as normal user. We will sudo as needed."
fi

if ! command -v curl >/dev/null; then
	echo "error: you do not have 'curl' installed which is required for this script."
	exit 1
fi

TEMP_FILE=$(mktemp "${TMPDIR:-/tmp}/.codecrafterscli.XXXXXXXX")
TEMP_FOLDER=$(mktemp -d "${TMPDIR:-/tmp}/.codecrafterscli-headers.XXXXXXXX")

cleanup() {
	echo -e "${NC}" # Ensure none of our colors leak
	rm -f "$TEMP_FILE"
	rm -rf "$TEMP_FOLDER"
}

trap cleanup EXIT

echo -e "${MUTED}" # Muted progress bar

HTTP_CODE=$(curl -SL --progress-bar "$DOWNLOAD_URL" --output "$TEMP_FILE" --write-out "%{http_code}")
if [ "$HTTP_CODE" -lt 200 ] || [ "$HTTP_CODE" -gt 299 ]; then
	echo -e "${NC}"
	echo "error: failed to download binary (HTTP $HTTP_CODE). This may be due to an unsupported platform (${PLATFORM}-${ARCH}) or a network issue."
	exit 1
fi

echo -e "${NC}"

tar xzf "$TEMP_FILE" -C "$TEMP_FOLDER" codecrafters

chmod 0755 "$TEMP_FOLDER/codecrafters"

if ! mkdir -p "$INSTALL_DIR" 2>/dev/null; then
	echo -e "${MUTED}Note:${NC} You might need to enter your ${OS_NAME} user password to install."
	sudo mkdir -p "$INSTALL_DIR"
fi

if ! mv "$TEMP_FOLDER/codecrafters" "$INSTALL_PATH" 2>/dev/null; then
	echo -e "${MUTED}Note:${NC} You might need to enter your ${OS_NAME} user password to install."
	sudo mv "$TEMP_FOLDER/codecrafters" "$INSTALL_PATH"
fi

echo ""
echo -e "${GREEN}✔︎${NC} CodeCrafters CLI installed! ${MUTED}Version: $("$INSTALL_PATH" --version)${NC}"

hash -r
RESOLVED_INSTALL=$(command -v codecrafters 2>/dev/null || true)
if [[ "${INSTALL_PATH##*/}" != codecrafters ]]; then
	RUN_PATH=$INSTALL_PATH
	if [[ "$RUN_PATH" != */* ]]; then
		RUN_PATH=./$RUN_PATH
	fi
	echo ""
	printf '%bWarning:%b The installed executable is named %s.\n' "$MUTED" "$NC" "${INSTALL_PATH##*/}"
	printf '         Run it directly with %q\n' "$RUN_PATH"
elif [[ -z "$RESOLVED_INSTALL" ]]; then
	echo ""
	echo -e "${MUTED}Warning:${NC} Installed to ${INSTALL_PATH}, but 'codecrafters' is not in your PATH."
	echo -e "         Add ${INSTALL_DIR} to your PATH to run it directly."
elif ! [[ "$INSTALL_PATH" -ef "$RESOLVED_INSTALL" ]]; then
	echo ""
	echo -e "${MUTED}Warning:${NC} Installed to ${INSTALL_PATH}, but 'codecrafters' currently resolves to ${RESOLVED_INSTALL}."
	echo -e "         Your new installation will be shadowed unless ${INSTALL_DIR} appears earlier in your PATH."
fi

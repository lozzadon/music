#!/usr/bin/env bash
set -euo pipefail

# Installer for Music by flex (flex-music) from public GitHub Releases.
#
# Quick install (latest release):
#   curl -fsSL https://raw.githubusercontent.com/lozzadon/music/main/install.sh | bash
#
# Usage:
#   ./install.sh                           # Install local .deb if present, else download latest release
#   ./install.sh <path/to/flex-music.deb>  # Install a specific local .deb file
#   ./install.sh --version v1.0.0          # Download and install a specific release tag
#   ./install.sh --repo owner/repo         # Override release repository (default: lozzadon/music)
#   ./install.sh --uninstall               # Uninstall flex-music

REPO="lozzadon/music"
PKG_NAME="flex-music"
VERSION="latest"
LOCAL_DEB=""
UNINSTALL=false

print_usage() {
  cat <<'EOF'
Installer for Music by flex (flex-music) on Debian / Ubuntu Linux.

Quick install (latest public release):
  curl -fsSL https://raw.githubusercontent.com/lozzadon/music/main/install.sh | bash

Options:
  <path/to/flex-music.deb>  Install a specific local .deb file
  -v, --version <tag>       Download and install a specific release tag (e.g. v1.0.0)
  --repo <owner/repo>       Override GitHub release repository (default: lozzadon/music)
  --uninstall, --remove     Uninstall flex-music
  -h, --help                Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version|-v)
      [[ $# -ge 2 ]] || { echo "Error: --version requires a tag argument." >&2; exit 1; }
      VERSION="$2"
      shift 2
      ;;
    --repo)
      [[ $# -ge 2 ]] || { echo "Error: --repo requires an owner/repo argument." >&2; exit 1; }
      REPO="$2"
      shift 2
      ;;
    --uninstall|--remove)
      UNINSTALL=true
      shift
      ;;
    -h|--help)
      print_usage
      exit 0
      ;;
    *.deb)
      LOCAL_DEB="$1"
      shift
      ;;
    *)
      echo "Error: unknown argument: $1" >&2
      echo "Run with --help for usage." >&2
      exit 1
      ;;
  esac
done

if ! command -v apt-get >/dev/null 2>&1 || ! command -v dpkg >/dev/null 2>&1; then
  echo "Error: this installer requires Debian/Ubuntu (apt-get and dpkg)." >&2
  exit 1
fi

if [[ "$(id -u)" -eq 0 ]]; then
  SUDO=""
else
  if ! command -v sudo >/dev/null 2>&1; then
    echo "Error: sudo is required when not running as root." >&2
    exit 1
  fi
  SUDO="sudo"
fi

if [[ "${UNINSTALL}" == true ]]; then
  echo "==> Uninstalling ${PKG_NAME}..."
  ${SUDO} apt-get remove -y "${PKG_NAME}"
  echo "==> ${PKG_NAME} has been uninstalled."
  exit 0
fi

ARCH="$(dpkg --print-architecture)"
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "${SCRIPT_PATH}" && -f "${SCRIPT_PATH}" ]]; then
  SCRIPT_DIR="$(cd -- "$(dirname -- "${SCRIPT_PATH}")" && pwd)"
fi

TMP_DIR=""
cleanup() {
  if [[ -n "${TMP_DIR}" && -d "${TMP_DIR}" ]]; then
    rm -rf "${TMP_DIR}"
  fi
}
trap cleanup EXIT

# Auto-detect a local .deb when running from disk without --version
if [[ -z "${LOCAL_DEB}" && "${VERSION}" == "latest" ]]; then
  CANDIDATES=("${PWD}/${PKG_NAME}_"*"_${ARCH}.deb")
  if [[ -n "${SCRIPT_DIR}" ]]; then
    CANDIDATES+=("${SCRIPT_DIR}/${PKG_NAME}_"*"_${ARCH}.deb" "${SCRIPT_DIR}/dist/${PKG_NAME}_"*"_${ARCH}.deb")
  fi
  for candidate in "${CANDIDATES[@]}"; do
    if [[ -f "${candidate}" ]]; then
      LOCAL_DEB="${candidate}"
      break
    fi
  done
fi

DEB_PATH=""
CHECKSUM_FILE=""

if [[ -n "${LOCAL_DEB}" ]]; then
  if [[ ! -f "${LOCAL_DEB}" ]]; then
    echo "Error: .deb file not found: ${LOCAL_DEB}" >&2
    exit 1
  fi
  DEB_PATH="$(realpath "${LOCAL_DEB}")"
  LOCAL_DIR="$(dirname -- "${DEB_PATH}")"
  if [[ -f "${LOCAL_DIR}/SHA256SUMS.txt" ]]; then
    CHECKSUM_FILE="${LOCAL_DIR}/SHA256SUMS.txt"
  fi
  echo "==> Using local package: ${DEB_PATH}"
else
  if ! command -v curl >/dev/null 2>&1; then
    echo "Error: curl is required to download releases from GitHub." >&2
    exit 1
  fi

  TMP_DIR="$(mktemp -d)"

  if [[ "${VERSION}" == "latest" ]]; then
    API_URL="https://api.github.com/repos/${REPO}/releases/latest"
  else
    API_URL="https://api.github.com/repos/${REPO}/releases/tags/${VERSION}"
  fi

  echo "==> Fetching release info (${VERSION}) from https://github.com/${REPO}..."
  RELEASE_JSON="$(curl -fsSL -H "Accept: application/vnd.github+json" "${API_URL}")" || {
    echo "Error: failed to fetch release metadata from ${API_URL}." >&2
    echo "Verify that release '${VERSION}' exists in public repo '${REPO}'." >&2
    exit 1
  }

  DEB_URL="$(printf '%s\n' "${RELEASE_JSON}" \
    | grep -oE '"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | sed -E 's/^"browser_download_url"[[:space:]]*:[[:space:]]*"([^"]*)"$/\1/' \
    | grep -E "/${PKG_NAME}_[^/]*_${ARCH}\.deb$" \
    | head -n 1 || true)"

  if [[ -z "${DEB_URL}" ]]; then
    echo "Error: no '${PKG_NAME}_*_${ARCH}.deb' asset found in release '${VERSION}' of ${REPO}." >&2
    exit 1
  fi

  SUMS_URL="$(printf '%s\n' "${RELEASE_JSON}" \
    | grep -oE '"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | sed -E 's/^"browser_download_url"[[:space:]]*:[[:space:]]*"([^"]*)"$/\1/' \
    | grep -E '/SHA256SUMS\.txt$' \
    | head -n 1 || true)"

  DEB_NAME="$(basename -- "${DEB_URL}")"
  DEB_PATH="${TMP_DIR}/${DEB_NAME}"

  echo "==> Downloading ${DEB_NAME}..."
  curl -fsSL "${DEB_URL}" -o "${DEB_PATH}"

  if [[ -n "${SUMS_URL}" ]]; then
    if curl -fsSL "${SUMS_URL}" -o "${TMP_DIR}/SHA256SUMS.txt"; then
      CHECKSUM_FILE="${TMP_DIR}/SHA256SUMS.txt"
    fi
  fi
fi

if [[ -n "${CHECKSUM_FILE}" ]] && command -v sha256sum >/dev/null 2>&1; then
  echo "==> Verifying SHA256 checksum..."
  DEB_BASENAME="$(basename -- "${DEB_PATH}")"
  if grep -q " ${DEB_BASENAME}\$" "${CHECKSUM_FILE}"; then
    (cd "$(dirname -- "${DEB_PATH}")" && grep " ${DEB_BASENAME}\$" "${CHECKSUM_FILE}" | sha256sum -c -)
  fi
fi

echo "==> Installing ${DEB_PATH} (and resolving runtime dependencies)..."
${SUDO} apt-get update -qq
${SUDO} apt-get install -y "${DEB_PATH}"

echo ""
echo "Music by flex installed successfully!"
echo "Launch it from your application menu or run: flex_music"

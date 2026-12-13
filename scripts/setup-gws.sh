#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_PATH="${SCRIPT_DIR}/gws/client_secret.json.tpl"
CONFIG_DIR="${HOME}/.config/gws"
OUTPUT_PATH="${CONFIG_DIR}/client_secret.json"

if ! command -v op >/dev/null 2>&1; then
  echo "Error: 1Password CLI (op) is not installed." >&2
  exit 1
fi

if ! command -v gws >/dev/null 2>&1; then
  echo "Error: Google Workspace CLI (gws) is not installed. Run 'mise install' first." >&2
  exit 1
fi

umask 077
mkdir -p "${CONFIG_DIR}"
chmod 700 "${CONFIG_DIR}"

echo "🔑 Writing ${OUTPUT_PATH} from 1Password..."
op inject --force -i "${TEMPLATE_PATH}" -o "${OUTPUT_PATH}"
chmod 600 "${OUTPUT_PATH}"

echo "📬 Starting gws Gmail login..."
gws auth login -s gmail

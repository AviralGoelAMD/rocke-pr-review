#!/usr/bin/env bash
# Download official AMD CDNA3 (gfx942) and CDNA4 (gfx950) ISA reference guides
# into this folder and extract searchable plain text for review agents.
set -euo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

CDNA4_URL="https://www.amd.com/content/dam/amd/en/documents/instinct-tech-docs/instruction-set-architectures/amd-instinct-cdna4-instruction-set-architecture.pdf"
CDNA3_URL="https://www.amd.com/content/dam/amd/en/documents/instinct-tech-docs/instruction-set-architectures/amd-instinct-mi300-cdna3-instruction-set-architecture.pdf"

fetch_one() {
  local name="$1" url="$2"
  local pdf="$dir/${name}.pdf" txt="$dir/${name}.txt"
  echo "Fetching ${name}..."
  curl -fsSL -A "Mozilla/5.0" -o "$pdf" "$url"
  if command -v pdftotext >/dev/null 2>&1; then
    pdftotext "$pdf" "$txt"
    echo "Ready: $pdf and $txt"
  else
    echo "Ready: $pdf (install poppler-utils / pdftotext to generate $txt)" >&2
  fi
}

fetch_one "cdna4-isa" "$CDNA4_URL"
fetch_one "cdna3-isa" "$CDNA3_URL"

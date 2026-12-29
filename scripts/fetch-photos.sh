#!/usr/bin/env bash
set -euo pipefail

# Prepares Resources/Photos/ from the pinned wurda-inscriptions photo release
# (photos-2026.12.28-2) as offline AVIF files (max 800 px) with 160 px list thumbs.
# Photos are gitignored.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${WURDA_PHOTOS_DIR:-${REPO_ROOT}/Resources/Photos}"
VENV_DIR="${WURDA_PHOTOS_VENV:-${REPO_ROOT}/.build/photos-venv}"
ARCHIVE_CACHE="${WURDA_PHOTOS_ARCHIVE_CACHE:-${REPO_ROOT}/.build/photos-archive}"

if [[ -n "${WURDA_PHOTOS_PYTHON:-}" ]]; then
  PYTHON_BIN="${WURDA_PHOTOS_PYTHON}"
else
  if [[ ! -x "${VENV_DIR}/bin/python" ]]; then
    mkdir -p "$(dirname "${VENV_DIR}")"
    python3 -m venv "${VENV_DIR}"
  fi
  "${VENV_DIR}/bin/pip" install --quiet -r "${SCRIPT_DIR}/requirements-photos.txt"
  PYTHON_BIN="${VENV_DIR}/bin/python"
fi

ARCHIVE_ARGS=(--archive-cache "${ARCHIVE_CACHE}")
if [[ -n "${WURDA_PHOTOS_ARCHIVE_PATH:-}" ]]; then
  ARCHIVE_ARGS=(--archive-path "${WURDA_PHOTOS_ARCHIVE_PATH}")
fi

"${PYTHON_BIN}" "${SCRIPT_DIR}/prepare-photos.py" \
  --mode avif \
  --max-dim 800 \
  --quality 45 \
  --out "${OUT_DIR}" \
  --expected-photos 2723 \
  --expected-inscriptions-with-photos 2666 \
  --expected-links-only 3983 \
  --expected-thumbs 2666 \
  --max-bytes 115000000 \
  "${ARCHIVE_ARGS[@]}"

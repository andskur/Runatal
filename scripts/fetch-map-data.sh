#!/usr/bin/env bash
set -euo pipefail

# Downloads the pinned offline map files (outline.json, points.json, facets.json),
# verifies exact byte sizes and SHA-256 digests, and installs them into
# Resources/Map/. Generated map files are gitignored and never committed.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${WURDA_MAP_DIR:-${REPO_ROOT}/Resources/Map}"
CACHE_DIR="${WURDA_MAP_CACHE:-${REPO_ROOT}/.build/map-cache}"
EXPECTED_INSCRIPTIONS=6690

POINTS_TAG="points-2026.12.30-1"
POINTS_URL="https://github.com/wurdanet/wurda-inscriptions/releases/download/${POINTS_TAG}/points.json"
POINTS_SIZE=191756
POINTS_SHA256="f4af07e9817c8f71b074f5fb89e1540a1f59a89287fcd6b16b8987eb6843072f"

FACETS_TAG="facets-2026.12.31-1"
FACETS_URL="https://github.com/wurdanet/wurda-inscriptions/releases/download/${FACETS_TAG}/facets.json"
FACETS_SIZE=152386
FACETS_SHA256="fdb53665930cd5a6d1e04271ed99983f489145a63a2767aa68f61fddce94a7c5"

OUTLINE_REF="e5aaad7"
OUTLINE_URL="https://raw.githubusercontent.com/wurdanet/wurda-web/${OUTLINE_REF}/public/map/outline.json"
OUTLINE_SIZE=449571
OUTLINE_SHA256="e94beb61f0b9819a7f89b6dc13912ff5c7441a0fc70c83415fa5b2b346029f46"

mkdir -p "${CACHE_DIR}" "${OUT_DIR}"

verify_file() {
  local path="$1"
  local expected_size="$2"
  local expected_sha="$3"
  local label="$4"

  local actual_size
  actual_size="$(wc -c < "${path}" | tr -d '[:space:]')"
  if [[ "${actual_size}" != "${expected_size}" ]]; then
    echo "error: ${label} size mismatch: expected ${expected_size}, got ${actual_size}" >&2
    return 1
  fi
  local actual_sha
  actual_sha="$(shasum -a 256 "${path}" | awk '{print $1}')"
  if [[ "${actual_sha}" != "${expected_sha}" ]]; then
    echo "error: ${label} SHA-256 mismatch: expected ${expected_sha}, got ${actual_sha}" >&2
    return 1
  fi
}

fetch_and_verify() {
  local url="$1"
  local name="$2"
  local expected_size="$3"
  local expected_sha="$4"
  local dest="${CACHE_DIR}/${name}"

  if [[ -f "${dest}" ]] && verify_file "${dest}" "${expected_size}" "${expected_sha}" "${name}" 2>/dev/null; then
    echo "ok (cached): ${name}"
    return 0
  fi

  echo "downloading: ${name}"
  rm -f "${dest}.tmp"
  curl --fail --location --silent --show-error --output "${dest}.tmp" "${url}"
  verify_file "${dest}.tmp" "${expected_size}" "${expected_sha}" "${name}"
  mv "${dest}.tmp" "${dest}"
}

fetch_and_verify "${POINTS_URL}" "points-${POINTS_TAG}.json" "${POINTS_SIZE}" "${POINTS_SHA256}"
fetch_and_verify "${FACETS_URL}" "facets-${FACETS_TAG}.json" "${FACETS_SIZE}" "${FACETS_SHA256}"
fetch_and_verify "${OUTLINE_URL}" "outline-${OUTLINE_REF}.json" "${OUTLINE_SIZE}" "${OUTLINE_SHA256}"

cp -f "${CACHE_DIR}/outline-${OUTLINE_REF}.json" "${OUT_DIR}/outline.json"
cp -f "${CACHE_DIR}/points-${POINTS_TAG}.json" "${OUT_DIR}/points.json"
cp -f "${CACHE_DIR}/facets-${FACETS_TAG}.json" "${OUT_DIR}/facets.json"

python3 - "${OUT_DIR}/points.json" "${OUT_DIR}/facets.json" "${EXPECTED_INSCRIPTIONS}" <<'PY'
import json
import sys

points_path, facets_path, expected_raw = sys.argv[1:4]
expected = int(expected_raw)

with open(points_path, "r", encoding="utf-8") as fh:
    points_doc = json.load(fh)
with open(facets_path, "r", encoding="utf-8") as fh:
    facets_doc = json.load(fh)

entries = facets_doc.get("entries", {})
points = points_doc.get("points", {})
if len(entries) != expected:
    sys.exit(f"error: expected {expected} facets entries, got {len(entries)}")

print(f"Verified map files written: {len(entries)} facets entries, {len(points)} points entries")
PY

ls -lh "${OUT_DIR}"

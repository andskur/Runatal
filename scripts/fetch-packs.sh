#!/usr/bin/env bash
set -euo pipefail

# Downloads the signed inscription packs and their detached .minisig signatures
# into Resources/Packs/ and verifies every SHA-256 digest.
# Packs are gitignored and never committed. No dictionary packs are bundled.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${WURDA_PACKS_DIR:-${REPO_ROOT}/Resources/Packs}"

mkdir -p "${OUT_DIR}"

download_and_verify() {
  local url="$1"
  local file="$2"
  local expected_sha="$3"
  local dest="${OUT_DIR}/${file}"

  if [[ -f "${dest}" ]]; then
    local existing_sha
    existing_sha="$(shasum -a 256 "${dest}" | awk '{print $1}')"
    if [[ "${existing_sha}" == "${expected_sha}" ]]; then
      echo "ok (cached): ${file}"
      return 0
    fi
  fi

  echo "downloading: ${file}"
  curl --fail --location --silent --show-error --output "${dest}.tmp" "${url}"
  echo "${expected_sha}  ${dest}.tmp" | shasum -a 256 -c -
  mv "${dest}.tmp" "${dest}"
}

# Elder Futhark / Proto-Norse inscriptions (G 88 Kylver, Og 178 Vadstena)
INS_PN_BASE="https://github.com/wurdanet/wurda-inscriptions/releases/download/2026.12.20-1"
download_and_verify "${INS_PN_BASE}/wurda-inscriptions-2026.12.20-1.wpk" "wurda-inscriptions-2026.12.20-1.wpk" "feba121100ad2f19f04de0b075d487cb2fadbbfdeb17504368597ad439cea375"
download_and_verify "${INS_PN_BASE}/wurda-inscriptions-2026.12.20-1.wpk.minisig" "wurda-inscriptions-2026.12.20-1.wpk.minisig" "014483e588625b644b0c3015b723ee4d3ee7b93243a17d3d4246f86b76ea8b59"

# Viking Age inscriptions (DR 239 Gorlev)
INS_VA_BASE="https://github.com/wurdanet/wurda-inscriptions/releases/download/viking-age-2026.12.25-4"
download_and_verify "${INS_VA_BASE}/wurda-inscriptions-viking-age-2026.12.25-4.wpk" "wurda-inscriptions-viking-age-2026.12.25-4.wpk" "8c60cfcde0e633cab8e75afb1ad0ac4910e09224ad95a978d9d64b4d0a11fe09"
download_and_verify "${INS_VA_BASE}/wurda-inscriptions-viking-age-2026.12.25-4.wpk.minisig" "wurda-inscriptions-viking-age-2026.12.25-4.wpk.minisig" "4eff317f55223bdf4748ad27d84a7f438df9d9daf7bfda9d8c62e82dba4cf2b7"

# Medieval inscriptions (N A104 Bo church, DE StOl8 Oldenburg)
INS_MED_BASE="https://github.com/wurdanet/wurda-inscriptions/releases/download/medieval-2026.12.25-4"
download_and_verify "${INS_MED_BASE}/wurda-inscriptions-medieval-2026.12.25-4.wpk" "wurda-inscriptions-medieval-2026.12.25-4.wpk" "7fa0a02d6dc8eb174c8c8fe180922e97da0696fdda07da7bb9ac2a3526cac02b"
download_and_verify "${INS_MED_BASE}/wurda-inscriptions-medieval-2026.12.25-4.wpk.minisig" "wurda-inscriptions-medieval-2026.12.25-4.wpk.minisig" "c87f0a20214e34280c158a53555a6b8adba77fff0ac0431985e6a4ca38b9e68d"

# Gotland medieval inscriptions
INS_GMED_BASE="https://github.com/wurdanet/wurda-inscriptions/releases/download/gotland-medieval-2026.12.25-4"
download_and_verify "${INS_GMED_BASE}/wurda-inscriptions-gotland-medieval-2026.12.25-4.wpk" "wurda-inscriptions-gotland-medieval-2026.12.25-4.wpk" "e0b69a7427c958a843d6b952f1bdf53c0ab7853249c29901e5ed9a28e558cced"
download_and_verify "${INS_GMED_BASE}/wurda-inscriptions-gotland-medieval-2026.12.25-4.wpk.minisig" "wurda-inscriptions-gotland-medieval-2026.12.25-4.wpk.minisig" "83e078efc43bb4b9dd3d604d072f28609111c93e104f3af07edf214f2a5ae8fc"

# Continental early runic inscriptions
INS_CONT_BASE="https://github.com/wurdanet/wurda-inscriptions-continental/releases/download/2026.12.27-1"
download_and_verify "${INS_CONT_BASE}/wurda-inscriptions-continental-2026.12.27-1.wpk" "wurda-inscriptions-continental-2026.12.27-1.wpk" "e40d0a4bc5ad0e3c5ca77170bda8f2f0d4dc4b247a503d8a6c74e500c27ac5c8"
download_and_verify "${INS_CONT_BASE}/wurda-inscriptions-continental-2026.12.27-1.wpk.minisig" "wurda-inscriptions-continental-2026.12.27-1.wpk.minisig" "2921c46f775335f954280b97019c0bc0855816aca9687a1e0d264a0e3260b6f2"

# Old English inscriptions (OE-GB-52 Thames scramasax)
INS_OE_BASE="https://github.com/wurdanet/wurda-inscriptions-continental/releases/download/2026.12.26-1"
download_and_verify "${INS_OE_BASE}/wurda-inscriptions-old-english-2026.12.26-1.wpk" "wurda-inscriptions-old-english-2026.12.26-1.wpk" "dbf21a6d679e05f7c7f9987caa79fd050bdc195d510e709ef21dbd22fbc44c19"
download_and_verify "${INS_OE_BASE}/wurda-inscriptions-old-english-2026.12.26-1.wpk.minisig" "wurda-inscriptions-old-english-2026.12.26-1.wpk.minisig" "20a8adea6e2effd93cc66b0f8845301086a4ad5b1cf19ed678c965fb9382607c"

# Signed rune-lore pack (poems, kennings, meanings)
RUNE_LORE_BASE="https://github.com/wurdanet/wurda-rune-lore/releases/download/2026.12.27-1"
download_and_verify "${RUNE_LORE_BASE}/wurda-rune-lore-2026.12.27-1.wpk" "wurda-rune-lore-2026.12.27-1.wpk" "afbac1e4be0e0010f4ffa3526660075d0c564085f3ccc2a25f4a4bddcfc61675"
download_and_verify "${RUNE_LORE_BASE}/wurda-rune-lore-2026.12.27-1.wpk.minisig" "wurda-rune-lore-2026.12.27-1.wpk.minisig" "bb5adffd6f66bd02d11c95c6f4895bb498e5ac36692fde448b9bad1f7d898d96"

echo "Verified packs ready in ${OUT_DIR}"

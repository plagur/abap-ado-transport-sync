#!/usr/bin/env bash
# Creates a user-friendly downloadable directory & ZIP archive matching the
# exact Git structure, with all SE24/SEGW diagrams co-located beside their
# ABAP and VS Code ADT / abapGit files.
#
# Usage:
#   ./scripts/download-bundle.sh [output_dir]
#   Default output_dir: ./dist/abap-ado-transport-sync

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${1:-${REPO_ROOT}/dist/abap-ado-transport-sync}"
ZIP_PATH="${OUT_DIR}.zip"

rm -rf "${OUT_DIR}" "${ZIP_PATH}"
mkdir -p "${OUT_DIR}"

cp "${REPO_ROOT}/.abapgit.xml" "${OUT_DIR}/"
cp "${REPO_ROOT}/README.md" "${OUT_DIR}/"
cp -R "${REPO_ROOT}/.vscode" "${OUT_DIR}/.vscode"
cp -R "${REPO_ROOT}/docs" "${OUT_DIR}/docs"
cp -R "${REPO_ROOT}/pipelines" "${OUT_DIR}/pipelines"
cp -R "${REPO_ROOT}/viewer" "${OUT_DIR}/viewer"
cp -R "${REPO_ROOT}/src" "${OUT_DIR}/src"

(
  cd "$(dirname "${OUT_DIR}")"
  zip -rq "$(basename "${ZIP_PATH}")" "$(basename "${OUT_DIR}")"
)

echo "Ready!"
echo "  Directory : ${OUT_DIR}"
echo "  ZIP bundle: ${ZIP_PATH}"

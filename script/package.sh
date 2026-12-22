#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
CODE_SIGN_IDENTITY=- ./script/build_and_run.sh --package
mkdir -p dist
ditto -c -k --norsrc --keepParent ".build/distribution/Mac Screenshot.app" dist/Mac-Screenshot.zip
cd dist
shasum -a 256 Mac-Screenshot.zip > Mac-Screenshot.zip.sha256
cat Mac-Screenshot.zip.sha256

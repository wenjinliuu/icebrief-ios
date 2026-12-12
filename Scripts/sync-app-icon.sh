#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
SOURCE_DIR="$ROOT_DIR/DesignAssets/AppIcon"
ASSET_DIR="$ROOT_DIR/IceBrief/Resources/AppIcon.icon/Assets"

mkdir -p "$ASSET_DIR"
cp "$SOURCE_DIR/ice-outer-cube.svg" "$ASSET_DIR/IceOuterCube.svg"
cp "$SOURCE_DIR/ice-inner-core.svg" "$ASSET_DIR/IceInnerCore.svg"
cp "$SOURCE_DIR/ice-brief-steps.svg" "$ASSET_DIR/IceBriefSteps.svg"

echo "Synced IceBrief Liquid Glass App Icon layers into AppIcon.icon."

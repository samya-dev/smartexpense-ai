#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/frontend"
command -v flutter >/dev/null 2>&1 || { echo "Flutter is required and must be on PATH." >&2; exit 1; }
if [[ ! -d android || ! -d ios ]]; then
  BACKUP="$(mktemp -d)"
  PRESERVE=(lib test assets pubspec.yaml analysis_options.yaml README.md)
  for item in "${PRESERVE[@]}"; do
    [[ -e "$item" ]] && cp -R "$item" "$BACKUP/"
  done
  restore_project_sources() {
    for item in "${PRESERVE[@]}"; do
      if [[ -e "$item" ]]; then rm -rf "$item"; fi
      if [[ -e "$BACKUP/$item" ]]; then cp -R "$BACKUP/$item" "$item"; fi
    done
    rm -rf "$BACKUP"
  }
  trap restore_project_sources EXIT
  flutter create --platforms=android,ios --org com.smartlab --project-name smartexpense_ai --no-pub .
  restore_project_sources
  trap - EXIT
fi
python3 "$ROOT/scripts/patch_mobile_platforms.py"
flutter pub get
echo "Bootstrap complete. Run: cd frontend && flutter run"

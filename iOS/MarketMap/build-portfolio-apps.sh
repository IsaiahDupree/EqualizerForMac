#!/bin/bash
set -euo pipefail

ios_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
derived_root="${IOS_MARKETMAP_DERIVED_DATA_DIR:-${TMPDIR:-/tmp}/ios-marketmap-derived-data}"
destination="generic/platform=iOS Simulator"
selected_project=""

while (($#)); do
  case "$1" in
    --project)
      [[ $# -ge 2 ]] || { printf 'Missing project ID after --project\n' >&2; exit 2; }
      selected_project="$2"
      shift 2
      ;;
    --list)
      awk -F'|' 'NF >= 3 { print $1 }' <<'PROJECTS'
ScreenshotScout|ScreenshotScout|Utilities/ScreenshotScout/project.yml
MeetingNotes|MeetingNotes|Utilities/MeetingNotes/project.yml
TrackStudy|TrackStudy|Utilities/TrackStudy/project.yml
MusicFileDiscovery|MusicFileDiscovery|Utilities/MusicFileDiscovery/project.yml
SpokenStudy|SpokenStudy|Utilities/SpokenStudy/project.yml
VideoStudy|VideoStudy|Utilities/VideoStudy/project.yml
ZoneCoach|ZoneCoach|Utilities/ZoneCoach/project.yml
LifeStageJournal|LifeStageJournal|Utilities/LifeStageJournal/project.yml
ReceiptVault|ReceiptVault|Utilities/ReceiptVault/project.yml
CreatorCapture|CreatorCapture|Utilities/CreatorCapture/project.yml
PersonalInventory|PersonalInventory|Utilities/PersonalInventory/project.yml
PocketBrief|PocketBrief|Utilities/PocketBrief/project.yml
RAWStudio|RAWStudio|Utilities/RAWStudio/project.yml
PROJECTS
      exit 0
      ;;
    *)
      printf 'Unknown argument: %s\nUsage: %s [--list] [--project ProjectID]\n' "$1" "$0" >&2
      exit 2
      ;;
  esac
done

if ! xcodebuild -showsdks >/dev/null 2>&1; then
  printf 'Xcode SDK discovery failed. Complete Xcode first-use setup before building.\n' >&2
  exit 2
fi

built_count=0
while IFS='|' read -r project scheme spec; do
  [[ -n "$project" ]] || continue
  [[ -z "$selected_project" || "$selected_project" == "$project" ]] || continue
  project_directory="$(dirname "$ios_root/$spec")"
  printf '\nGenerating %s from %s\n' "$scheme" "$spec"
  xcodegen generate --spec "$ios_root/$spec" --project "$project_directory"
  printf '\nBuilding %s for %s\n' "$scheme" "$destination"
  xcodebuild \
    -project "$project_directory/$(basename "$project_directory").xcodeproj" \
    -scheme "$scheme" \
    -destination "$destination" \
    -derivedDataPath "$derived_root/$scheme" \
    -jobs 1 \
    CODE_SIGNING_ALLOWED=NO \
    -quiet build
  built_count=$((built_count + 1))
done <<'PROJECTS'
ScreenshotScout|ScreenshotScout|Utilities/ScreenshotScout/project.yml
MeetingNotes|MeetingNotes|Utilities/MeetingNotes/project.yml
TrackStudy|TrackStudy|Utilities/TrackStudy/project.yml
MusicFileDiscovery|MusicFileDiscovery|Utilities/MusicFileDiscovery/project.yml
SpokenStudy|SpokenStudy|Utilities/SpokenStudy/project.yml
VideoStudy|VideoStudy|Utilities/VideoStudy/project.yml
ZoneCoach|ZoneCoach|Utilities/ZoneCoach/project.yml
LifeStageJournal|LifeStageJournal|Utilities/LifeStageJournal/project.yml
ReceiptVault|ReceiptVault|Utilities/ReceiptVault/project.yml
CreatorCapture|CreatorCapture|Utilities/CreatorCapture/project.yml
PersonalInventory|PersonalInventory|Utilities/PersonalInventory/project.yml
PocketBrief|PocketBrief|Utilities/PocketBrief/project.yml
RAWStudio|RAWStudio|Utilities/RAWStudio/project.yml
PROJECTS

if [[ -n "$selected_project" && "$built_count" -eq 0 ]]; then
  printf 'Unknown project ID: %s\nRun %s --list to see available projects.\n' "$selected_project" "$0" >&2
  exit 2
fi

printf '\nBuilt %s market-map app scheme(s) successfully. This command compiles only: it does not run tests, launch a simulator, install on a device, sign for distribution, publish, deploy, or start a cloud build.\n' "$built_count"

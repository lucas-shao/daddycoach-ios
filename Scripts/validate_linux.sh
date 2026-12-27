#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

echo "== project.yml =="
python3 - <<'PY'
import sys
try:
    import yaml
except ImportError:
    import json, pathlib
    print("PyYAML missing, falling back to key checks")
    text = pathlib.Path("project.yml").read_text()
    required = [
        "iOS: \"17.0\"",
        "NSCameraUsageDescription",
        "NSPhotoLibraryUsageDescription",
        "NSMicrophoneUsageDescription",
        "NSSpeechRecognitionUsageDescription",
        "NSAppTransportSecurity",
        "NSAllowsLocalNetworking",
        "UIInterfaceOrientationLandscapeLeft",
        "UIInterfaceOrientationPortrait",
        "Packages/Core",
        "Packages/AppleClient",
    ]
    missing = [k for k in required if k not in text]
    if missing:
        print("MISSING", missing)
        sys.exit(1)
    if "NSAllowsArbitraryLoads" in text:
        print("NSAllowsArbitraryLoads must not be enabled")
        sys.exit(1)
    print("project.yml key checks passed")
    sys.exit(0)

with open("project.yml") as f:
    spec = yaml.safe_load(f)
assert spec["options"]["deploymentTarget"]["iOS"] == "17.0"
props = spec["targets"]["DaddyCoach"]["info"]["properties"]
for key in [
    "NSCameraUsageDescription",
    "NSPhotoLibraryUsageDescription",
    "NSMicrophoneUsageDescription",
    "NSSpeechRecognitionUsageDescription",
]:
    assert key in props and props[key], key
ats = props.get("NSAppTransportSecurity")
assert isinstance(ats, dict), "NSAppTransportSecurity"
assert ats.get("NSAllowsLocalNetworking") is True, "NSAllowsLocalNetworking"
assert "NSAllowsArbitraryLoads" not in ats, "NSAllowsArbitraryLoads must not be set"
orients = props["UISupportedInterfaceOrientations~ipad"]
for item in [
    "UIInterfaceOrientationLandscapeLeft",
    "UIInterfaceOrientationLandscapeRight",
    "UIInterfaceOrientationPortrait",
    "UIInterfaceOrientationPortraitUpsideDown",
]:
    assert item in orients, item
assert "Core" in spec["packages"] and "AppleClient" in spec["packages"]
print("project.yml structure OK")
PY

echo "== AppIcon =="
python3 - <<'PY'
import json, pathlib, struct, zlib
icon = pathlib.Path("App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")
contents = json.loads(pathlib.Path("App/Assets.xcassets/AppIcon.appiconset/Contents.json").read_text())
image = contents["images"][0]
assert image["idiom"] == "universal"
assert image["platform"] == "ios"
assert image["size"] == "1024x1024"
assert image["filename"] == "AppIcon-1024.png"
data = icon.read_bytes()
assert data[:8] == b"\x89PNG\r\n\x1a\n"
# IHDR
width, height, bit_depth, color_type = struct.unpack(">IIBB", data[16:26])
assert (width, height) == (1024, 1024), (width, height)
assert color_type == 2, f"AppIcon must be RGB without alpha, color_type={color_type}"
print("AppIcon 1024x1024 RGB opaque OK")
PY

echo "== gitignore xcodeproj =="
grep -q '\*.xcodeproj' .gitignore

echo "== required sources =="
required_files=(
  Packages/Core/Package.swift
  Packages/Core/Sources/Domain/BusinessDate.swift
  Packages/Core/Sources/Domain/FeatureFlags.swift
  Packages/Core/Sources/Algorithms/MVPCheckinPolicy.swift
  Packages/Core/Tests/CoreTests/MVPCheckinPolicyTests.swift
  Packages/Core/Sources/Wire/HTTPContract.swift
  Packages/Core/Sources/Algorithms/OutboxStateMachine.swift
  Packages/Core/Sources/Algorithms/OutboxScheduler.swift
  Packages/Core/Sources/Algorithms/ActivityTypeIdentity.swift
  Packages/Core/Sources/Algorithms/ActivityMetricDisplayPolicy.swift
  Packages/Core/Tests/CoreTests/CustomActivityAndSoftDeleteTests.swift
  Packages/Core/Sources/Algorithms/OutboxStartupMigration.swift
  Packages/Core/Sources/Algorithms/PendingOutboxPolicy.swift
  Packages/Core/Tests/CoreTests/PendingSyncFixTests.swift
  Packages/Core/Sources/Algorithms/WordAligner.swift
  Packages/Core/Sources/Algorithms/SelectionPolicy.swift
  Packages/Core/Sources/Algorithms/ImageGeometry.swift
  Packages/Core/Sources/Algorithms/MathTutorStateMachine.swift
  Packages/Core/Sources/Algorithms/HomeLoopPolicies.swift
  Packages/Core/Sources/Algorithms/HomeV6Policy.swift
  Packages/Core/Sources/Algorithms/HomeRecordEditPolicy.swift
  Packages/Core/Tests/CoreTests/HomeV6AndEditPolicyTests.swift
  App/Assets.xcassets/AppIcon.appiconset/Contents.json
  App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
  App/Resources/dad-avatar.png
  Packages/Core/Sources/Algorithms/TimeAnomalyPolicy.swift
  Packages/Core/Sources/Algorithms/EnglishScorePolicy.swift
  Packages/Core/Sources/Algorithms/WrongBookPolicy.swift
  Packages/Core/Sources/Algorithms/ChallengePolicy.swift
  Packages/Core/Sources/Algorithms/ParentGatePolicy.swift
  Packages/Core/Sources/Algorithms/PairingErrorPolicy.swift
  Packages/Core/Sources/Algorithms/ActivityTypePolicy.swift
  Packages/Core/Sources/Algorithms/ActivityTypeErrorPolicy.swift
  Packages/Core/Sources/Algorithms/ActivityHistoryPolicy.swift
  Packages/Core/Sources/Algorithms/PersonalBestPolicy.swift
  Packages/Core/Sources/Algorithms/GrowthDailyDetailPolicy.swift
  Packages/Core/Sources/Algorithms/GrowthCalendarPolicy.swift
  Packages/Core/Sources/Algorithms/DadNoteTextPolicy.swift
  Packages/Core/Sources/Algorithms/FamilyAssetPolicy.swift
  Packages/Core/Sources/Algorithms/ClientPerformancePolicy.swift
  Packages/Core/Tests/CoreTests/ClientPerformancePolicyTests.swift
  Packages/Core/Sources/Algorithms/PlaybackFormatPolicy.swift
  Packages/Core/Sources/Algorithms/AutoPlayPolicy.swift
  Packages/Core/Tests/CoreTests/PairingErrorPolicyTests.swift
  Packages/Core/Tests/CoreTests/GrowthAndActivityPagesTests.swift
  Packages/Core/Tests/CoreTests/UnifiedActivityAndDailyPoemTests.swift
  Packages/Core/Tests/CoreTests/GrowthCalendarPolicyTests.swift
  Packages/Core/Sources/Wire/JobResults.swift
  Packages/Core/Sources/Wire/MultipartForm.swift
  Packages/Core/Tests/CoreTests/Phase3ContractTests.swift
  Packages/Core/Tests/CoreTests/APIBaseURLTests.swift
  Packages/Core/Tests/CoreTests/FamilyAssetPolicyTests.swift
  Packages/Core/Tests/CoreTests/PlaybackFormatPolicyTests.swift
  Packages/Core/Tests/CoreTests/AutoPlayPolicyTests.swift
  Packages/AppleClient/Sources/Persistence/AutoPlayRecordStore.swift
  Packages/AppleClient/Package.swift
  Packages/AppleClient/Sources/DesignSystem/DesignTokens.swift
  Packages/AppleClient/Sources/Persistence/SwiftDataModels.swift
  Packages/AppleClient/Sources/Persistence/MediaFileStore.swift
  Packages/AppleClient/Sources/Networking/URLSessionTransport.swift
  Packages/AppleClient/Sources/Features/Home/HomeView.swift
  Packages/AppleClient/Sources/Features/Home/PendingSyncView.swift
  Packages/AppleClient/Sources/Features/WeeklyPlan/WeeklyPlanView.swift
  Packages/AppleClient/Sources/Features/Activity/RecordViews.swift
  Packages/AppleClient/Sources/Features/Activity/ActivityTypeManageView.swift
  Packages/AppleClient/Sources/Features/Growth/GrowthDailyDetailView.swift
  Packages/AppleClient/Sources/Features/Growth/GrowthCalendarView.swift
  Packages/AppleClient/Sources/Features/Growth/ActivityHistoryView.swift
  Packages/AppleClient/Sources/Features/Growth/PersonalBestViews.swift
  Packages/AppleClient/Sources/Repositories/AppSession+Growth.swift
  Packages/AppleClient/Sources/Features/Reason/IncompleteReasonView.swift
  Packages/AppleClient/Sources/Features/Celebration/CelebrationView.swift
  Packages/AppleClient/Sources/Features/Capture/CaptureFlowView.swift
  Packages/AppleClient/Sources/Features/Math/MathViews.swift
  Packages/AppleClient/Sources/Features/Math/WrongBookView.swift
  Packages/AppleClient/Sources/Features/Challenge/ChallengeViews.swift
  Packages/AppleClient/Sources/Features/English/EnglishViews.swift
  Packages/AppleClient/Sources/Features/Settings/SettingsViews.swift
  Packages/AppleClient/Sources/Features/Support/LearningCopy.swift
  Packages/AppleClient/Sources/Repositories/RecordMetricsSnapshot.swift
  Packages/AppleClient/Sources/MediaAudio/ImageCropper.swift
  Packages/Core/Sources/Algorithms/ShareCardSharePayloadPolicy.swift
  Packages/Core/Tests/CoreTests/ShareCardSharePayloadPolicyTests.swift
  Packages/AppleClient/Sources/Features/ShareCard/ShareCardExportService.swift
  Packages/AppleClient/Tests/AppleClientTests/ShareCardShareItemsTests.swift
  App/DaddyCoachApp.swift
)
for f in "${required_files[@]}"; do
  test -f "$f" || { echo "missing $f"; exit 1; }
done

echo "== no PlaceholderPage leftovers =="
if grep -R --include='*.swift' -n 'PlaceholderPage' Packages App UITests >/dev/null; then
  echo "PlaceholderPage should be fully removed"
  grep -R --include='*.swift' -n 'PlaceholderPage' Packages App UITests
  exit 1
fi

echo "== no committed xcodeproj =="
if git ls-files | grep -q '\.xcodeproj'; then
  echo "xcodeproj should not be tracked"
  exit 1
fi

echo "== single image share payload =="
python3 - <<'PY'
from pathlib import Path
source = Path("Packages/AppleClient/Sources/Features/ShareCard/ShareCardExportService.swift").read_text()
assert "activityItems: [image, provider]" not in source
assert "activityItems: [image]" not in source
assert source.count("ShareCardActivityItemFactory.makeController") == 2
assert source.count("UIActivityViewController(activityItems:") == 1
assert "activityItems: items" in source
print("share activityItems canonical factory OK")
PY

echo "== Core tests =="
if command -v swift >/dev/null 2>&1; then
  swift test --package-path Packages/Core
else
  echo "swift not installed"
  exit 1
fi

echo "Linux validation finished"

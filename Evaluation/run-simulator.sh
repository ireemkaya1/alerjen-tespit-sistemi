#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dataset="${1:?Provide the dataset Images directory}"
destination="${2:?Provide a new output JSON path}"
device="${3:-booted}"
[[ ! -e "$destination" ]] || { echo "Output already exists: $destination" >&2; exit 1; }
files=(IMG_7460.JPG IMG_7459.JPG IMG_7434.JPG IMG_7442.JPG IMG_7441.JPG IMG_7454.JPG IMG_7448.JPG IMG_7456.JPG)
if [[ "${4:-}" == "--all" ]]; then
    labels="${5:?Provide labels.csv with --all}"
    manifest="$(ruby -rcsv -e '
      rows = CSV.read(ARGV.fetch(0), headers: true, col_sep: ";", encoding: "bom|utf-8")
      files = rows.map { |row| row.fetch("Image") }
      abort "Expected 30 distinct JPEG filenames" unless files.size == 30 && files.uniq.size == 30 &&
        files.all? { |file| file.match?(/\AIMG_\d+\.JPG\z/) }
      puts files
    ' "$labels")"
    files=()
    while IFS= read -r image; do files+=("$image"); done <<< "$manifest"
fi
if [[ "${6:-}" == "--regional-pilot" ]]; then files=(IMG_7421.JPG IMG_7424.JPG IMG_7448.JPG IMG_7459.JPG); fi
stage="$(mktemp -d /tmp/alerjen-simulator.XXXXXX)"
app="$stage/AllergenEvaluation.app"
mkdir "$app"
for image in "${files[@]}"; do
    cp "$dataset/$image" "$app/"
done
cp Evaluation/SimulatorInfo.plist "$app/Info.plist"
cp AlerjenTespitSistemi/Data/allergens.json "$app/"
if [[ "${6:-}" == "--regional-pilot" ]]; then
    cp Evaluation/ocr-v2-phase3-reference-2026-12-15.json "$app/regional-references.json"
fi
sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
xcrun --sdk iphonesimulator swiftc -target "$(uname -m)-apple-ios26.4-simulator" \
    -sdk "$sdk" -module-cache-path "$stage/module-cache" -swift-version 5 -default-isolation MainActor \
    -enable-upcoming-feature MemberImportVisibility -D DEBUG \
    AlerjenTespitSistemi/Models/{Allergen,AllergenDetection,OCRResult}.swift \
    AlerjenTespitSistemi/Services/{ImagePrep,OCR,TextPrep,AllergenStore,AllergenDetector}.swift \
    Evaluation/{OCRReadingOrder,OCRRegion,RegionalOCR,RegionalEvidenceGuard,SimulatorRunner}.swift -o "$app/AllergenEvaluation"
bundle=com.iremkaya.AllergenEvaluation
token="$(uuidgen)"
xcrun simctl install "$device" "$app"
container="$(xcrun simctl get_app_container "$device" "$bundle" data)"
extra=()
case "${6:-}" in
    --reading-order|--regional-pilot|--regional-auto) extra=("$6") ;;
esac
xcrun simctl launch --terminate-running-process "$device" "$bundle" "$token" ${extra[@]+"${extra[@]}"} "${files[@]}"
result="$container/Documents/baseline-$token.json"
for ((attempt=0; attempt<240; attempt++)); do
    if [[ -f "$result" ]]; then
        cp -n "$result" "$destination"
        echo "Results: $destination"
        echo "Test bundle: $app"
        exit 0
    fi
    sleep 1
done
echo "No completed result for run $token. Inspect the $bundle process in the Simulator console." >&2
exit 1

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
labels="${1:?Provide labels.csv}"
stage="$(mktemp -d /tmp/alerjen-reference.XXXXXX)"
swiftc -module-cache-path "$stage/cache" \
    AlerjenTespitSistemi/Models/{Allergen,AllergenDetection}.swift \
    AlerjenTespitSistemi/Services/{AllergenStore,AllergenDetector,TextPrep}.swift \
    Evaluation/ReferenceReplay.swift -o "$stage/replay"
ruby -rcsv -rjson -e '
  rows = CSV.read(ARGV.fetch(0), headers: true, col_sep: ";", encoding: "bom|utf-8")
  puts JSON.generate(rows.to_h { |row| [row.fetch("Image"), row.fetch("Text")] })
' "$labels" | "$stage/replay"

require "csv"
require "json"
require "digest"

# Resolve CSV declarations at their documented level of specificity.
LABELS = {
  "Gluten" => ["gluten-cereals", nil], "Süt" => ["milk", nil],
  "Yumurta" => ["eggs", nil], "Balık" => ["fish", nil],
  "Soya" => ["soybeans", nil], "Susam" => ["sesame", nil],
  "Yer fıstığı" => ["peanuts", nil], "Kereviz" => ["celery", nil],
  "Hardal" => ["mustard", nil], "Badem" => ["tree-nuts", "almond"],
  "Fındık" => ["tree-nuts", "hazelnut"], "Ceviz" => ["tree-nuts", "walnut"],
  "Antep fıstığı" => ["tree-nuts", "pistachio"], "Kaju fıstığı" => ["tree-nuts", "cashew"],
  "Kabuklular (Karides)" => ["crustaceans", "shrimp"],
  "Kükürt dioksit ve sülfitler" => ["sulfur-dioxide-sulfites", nil],
  "Sert kabuklu meyveler" => ["tree-nuts", nil]
}.transform_keys(&:downcase).freeze

capture_path, labels_path, output_path = ARGV
abort "Usage: ruby Evaluation/compare.rb capture.json labels.csv new-result.json" unless ARGV.size == 3
capture = JSON.parse(File.read(capture_path))
labels = CSV.read(labels_path, headers: true, col_sep: ";", encoding: "bom|utf-8").group_by { |row| row.fetch("Image") }

def expected_from(row)
  result = {"Allergens" => "contains", "Trace" => "mayContain"}.flat_map do |field, kind|
    row.fetch(field).split(",").map(&:strip).reject { |name| name == "Belirtilmemiş" }.map do |name|
      # The named label does not identify a resolvable species or regulatory group.
      if name.downcase == "kuruyemiş kabuğu"
        next({label: name, classification: kind, source: field, status: "unscorable"})
      end
      group, member = LABELS.fetch(name.downcase)
      {label: name, groupID: group, memberID: member, classification: kind, source: field}
    end
  end
  if row.fetch("Text").match?(/Glüten içermez/i) ||
      (row.fetch("Image") == "IMG_7459.JPG" && row.fetch("Note").include?("Glutensiz ürün."))
    result << {label: "Gluten", groupID: "gluten-cereals", memberID: nil, classification: "negativeClaim", source: "Text/Note"}
  end
  result
end

capture["annotationSource"] = {file: File.basename(labels_path), sha256: Digest::SHA256.file(labels_path).hexdigest}
capture.fetch("runs").each do |run|
  rows = labels.fetch(run.fetch("image"), [])
  abort "Expected exactly one annotation for #{run.fetch('image')}" unless rows.size == 1
  manual = rows.first
  run["product"] = manual.fetch("Product")
  run["annotation"] = manual.to_h
  run["additionalImage"] = %w[IMG_7448.JPG IMG_7456.JPG].include?(run.fetch("image"))
  expected = expected_from(manual)
  run["expected"] = expected
  next unless %w[completed emptyOCR].include?(run.fetch("status"))

  actual = run.fetch("detections").flat_map do |group|
    group.fetch("evidence").map do |evidence|
      {groupID: group.fetch("groupID"), memberID: evidence.fetch("memberID"),
       classification: evidence.fetch("classification")}
    end
  end.uniq
  match = ->(target, hit) {
    target[:groupID] && target[:groupID] == hit[:groupID] && (target[:memberID].nil? || target[:memberID] == hit[:memberID])
  }
  comparison = expected.map do |target|
    next target if target[:status] == "unscorable"
    observed = actual.select { |hit| match.call(target, hit) }.map { |hit| hit[:classification] }.uniq
    status = if observed.include?(target[:classification])
      "matched"
    elsif observed.empty?
      "noEvidence"
    elsif observed == ["unresolved"]
      "unresolvedOnly"
    else
      "wrongContext"
    end
    target.merge(status: status, actualClassifications: observed)
  end
  unexpected = actual.reject { |hit| expected.any? { |target| match.call(target, hit) } }
  context_errors = actual.select do |hit|
    next false if hit[:classification] == "unresolved"
    relevant = expected.select { |target| match.call(target, hit) }
    !relevant.empty? && relevant.none? { |target| target[:classification] == hit[:classification] }
  end
  run["comparison"] = {
    expectedResults: comparison,
    missedAllergens: comparison.reject { |target| %w[matched unscorable].include?(target[:status]) },
    falsePositives: unexpected.select { |hit| %w[contains mayContain].include?(hit[:classification]) },
    unexpectedNegativeClaims: unexpected.select { |hit| hit[:classification] == "negativeClaim" },
    unexpectedUnresolved: unexpected.select { |hit| hit[:classification] == "unresolved" },
    contextClassificationErrors: context_errors
  }
end

File.open(output_path, File::WRONLY | File::CREAT | File::EXCL) do |file|
  file.puts JSON.pretty_generate(capture)
end

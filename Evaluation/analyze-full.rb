require "json"
require "set"

compared, replay_path, output = ARGV
abort "Usage: ruby Evaluation/analyze-full.rb compared.json replay.json new-result.json" unless ARGV.size == 3
data = JSON.parse(File.read(compared))
replay = JSON.parse(File.read(replay_path))
positive = %w[contains mayContain]

def key(item)
  [item.fetch("groupID"), item["memberID"], item.fetch("classification")]
end

def atoms(evidence, expected)
  evidence.each_with_object(Set.new) do |item, result|
    group, member, classification = key(item)
    next if group.nil?
    references = expected.select { |target| target["groupID"] == group }
    if references.any? { |target| target["memberID"] == member && !member.nil? } ||
        references.none? { |target| target["memberID"].nil? }
      result << [group, member, classification]
    else
      result << [group, nil, classification]
    end
  end
end

def ratio(numerator, denominator)
  denominator.zero? ? nil : (numerator.to_f / denominator).round(6)
end

def scores(tp, fp, fn)
  {tp: tp, fp: fp, fn: fn, precision: ratio(tp, tp + fp), recall: ratio(tp, tp + fn),
   f1: ratio(2 * tp, 2 * tp + fp + fn)}
end

def summarize(observations)
  count = ->(field) { observations.sum { |row| row.fetch(field) } }
  expected = count.call(:expected)
  captured = count.call(:captured)
  matched = count.call(:matched)
  unresolved = count.call(:unresolved)
  {
    expected: expected, captured: captured, matchedContext: matched, unresolvedOnly: unresolved,
    noEvidence: expected - captured, contextMisses: expected - matched, unscorable: count.call(:unscorable),
    termCaptureRate: ratio(captured, expected), correctContextRate: ratio(matched, expected),
    correctContextGivenCapture: ratio(matched, captured), unresolvedRate: ratio(unresolved, expected),
    noEvidenceRate: ratio(expected - captured, expected), contextMissRate: ratio(expected - matched, expected),
    unexpectedCandidates: count.call(:unexpected_candidates),
    unexpectedUnresolvedCandidates: count.call(:unexpected_unresolved),
    referencePositive: scores(count.call(:positive_tp), count.call(:positive_fp), count.call(:positive_fn)),
    referenceAllClaims: scores(matched, count.call(:claim_fp), expected - matched)
  }
end

runs = data.fetch("runs")
abort "Incomplete dataset capture" unless runs.size == 90 && runs.group_by { |run| run.fetch("image") }.size == 30 &&
  runs.group_by { |run| run.fetch("image") }.values.all? { |items| items.map { |item| item["mode"] }.sort == %w[enhanced grayscale original] }
observations = []
runs.each do |run|
  run.delete("additionalImage")
  next unless %w[completed emptyOCR].include?(run.fetch("status"))
  reference = run.fetch("expected").reject { |item| item["status"] == "unscorable" }
  expected = reference.map { |item| key(item) }.to_set
  actual_evidence = run.fetch("detections").flat_map { |group| group.fetch("evidence").map { |e| e.merge("groupID" => group["groupID"]) } }
  predicted = atoms(actual_evidence, reference)
  replayed = atoms(replay.fetch(run.fetch("image")), reference)
  run["referenceReplay"] = replay.fetch(run.fetch("image"))
  run["referenceReplayTriage"] = reference.filter_map do |item|
    label = key(item)
    next if predicted.include?(label)
    reason = if replayed.include?(label)
      "ocrOrLayoutSensitive"
    elsif run.fetch("annotation").fetch("Text").match?(/okunamad/i) ||
        run.fetch("annotation").fetch("Note").match?(/doğrulanmalı|referans metin eksik/i)
      "algorithmOrIncompleteReference"
    else
      "alsoMissedOnManualText"
    end
    item.merge("diagnosis" => reason)
  end

  groups = (expected | predicted).map(&:first).uniq
  groups << "unscorable" if reference.size != run.fetch("expected").size
  groups.each do |group|
    exp = expected.select { |atom| atom[0] == group }.to_set
    pred = predicted.select { |atom| atom[0] == group }.to_set
    identities = exp.map { |atom| atom.take(2) }.to_set
    positive_exp = exp.select { |atom| positive.include?(atom[2]) }.to_set
    positive_pred = pred.select { |atom| positive.include?(atom[2]) }.to_set
    observations << {
      image: run.fetch("image"), mode: run.fetch("mode"), group: group,
      expected: exp.size, matched: (exp & pred).size,
      captured: exp.count { |atom| pred.any? { |p| p.take(2) == atom.take(2) } },
      unresolved: exp.count { |atom| pred.select { |p| p.take(2) == atom.take(2) }.map(&:last).sort == ["unresolved"] },
      unexpected_candidates: (pred.map { |atom| atom.take(2) }.to_set - identities).size,
      unexpected_unresolved: pred.count { |atom| atom.last == "unresolved" && !identities.include?(atom.take(2)) },
      positive_tp: (positive_exp & positive_pred).size, positive_fp: (positive_pred - positive_exp).size,
      positive_fn: (positive_exp - positive_pred).size,
      claim_fp: (pred.reject { |atom| atom[2] == "unresolved" }.to_set - exp).size,
      unscorable: group == "unscorable" ? run.fetch("expected").size - reference.size : 0
    }
  end
end

data["metrics"] = {
  runStatuses: runs.group_by { |run| run.fetch("status") }.transform_values(&:size),
  total: summarize(observations),
  byMode: observations.group_by { |row| row[:mode] }.transform_values { |rows| summarize(rows) },
  byProduct: observations.group_by { |row| row[:image] }.transform_values { |rows|
    summarize(rows).merge(byMode: rows.group_by { |row| row[:mode] }.transform_values { |items| summarize(items) })
  },
  byAllergen: observations.reject { |row| row[:group] == "unscorable" }
    .group_by { |row| row[:group] }.transform_values { |rows| summarize(rows) },
  unassignedEvidenceCount: runs.sum { |run| run.fetch("detections", []).select { |group| group["groupID"].nil? }.sum { |group| group.fetch("evidence").size } },
  attribution: runs.flat_map { |run| run.fetch("referenceReplayTriage", []) }
    .group_by { |item| item.fetch("diagnosis") }.transform_values(&:size)
}

File.open(output, File::WRONLY | File::CREAT | File::EXCL) { |file| file.puts JSON.pretty_generate(data) }

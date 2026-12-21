# ML Context Classification V1

Date: 2026-12-21
Version: v0.4.0

## Dataset

- 108 development photographs
- 97 provisional product groups
- 292 eligible context classification samples
- 77 provisional training product groups
- Contains: 116 samples
- MayContain: 176 samples

## Machine Learning

- TF-IDF character n-grams (3-5)
- Logistic Regression
- Five-fold stratified group cross-validation
- Accuracy: 285/292 (97.60%)
- Macro F1: 97.51%
- Rule-based v0.3.1: 192/292 (65.75%)

These results are conditional on eligible detected groups
and do not represent end-to-end system accuracy.

## Web Auxiliary Training

- 41 additional context samples from 30 web products
- No improvement in paired development evaluation
- Web samples excluded from the final trained model

## Core ML Integration

- 18,389 features
- Python-Swift parity: 292/292
- Maximum probability difference: 1.289e-7
- Guard tests: 11/11 passed
- iOS Simulator build: successful
- Advisory confidence threshold: 0.75

ML suggestions do not overwrite rule-based classifications.

## Development Replay

- 324 runs across 108 photographs
- 167 advisory suggestions across 41 photographs
- 160 confirmed correct suggestions
- 7 unscored suggestions
- 0 confirmed incorrect suggestions
- 0 group-level rule result mismatches

## Limitations

- Development replay is in-sample.
- Independent holdout evaluation has not been performed.
- No new OCR was performed during replay.
- Unscored predictions are not confirmed correct.
- Product identities remain provisional.
- Model probabilities are not validated safety probabilities.

## Reproducibility

Training scripts, model artifacts, parity fixtures and
experiment outputs are preserved in the private v0.4.0
archive with SHA256 verification.

Model and configuration files are excluded from Git.
Restore both resources from the private archive before
building a version with ML advisory functionality enabled.

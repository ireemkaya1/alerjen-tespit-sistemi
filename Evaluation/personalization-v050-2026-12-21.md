# v0.5.0 - Personalized Allergy Profile and Risk Assessment

## Implemented Features

- Personalized allergy profile with 14 allergen groups.
- Local profile storage and persistence.
- Profile creation, editing and deletion.
- Personalized allergen assessment with seven result states.
- Dynamic reassessment after profile changes.
- Separate rule-based results and ML advisory suggestions.
- Evidence details and general allergen detection results.
- Stale scan result prevention.

## Validation

- Eight automated test suites passed.
- Fifteen synthetic risk assessment scenarios passed.
- Core ML guard tests: 11/11 passed.
- Python-Swift classification parity: 292/292.
- iOS Simulator build passed.

## Manual Simulator Tests

Device: iPhone 17, iOS 27.2.

All four manual test scenarios were confirmed by the developer:
profile persistence, real image scanning, personalized
results, dynamic reassessment and profile lifecycle.

Development image: IMG_7422.JPG.

## Restrictions and Limitations

- OCR and allergen detection algorithms unchanged.
- Core ML model and configuration unchanged.
- ML advisory threshold remains 0.75.
- ML suggestions do not override rule-based results.
- No new model training.
- Independent holdout not accessed in this phase.
- Physical device validation remains pending.
- Results do not guarantee product safety.
- Private model resources remain excluded from Git.

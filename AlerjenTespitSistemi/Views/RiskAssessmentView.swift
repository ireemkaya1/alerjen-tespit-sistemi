import SwiftUI

struct RiskAssessmentView: View {
    let inputState: RiskAssessmentInputState
    let personalization: RiskAssessmentLifecycle.Personalization
    let catalogNames: [String: String]
    let openProfile: () -> Void
    let openEvidence: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Kişiselleştirilmiş Alerjen Değerlendirmesi")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if let message = scanMessage {
                Label("Değerlendirme yapılamadı", systemImage: "xmark.circle")
                    .font(.subheadline.weight(.semibold))
                Text(message)
                    .font(.subheadline)
            }

            switch personalization {
            case .loadingProfile:
                ProgressView("Alerji profili yükleniyor…")
            case .profileUnavailable:
                Text("Alerji profili okunamadı. Profil durumunu kontrol edip tekrar deneyin.")
                Button("Profili Aç", action: openProfile)
            case .assessed(let assessment):
                switch assessment.profileState {
                case .notCreated:
                    Text("Kişiselleştirilmiş sonuçlar için bir alerji profili oluşturun.")
                    Button("Alerji Profili Oluştur", action: openProfile)
                case .empty:
                    Text("Profil kayıtlı, ancak seçili alerjen grubu olmadığı için kişiselleştirilmiş değerlendirme yapılamadı.")
                    Button("Profili Düzenle", action: openProfile)
                case .configured:
                    ForEach(assessment.selectedGroups) { group in
                        groupRow(group)
                    }
                }
            }

            Text("Bu sonuçlar fotoğraftan okunabilen etiket bilgisine dayanır. Ürünün güvenli olduğunu göstermez.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var scanMessage: String? {
        switch inputState {
        case .ocrNotPerformed: "Fotoğraf henüz okunmadı."
        case .ocrFailed: "Fotoğraftaki metin okunamadı. Tekrar deneyebilirsiniz."
        case .emptyOCR: "Fotoğrafta okunabilir metin bulunamadı."
        case .detectionFailed: "Metin okundu ancak alerjen incelemesi tamamlanamadı."
        case .ready: nil
        }
    }

    private func groupRow(_ group: AllergenRiskAssessment) -> some View {
        let status = presentation(for: group.status)
        return VStack(alignment: .leading, spacing: 6) {
            Text(catalogNames[group.groupID] ?? group.groupID)
                .font(.subheadline.bold())
                .accessibilityAddTraits(.isHeader)
            Label(status.title, systemImage: status.icon)
                .font(.subheadline.weight(.semibold))
            Text(status.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if let suggestion = group.mlSuggestion {
                VStack(alignment: .leading, spacing: 4) {
                    Label("ML yardımcı önerisi · Doğrulanmadı", systemImage: "brain")
                        .font(.footnote.weight(.semibold))
                    Text("Olası bağlam: \(suggestion.classification.title). Kural tabanlı sonuç aynı kalır.")
                        .font(.footnote)
                }
                .padding(.vertical, 4)
            }

            if group.detections.contains(where: { !$0.evidence.isEmpty }) {
                Button("Kanıtları Gör", systemImage: "text.magnifyingglass") {
                    openEvidence(group.groupID)
                }
                .font(.subheadline)
                .accessibilityHint(catalogNames[group.groupID] ?? group.groupID)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    }

    private func presentation(for status: RiskAssessmentStatus) -> (title: String, icon: String, description: String) {
        switch status {
        case .contains:
            ("İçeriyor beyanı", "exclamationmark.circle", "Okunan etikette bu gruptan bir alerjen için içerik beyanı bulundu.")
        case .mayContain:
            ("İçerebilir beyanı", "exclamationmark.triangle", "Okunan etikette bu grup için ihtiyati uyarı bulundu.")
        case .unresolved:
            ("Belirsiz beyan", "questionmark.circle", "Kanıtın grup düzeyindeki anlamı kesinleştirilemedi. Üyeye özgü olumsuz beyan gruba genellenmez.")
        case .negativeClaim:
            ("Olumsuz beyan", "minus.circle", "Okunan etikette grup düzeyinde olumsuz bir beyan bulundu. Bu, alerjenin üründe bulunmadığını doğrulamaz.")
        case .conflicting:
            ("Çelişkili beyan", "arrow.left.arrow.right.circle", "Çelişkili kanıt bulundu. Olumlu ve olumsuz kanıtları ayrıntıda birlikte inceleyebilirsiniz.")
        case .notDetected:
            ("Tespit edilmedi", "magnifyingglass", "Okunan metinde bu grup için eşleşen kanıt bulunmadı. Alerjen üründe bulunabilir.")
        case .unavailable:
            ("Değerlendirme yapılamadı", "xmark.circle", "Bu grup için kullanılabilir bir tarama sonucu yok.")
        }
    }
}

import SwiftUI

struct AllergyProfileView: View {
    let catalog: Result<AllergenStore, Error>

    private enum LoadState {
        case loading
        case failed(String)
        case ready(AllergyProfile?)
    }

    @Environment(\.dismiss) private var dismiss
    @State private var loadState = LoadState.loading
    @State private var draft = AllergyProfile()
    @State private var showDeleteConfirmation = false
    @State private var operationError: String?

    var body: some View {
        NavigationStack {
            Group {
                switch loadState {
                case .loading:
                    ProgressView("Profil yükleniyor…")
                case .failed(let message):
                    ContentUnavailableView {
                        Label("Profil yüklenemedi", systemImage: "exclamationmark.circle")
                    } description: {
                        Text(message)
                    } actions: {
                        Button("Tekrar Dene", action: load)
                    }
                case .ready(let savedProfile):
                    editor(savedProfile: savedProfile)
                }
            }
            .navigationTitle("Alerji Profili")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç", role: .cancel) { dismiss() }
                }
                if case .ready(let savedProfile) = loadState {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Kaydet") { save(replacing: savedProfile) }
                    }
                }
            }
            .alert("Profil işlemi tamamlanamadı", isPresented: Binding(
                get: { operationError != nil },
                set: { if !$0 { operationError = nil } }
            )) {
                Button("Tamam", role: .cancel) { operationError = nil }
            } message: {
                Text(operationError ?? "")
            }
        }
        .task { load() }
    }

    private func editor(savedProfile: AllergyProfile?) -> some View {
        Form {
            Section("Profil Durumu") {
                if let savedProfile {
                    Text(savedProfile.allergenGroupIDs.isEmpty
                         ? "Profil kayıtlı, alerjen grubu seçilmemiş."
                         : "Profil kayıtlı.")
                } else {
                    Text("Henüz profil oluşturulmadı.")
                }
                Text("Seçili alerjen grubu: \(draft.allergenGroupIDs.count)")
                    .monospacedDigit()
            }

            Section {
                ForEach(groups) { group in
                    Toggle(group.name, isOn: Binding(
                        get: { draft.allergenGroupIDs.contains(group.id) },
                        set: { selected in
                            if selected { draft.select(group.id) }
                            else { draft.deselect(group.id) }
                        }
                    ))
                }
            } header: {
                Text("Alerjen Grupları")
            } footer: {
                Text("Birden fazla grup seçebilirsiniz. Boş profil yalnızca seçim yapılmadığını gösterir.")
            }

            if let savedProfile {
                Section {
                    Button("Profili Sil", role: .destructive) { showDeleteConfirmation = true }
                        .confirmationDialog("Alerji profili silinsin mi?", isPresented: $showDeleteConfirmation,
                                            titleVisibility: .visible) {
                            Button("Profili Sil", role: .destructive) { delete(replacing: savedProfile) }
                            Button("Vazgeç", role: .cancel) {}
                        } message: {
                            Text("Kaydedilen alerjen seçimleri bu cihazdan silinecek.")
                        }
                }
            }
        }
    }

    private var groups: [Allergen] {
        (try? catalog.get().allergens.sorted { $0.order < $1.order }) ?? []
    }

    private func makeStore() throws -> AllergyProfileStore {
        try AllergyProfileStore(catalog: catalog.get().catalog)
    }

    private func load() {
        do {
            let savedProfile = try makeStore().load()
            draft = savedProfile ?? AllergyProfile()
            loadState = .ready(savedProfile)
        } catch is AllergenStoreError {
            loadState = .failed("Alerjen bilgi tabanı yüklenemedi.")
        } catch let error as AllergyProfileError {
            loadState = .failed(error.localizedDescription)
        } catch {
            loadState = .failed("Yerel profile erişilemedi. Cihazın kilidini açıp tekrar deneyin.")
        }
    }

    private func save(replacing savedProfile: AllergyProfile?) {
        update(replacing: savedProfile, failureMessage: "Profil kaydedilemedi. Tekrar deneyin.") {
            try $0.save(draft)
        }
    }

    private func delete(replacing savedProfile: AllergyProfile) {
        update(replacing: savedProfile, failureMessage: "Profil silinemedi. Tekrar deneyin.") {
            try $0.delete()
        }
    }

    private func update(
        replacing savedProfile: AllergyProfile?,
        failureMessage: String,
        action: (AllergyProfileStore) throws -> Void
    ) {
        do {
            let store = try makeStore()
            guard try store.load() == savedProfile else {
                operationError = "Kayıtlı profil değişti. Güncel profili görmek için ekranı yeniden açın."
                return
            }
            try action(store)
            dismiss()
        } catch let error as AllergyProfileError {
            operationError = error.localizedDescription
        } catch {
            operationError = failureMessage
        }
    }
}

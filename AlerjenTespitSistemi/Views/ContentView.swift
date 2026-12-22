//
//  ContentView.swift
//  AlerjenTespitSistemi
//
//  Created by ASUS on 28.10.2026.
//

import SwiftUI
import PhotosUI
import UIKit

private enum TextResult: Identifiable, Hashable {
    case raw
    case normalized
    case allergen(String)

    var id: Self { self }

    var title: String {
        switch self {
        case .raw:
            return "Tanınan Ham Metin"
        case .normalized:
            return "Normalize Edilmiş Metin"
        case .allergen:
            return "Alerjen Kanıtı"
        }
    }
}

struct ContentView: View {
    private enum CameraIssue {
        case unavailable, denied, restricted, captureFailed

        var message: String {
            switch self {
            case .unavailable:
                "Kamera bu cihazda kullanılamıyor veya şu anda erişilemiyor. Galeriden fotoğraf seçebilirsiniz."
            case .denied:
                "Fotoğraf çekmek için Ayarlar’dan kamera iznini açın. Galeriden de fotoğraf seçebilirsiniz."
            case .restricted:
                "Cihaz ayarları kamera kullanımını kısıtlıyor. Galeriden fotoğraf seçebilirsiniz."
            case .captureFailed:
                "Çekilen fotoğraf alınamadı. Tekrar deneyebilir veya galeriden fotoğraf seçebilirsiniz."
            }
        }
    }

    @Environment(\.openURL) private var openURL
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var previewImage: UIImage?
    @State private var mode = ImageMode.original
    @State private var errorMessage: String?
    @State private var isLoading = false
    @State private var prepError: String?
    @State private var isPreparing = false
    @State private var recognition = RiskAssessmentLifecycle()
    @State private var imageID = UUID()
    @State private var ocrTask: Task<Void, Never>?
    @State private var prepTask: Task<Void, Never>?
    @State private var activeResult: TextResult?
    @State private var showsAllergyProfile = false
    @State private var profileStatus: Result<AllergyProfile?, Error>?
    @State private var isRequestingCamera = false
    @State private var showsCamera = false
    @State private var cameraIssue: CameraIssue?
    @State private var cameraResult: CameraCaptureView.Outcome?

    private static let detector = Result {
        try AllergenDetector(catalog: AllergenStore.load().catalog)
    }

    private static let profileCatalog = Result {
        try AllergenStore.load()
    }

    private static let riskService = try? RiskAssessmentService(catalog: profileCatalog.get().catalog)
    private static let catalogGroups: [String: Allergen] = {
        guard let store = try? profileCatalog.get() else { return [:] }
        return Dictionary(uniqueKeysWithValues: store.allergens.map { ($0.id, $0) })
    }()

    private static let contextML = Result {
        try ContextMLService.bundled()
    }

    private var detections: [AllergenDetection] { recognition.outcome?.inspection?.detections ?? [] }
    private var rawText: String { recognition.outcome?.inspection?.rawText ?? "" }
    private var normalizedText: String { recognition.outcome?.inspection?.normalizedText ?? "" }

    private func mlAnalysis(for detections: [AllergenDetection]) -> (suggestions: [String: ContextMLSuggestion], failed: Bool) {
        guard detections.contains(where: {
            $0.primaryClassification == .unresolved
        }) else { return ([:], false) }

        do {
            let service = try Self.contextML.get()
            var suggestions: [String: ContextMLSuggestion] = [:]

            for detection in detections {
                if let suggestion = try service.suggestion(
                    for: detection
                ) {
                    suggestions[detection.id] = suggestion
                }
            }

            return (suggestions, false)
        } catch {
            return ([:], true)
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 24) {
                    Spacer()

                    VStack(spacing: 8) {
                        Text("Alerjen Tespit Sistemi")
                            .font(.largeTitle.bold())
                            .multilineTextAlignment(.center)

                        Text("Gıda etiketi fotoğrafı seçiniz.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        showsAllergyProfile = true
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Alerji Profili", systemImage: "person.crop.circle")
                                .font(.headline)
                            Text(allergyProfileStatusText)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityElement(children: .combine)

                    imageView

                    if selectedImage != nil {
                        Picker("Görüntü işleme", selection: imageModeSelection) {
                            ForEach(ImageMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }

                    if let prepError {
                        Text(prepError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }

                    PhotosPicker(selection: photoSelection, matching: .images,
                                 preferredItemEncoding: .current) {
                        Label(
                            selectedImage == nil ? "Fotoğraf Seç" : "Başka Fotoğraf Seç",
                            systemImage: "photo.on.rectangle"
                        )
                        .frame(maxWidth: .infinity)
                        .fontWeight(.semibold)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(isLoading || isRequestingCamera)

                    Button(action: openCamera) {
                        Label("Kamerayla Fotoğraf Çek", systemImage: "camera")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(isLoading || isRequestingCamera)

                    if selectedImage != nil {
                        Button(action: readText) {
                            if recognition.isBusy {
                                ProgressView(recognition.isReading ? "Metin okunuyor…" : "Analiz durduruluyor…")
                                    .frame(maxWidth: .infinity)
                            } else {
                                Label("Metni Oku", systemImage: "text.viewfinder")
                                    .frame(maxWidth: .infinity)
                                    .fontWeight(.semibold)
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .disabled(isLoading || isPreparing || recognition.isBusy || previewImage == nil)
                        if recognition.isReading {
                            Button("Analizi İptal Et", role: .cancel, action: clearRecognition)
                        }
                    }

                    if let outcome = recognition.outcome {
                        RiskAssessmentView(
                            inputState: outcome.inputState,
                            personalization: outcome.personalize(profile: profileStatus, using: Self.riskService),
                            catalogNames: Self.catalogGroups.mapValues(\.name),
                            openProfile: { showsAllergyProfile = true },
                            openEvidence: { activeResult = .allergen($0) }
                        )
                    }

                    if !rawText.isEmpty {
                        VStack(spacing: 8) {
                            resultRow(.raw)
                            resultRow(.normalized)
                        }
                        allergenResults
                    }

                    Spacer()
                }
                .padding(24)
                .frame(minHeight: geometry.size.height)
            }
        }
        .task(id: selectedItem) {
            await loadImage()
        }
        .task { refreshProfileStatus() }
        .sheet(item: $activeResult) { result in
            if case .allergen(let id) = result {
                if let detection = detections.first(where: { $0.id == id }) {
                    evidenceSheet(detection)
                }
            } else {
                resultSheet(result)
            }
        }
        .sheet(isPresented: $showsAllergyProfile, onDismiss: refreshProfileStatus) {
            AllergyProfileView(catalog: Self.profileCatalog)
        }
        .fullScreenCover(isPresented: $showsCamera, onDismiss: applyCameraResult) {
            CameraCaptureView { result in
                cameraResult = result
                showsCamera = false
            }
            .ignoresSafeArea()
        }
        .alert("Kamera", isPresented: Binding(
            get: { cameraIssue != nil },
            set: { if !$0 { cameraIssue = nil } }
        ), presenting: cameraIssue) { issue in
            if case .denied = issue {
                Button("Ayarları Aç") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            }
            Button("Kapat", role: .cancel) {}
        } message: { issue in
            Text(issue.message)
        }
    }

    private func openCamera() {
        guard !isLoading, !isRequestingCamera, !showsCamera else { return }
        isRequestingCamera = true
        Task {
            defer { isRequestingCamera = false }
            switch await CameraCaptureView.accessService.prepare() {
            case .ready: showsCamera = true
            case .unavailable: cameraIssue = .unavailable
            case .denied: cameraIssue = .denied
            case .restricted: cameraIssue = .restricted
            }
        }
    }

    private func applyCameraResult() {
        defer { cameraResult = nil }
        switch cameraResult {
        case .captured(let image):
            resetImageState()
            selectedItem = nil
            isLoading = false
            errorMessage = nil
            useImage(image)
        case .failed:
            cameraIssue = .captureFailed
        case .cancelled, nil:
            break
        }
    }

    private func useImage(_ image: UIImage) {
        selectedImage = image
        prepareImage()
    }

    private var photoSelection: Binding<PhotosPickerItem?> {
        Binding(get: { selectedItem }, set: { item in
            guard item != selectedItem else { return }
            resetImageState()
            selectedItem = item
            isLoading = item != nil
            errorMessage = nil
        })
    }

    private var imageModeSelection: Binding<ImageMode> {
        Binding(get: { mode }, set: { newMode in
            guard newMode != mode else { return }
            clearRecognition()
            mode = newMode
            prepareImage()
        })
    }

    private var allergyProfileStatusText: String {
        switch profileStatus {
        case nil:
            "Profil durumu yükleniyor…"
        case .success(nil):
            "Henüz profil oluşturulmadı."
        case .success(.some(let profile)):
            profile.allergenGroupIDs.isEmpty
                ? "Profil kayıtlı, alerjen grubu seçilmemiş."
                : "Profil kayıtlı · \(profile.allergenGroupIDs.count) grup seçili"
        case .failure:
            "Profil durumu okunamadı."
        }
    }

    private func refreshProfileStatus() {
        profileStatus = Result {
            let catalog = try Self.profileCatalog.get().catalog
            return try AllergyProfileStore(catalog: catalog).load()
        }
    }

    private var allergenResults: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Alerjen Tespit Sonuçları")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if recognition.outcome?.inspection?.detectionFailed == true {
                Text("Alerjen incelemesi başlatılamadı.")
                    .foregroundStyle(.secondary)
            } else if detections.isEmpty {
                Text("Okunan metinde eşleşen alerjen kanıtı bulunamadı.")
                    .foregroundStyle(.secondary)
            }

            if recognition.outcome?.inspection?.mlFailed == true {
                Text("Yardımcı ML analizi kullanılamadı. Kural tabanlı sonuçlar gösteriliyor.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            ForEach(detections) { detection in
                Button {
                    activeResult = .allergen(detection.id)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(detection.name).fontWeight(.semibold)
                            Text(detection.summary)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .contentShape(Rectangle())
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func evidenceSheet(_ detection: AllergenDetection) -> some View {
        NavigationStack {
            List(detection.evidence) { evidence in
                VStack(alignment: .leading, spacing: 6) {
                    Text(evidence.classification.title).font(.headline)
                    if let memberID = evidence.memberID {
                        let group = detection.groupID.flatMap { Self.catalogGroups[$0] }
                        let memberName = group?.members.first { $0.id == memberID }?.name ?? memberID
                        Text("Üye / bileşen: \(memberName)")
                            .foregroundStyle(.secondary)
                    } else if evidence.classification == .negativeClaim {
                        Text("Grup düzeyinde beyan")
                            .foregroundStyle(.secondary)
                    }
                    Text("Eşleşen terim: \(evidence.term)")
                    Text(evidence.context).textSelection(.enabled)
                    Text(evidence.reason).foregroundStyle(.secondary)
                    if evidence.sulfiteThreshold == .unresolved {
                        Text("Mevzuat eşiği: Belirsiz").foregroundStyle(.secondary)
                    }
                }
            }
            .safeAreaInset(edge: .top) {
                if let suggestion = recognition.outcome?.inspection?.mlSuggestions[detection.id] {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("ML yardımcı analizi", systemImage: "brain")
                            .font(.headline)

                        Text("Olası bağlam: " + suggestion.classification.title)

                        Text("Bu tahmin doğrulanmamıştır. Kural tabanlı sonuç belirsiz olarak korunur.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.regularMaterial)
                }
            }
            .navigationTitle(detection.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { activeResult = nil }
                }
            }
        }
    }

    private func resultRow(_ result: TextResult) -> some View {
        Button {
            activeResult = result
        } label: {
            HStack {
                Text(result.title)
                    .fontWeight(.semibold)

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .contentShape(Rectangle())
            .background(
                Color.secondary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 12)
            )
        }
        .buttonStyle(.plain)
    }

    private func resultSheet(_ result: TextResult) -> some View {
        NavigationStack {
            ScrollView {
                Text(text(for: result))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding()
            }
            .navigationTitle(result.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        activeResult = nil
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Kopyala", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = text(for: result)
                    }
                }
            }
        }
    }

    private func text(for result: TextResult) -> String {
        switch result {
        case .raw:
            return rawText
        case .normalized:
            return normalizedText
        case .allergen:
            return ""
        }
    }

    @ViewBuilder
    private var imageView: some View {
        if let previewImage {
            Image(uiImage: previewImage)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .frame(maxWidth: .infinity, maxHeight: 200)
                .accessibilityLabel("Seçilen fotoğraf")
        } else if isPreparing {
            ProgressView("Görüntü hazırlanıyor...")
                .frame(maxWidth: .infinity)
                .frame(height: 200)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.secondary.opacity(0.12))

                if isLoading {
                    ProgressView("Fotoğraf yükleniyor...")
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 56))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 320)
            .accessibilityLabel("Fotoğraf alanı")
        }
    }

    @MainActor
    private func loadImage() async {
        guard !Task.isCancelled, let selectedItem else { return }

        let currentID = imageID

        defer {
            if !Task.isCancelled, currentID == imageID {
                isLoading = false
            }
        }

        do {
            guard let data = try await selectedItem.loadTransferable(type: Data.self),
                let image = UIImage(data: data)
            else {
                guard !Task.isCancelled, currentID == imageID else { return }
                errorMessage = "Fotoğraf yüklenemedi. Lütfen başka bir fotoğraf seçiniz."
                return
            }

            guard !Task.isCancelled, currentID == imageID else { return }
            useImage(image)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, currentID == imageID else { return }
            errorMessage = "Fotoğraf yüklenirken bir hata oluştu. Lütfen tekrar deneyiniz."
        }
    }

    @MainActor
    private func readText() {
        // Use the original selected image, never the rendered or filtered preview.
        guard !isLoading, !isPreparing, previewImage != nil, let selectedImage,
              let request = recognition.begin() else { return }
        let currentMode = mode
        activeResult = nil

        ocrTask = Task {
            defer { ocrTask = nil }
            do {
                let text = try await OCR.recognize(selectedImage, mode: currentMode)
                try Task.checkCancellation()
                guard recognition.isCurrent(request) else {
                    recognition.complete(nil, for: request)
                    return
                }

                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    recognition.complete(.emptyOCR, for: request)
                } else {
                    let normalized = TextPrep.normalize(text)
                    let detector = try? Self.detector.get()
                    let detections = detector?.detect(in: normalized) ?? []
                    let ml = mlAnalysis(for: detections)
                    let inspection = RiskAssessmentLifecycle.Inspection(
                        rawText: text, normalizedText: normalized, detections: detections,
                        detectionFailed: detector == nil, mlSuggestions: ml.suggestions, mlFailed: ml.failed
                    )
                    recognition.complete(.inspected(inspection), for: request)
                }
            } catch is CancellationError {
                recognition.complete(nil, for: request)
            } catch {
                recognition.complete(Task.isCancelled ? nil : .ocrFailed, for: request)
            }
        }
    }

    @MainActor
    private func clearRecognition() {
        ocrTask?.cancel()
        recognition.invalidate()
        activeResult = nil
    }

    @MainActor
    private func prepareImage() {
        prepTask?.cancel()
        prepTask = nil
        previewImage = nil
        prepError = nil

        guard let selectedImage else {
            isPreparing = false
            return
        }

        let currentID = imageID
        let currentMode = mode
        isPreparing = true

        prepTask = Task {
            defer {
                if !Task.isCancelled, currentID == imageID, currentMode == mode {
                    isPreparing = false
                }
            }
            do {
                let image = try await ImagePrep.process(selectedImage, mode: currentMode)
                guard !Task.isCancelled, currentID == imageID, currentMode == mode else {
                    return
                }
                previewImage = image
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, currentID == imageID, currentMode == mode else { return }
                prepError = "Görüntü hazırlanırken bir hata oluştu. Lütfen tekrar deneyiniz."
            }

        }
    }

    @MainActor
    private func resetImageState() {
        clearRecognition()
        imageID = UUID()
        prepTask?.cancel()
        prepTask = nil
        selectedImage = nil
        previewImage = nil
        prepError = nil
        isPreparing = false
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}

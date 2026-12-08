import SwiftUI
import UIKit

struct PNGPreviewSheet: View {
    let image: UIImage
    let fileURL: URL?

    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false
    @State private var message: String?
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            ScrollView {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .padding(16)
            }
            .background(Color.appBackground)
            .navigationTitle("PNG")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 10) {
                    Button {
                        saveToPhotos()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "photo")
                            Text("В Фото")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                    }
                    .buttonStyle(.bordered)
                    .disabled(isSaving)

                    Button {
                        showShare = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.up")
                            Text("Поделиться")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial)
            }
            .sheet(isPresented: $showShare) {
                if let fileURL {
                    ShareSheet(items: [fileURL])
                } else {
                    ShareSheet(items: [image])
                }
            }
            .alert("Готово", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func saveToPhotos() {
        isSaving = true
        Task {
            do {
                try await PhotoSaver.save(image)
                await MainActor.run {
                    isSaving = false
                    message = "Изображение сохранено в Фото."
                }
            } catch {
                await MainActor.run {
                    isSaving = false
                    message = "Не удалось сохранить: \(error.localizedDescription)"
                }
            }
        }
    }
}

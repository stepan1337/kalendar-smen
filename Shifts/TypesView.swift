import SwiftUI

struct TypeDraft: Identifiable {
    let id = UUID()
    var typeID: Int?
    var name: String
    var kind: ShiftKind
    var colorHex: String?
}

struct TypesView: View {
    @EnvironmentObject private var store: Store
    @State private var draft: TypeDraft?

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                SectionTitle(text: "Мои типы смен")

                VStack(spacing: 0) {
                    ForEach(store.data.types) { type in
                        Button {
                            draft = TypeDraft(typeID: type.id, name: type.name, kind: type.kind, colorHex: type.colorHex)
                        } label: {
                            HStack {
                                Circle()
                                    .fill(type.color)
                                    .frame(width: 10, height: 10)
                                Text(type.name)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                Text(type.kind.title.lowercased())
                                    .foregroundStyle(Color.appHint)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.appHint.opacity(0.6))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 13)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 16)
                    }

                    Button {
                        draft = TypeDraft(typeID: nil, name: "", kind: .work, colorHex: nil)
                    } label: {
                        Text("Добавить тип")
                            .foregroundStyle(Color.accentColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 13)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .card()

                HintText(text: "Рабочие идут в счёт часов и денег, выходные — только в счётчик выходных.")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .sheet(item: $draft) { item in
            TypeEditor(draft: item)
                .environmentObject(store)
        }
    }
}

struct TypeEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool

    @State private var currentID: Int?
    @State private var name: String
    @State private var kind: ShiftKind
    @State private var color: Color
    @State private var colorTouched: Bool
    @State private var message: String?
    @State private var showColorSheet = false

    init(draft: TypeDraft) {
        isNew = draft.typeID == nil
        _currentID = State(initialValue: draft.typeID)
        _name = State(initialValue: draft.name)
        _kind = State(initialValue: draft.kind)
        _color = State(initialValue: draft.colorHex.flatMap(Color.init(hex:)) ?? ShiftType.defaultColor(for: draft.kind))
        _colorTouched = State(initialValue: draft.colorHex != nil)
    }

    private var used: Int {
        currentID.map { store.shifts(of: $0) } ?? 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Название") {
                    TextField("Например: Тренировка", text: $name)
                }

                Section("Тип") {
                    Picker("Тип", selection: $kind) {
                        ForEach(ShiftKind.allCases, id: \.self) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: kind) { _, newKind in
                        if !colorTouched {
                            color = ShiftType.defaultColor(for: newKind)
                        }
                        persist()
                    }
                }

                Section("Цвет блока") {
                    Button {
                        showColorSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(color)
                                .frame(width: 26, height: 26)
                                .overlay(Circle().strokeBorder(Color.primary.opacity(0.12)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Цвет в календаре")
                                    .foregroundStyle(Color.primary)
                                Text("Нажмите, чтобы выбрать")
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                if currentID != nil {
                    Section {
                        Button("Удалить", role: .destructive) {
                            remove()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "Новый тип" : "Изменить тип")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
            .sheet(isPresented: $showColorSheet) {
                ColorSheet(color: Binding(
                    get: { color },
                    set: { next in
                        color = next
                        colorTouched = true
                    }
                ))
            }
            .onChange(of: name) { _, _ in persist() }
            .onChange(of: color) { _, _ in persist() }
            .keyboardDoneBar()
            .alert("Не получилось", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func persist() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let hex = Color.hexString(from: color)
        if let currentID {
            store.updateType(id: currentID, name: trimmed, kind: kind, colorHex: hex)
        } else {
            let created = store.addType(name: trimmed, kind: kind, colorHex: hex)
            currentID = created.id
        }
    }

    private func remove() {
        guard let currentID else { return }
        if used > 0 {
            message = "Стоит в \(used) днях — сначала поменяй их"
            return
        }
        store.deleteType(id: currentID)
        dismiss()
    }
}

struct ColorSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var color: Color
    @State private var draft: Color

    private static let palette = [
        "#2481CC", "#34A853", "#FF9500", "#FF3B30", "#AF52DE", "#FF2D55",
        "#00C7BE", "#30B0C7", "#5856D6", "#FFD60A", "#8E8E93", "#1C1C1E",
        "#E57373", "#81C784", "#64B5F6", "#FFB74D", "#BA68C8", "#4DB6AC",
        "#F06292", "#A1887F", "#90A4AE", "#DCE775", "#4FC3F7", "#9575CD"
    ]

    init(color: Binding<Color>) {
        _color = color
        _draft = State(initialValue: color.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 6), spacing: 12) {
                        ForEach(Self.palette, id: \.self) { hex in
                            let item = Color(hex: hex) ?? .blue
                            let selected = Color.hexString(from: draft) == hex
                            Button {
                                draft = item
                            } label: {
                                Circle()
                                    .fill(item)
                                    .frame(width: 40, height: 40)
                                    .overlay(
                                        Circle().strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                                    )
                                    .overlay {
                                        if selected {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Divider()

                    ColorPicker("Свой цвет", selection: $draft, supportsOpacity: false)
                        .font(.body)
                }
                .padding(16)
            }
            .navigationTitle("Цвет")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        color = draft
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.body.weight(.semibold))
                    }
                }
            }
        }
    }
}

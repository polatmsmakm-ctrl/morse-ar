import SwiftUI

struct SavedView: View {
    @EnvironmentObject var store: SavedMessagesStore
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var settings: AppSettings

    @State var query = ""
    @State var editing: SavedMessage? = nil
    @State var creating = false

    var body: some View {
        NavigationStack {
            let items = store.filtered(query)
            Group {
                if store.messages.isEmpty {
                    ScrollView {
                        EmptyStateView(
                            icon: "bookmark",
                            title: L("لا توجد رسائل محفوظة", "No saved messages"),
                            message: L("احفظ الرسائل التي تستخدمها كثيراً لتنسخها أو ترسلها بالضوء والصوت بسرعة.",
                                       "Save messages you use often to copy them or send them with light and sound.")
                        )
                        Button {
                            creating = true
                        } label: {
                            Label(L("رسالة جديدة", "New message"), systemImage: "plus")
                        }
                        .buttonStyle(PillButtonStyle(prominent: true))
                    }
                    .background(AppBackground())
                } else {
                    List {
                        if items.isEmpty {
                            Text(L("لا توجد نتائج", "No results"))
                                .foregroundStyle(.secondary)
                                .listRowBackground(Color.clear)
                        }
                        ForEach(items) { message in
                            row(message)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        withAnimation { store.delete(message) }
                                        Haptics.tap()
                                    } label: {
                                        Label(L("حذف", "Delete"), systemImage: "trash")
                                    }
                                }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        store.toggleFavorite(message)
                                        Haptics.select()
                                    } label: {
                                        Label(L("مفضلة", "Favorite"), systemImage: message.isFavorite ? "star.slash" : "star")
                                    }
                                    .tint(Theme.warning)
                                }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(AppBackground())
                    .searchable(text: $query, prompt: L("بحث في الرسائل", "Search messages"))
                }
            }
            .navigationTitle(L("المحفوظة", "Saved"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        creating = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(L("رسالة جديدة", "New message"))
                }
            }
            .settingsButton()
            .sheet(item: $editing) { m in
                EditMessageView(message: m)
            }
            .sheet(isPresented: $creating) {
                EditMessageView(message: SavedMessage(title: "", text: "", language: settings.morseLanguage))
            }
        }
    }

    private func row(_ m: SavedMessage) -> some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    if m.isFavorite {
                        Image(systemName: "star.fill").foregroundStyle(Theme.warning).font(.caption)
                    }
                    Text(m.title.isEmpty ? L("بدون عنوان", "Untitled") : m.title).font(.headline)
                    Spacer()
                    Text(m.language.shortTitle)
                        .font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.accentSoft))
                }
                Text(m.text).font(.subheadline).lineLimit(2)
                Text(MorseEngine.pretty(m.morse))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(2)
                    .environment(\.layoutDirection, .leftToRight)
                HStack(spacing: 8) {
                    Button {
                        UIPasteboard.general.string = m.morse
                        Haptics.success()
                    } label: { Image(systemName: "doc.on.doc") }
                    ShareLink(item: "\(m.text)\n\(m.morse)") { Image(systemName: "square.and.arrow.up") }
                    Button {
                        router.transmit(m.text, language: m.language)
                    } label: { Image(systemName: "flashlight.on.fill") }
                    Button {
                        router.openInTranslator(m.text, language: m.language)
                    } label: { Image(systemName: "character.cursor.ibeam") }
                    Spacer()
                    Button {
                        editing = m
                    } label: { Image(systemName: "pencil") }
                }
                .buttonStyle(PillButtonStyle())
            }
        }
    }
}

struct EditMessageView: View {
    @EnvironmentObject var store: SavedMessagesStore
    @Environment(\.dismiss) var dismiss
    @State var message: SavedMessage

    private var isExisting: Bool { store.messages.contains { $0.id == message.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section(L("العنوان", "Title")) {
                    TextField(L("مثال: نداء استغاثة", "e.g. Distress call"), text: $message.title)
                }
                Section(L("الرسالة", "Message")) {
                    TextEditor(text: $message.text)
                        .frame(minHeight: 120)
                    Picker(L("لغة مورس", "Morse language"), selection: $message.language) {
                        ForEach(MorseLanguage.allCases) { Text($0.title).tag($0) }
                    }
                    Toggle(L("مفضلة", "Favorite"), isOn: $message.isFavorite)
                }
                Section(L("المعاينة", "Preview")) {
                    let r = MorseEngine.encode(message.text, language: message.language)
                    Text(r.output.isEmpty ? "—" : MorseEngine.pretty(r.output))
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(Theme.accent)
                        .environment(\.layoutDirection, .leftToRight)
                    if r.hasWarnings {
                        TranslationWarnings(result: r, language: message.language) {
                            message.language = message.language.other
                        }
                    }
                }
                if isExisting {
                    Section {
                        Button(role: .destructive) {
                            store.delete(message)
                            dismiss()
                        } label: {
                            Label(L("حذف الرسالة", "Delete message"), systemImage: "trash")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle(isExisting ? L("تعديل", "Edit") : L("رسالة جديدة", "New message"))
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("إلغاء", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("حفظ", "Save")) {
                        var m = message
                        if m.title.trimmingCharacters(in: .whitespaces).isEmpty {
                            m.title = String(m.text.prefix(30))
                        }
                        store.upsert(m)
                        Haptics.success()
                        dismiss()
                    }
                    .disabled(message.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

import SwiftUI

// MARK: - Архив удалённых сообщений

/// Экран просмотра сообщений, которые были загружены в SkyGram, а затем удалены в Telegram.
/// Если `chatId == nil` — показываются удалённые из всех чатов.
struct DeletedArchiveView: View {
    let chatId: Int64?

    @EnvironmentObject private var service: TelegramService
    @EnvironmentObject private var settings: SkySettings
    @Environment(\.dismiss) private var dismiss

    @State private var showClearDialog = false

    private var palette: SkyPalette { settings.palette }

    private var items: [SkyDeletedMessage] {
        service.deletedArchive(chatId: chatId)
    }

    private var title: String {
        chatId == nil ? "Удалённые сообщения" : "Удалённые в чате"
    }

    private var subtitle: String {
        if let chatId, let chat = service.chat(for: chatId) {
            return chat.title
        }
        return "Архив SkyGram"
    }

    var body: some View {
        ZStack {
            palette.groupedBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(spacing: 12) {
                        infoCard
                        if items.isEmpty {
                            emptyState
                        } else {
                            archiveList
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 30)
                }
            }
        }
        .confirmationDialog(
            chatId == nil ? "Очистить весь архив удалённых?" : "Очистить удалённые этого чата?",
            isPresented: $showClearDialog,
            titleVisibility: .visible
        ) {
            Button("Очистить", role: .destructive) {
                service.clearDeleted(chatId: chatId)
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Снимки удалённых сообщений будут удалены с этого iPhone без возможности восстановления.")
        }
    }

    // MARK: Шапка

    private var header: some View {
        HStack(spacing: 10) {
            Button("Готово") {
                dismiss()
            }
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(palette.accent)
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            VStack(spacing: 1) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(palette.text)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Button {
                showClearDialog = true
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(items.isEmpty ? palette.secondaryText.opacity(0.4) : palette.danger)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .disabled(items.isEmpty)
            .accessibilityLabel("Очистить архив")
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(palette.barBackground.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.separator).frame(height: 0.5)
        }
    }

    // MARK: Пояснение

    private var infoCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "eye.slash.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(palette.accent)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("Всего в архиве: \(items.count)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(palette.text)
                Text("SkyGram сохраняет только те сообщения, которые уже были загружены в приложении до удаления. Удалённые до первого открытия чата восстановить нельзя. Архив хранится только на этом iPhone и очищается при выходе из аккаунта.")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
    }

    // MARK: Пусто

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "trash.slash")
                .font(.system(size: 34, weight: .regular))
                .foregroundColor(palette.secondaryText)
            Text("Пока нечего показывать")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(palette.text)
            Text("Когда сообщение из загруженной переписки удалят в Telegram, оно останется здесь с пометкой «Удалено».")
                .font(.system(size: 13.5, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.top, 46)
    }

    // MARK: Список

    private var archiveList: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                DeletedArchiveRow(item: item, showChatTitle: chatId == nil)
                if index < items.count - 1 {
                    Rectangle()
                        .fill(palette.separator)
                        .frame(height: 0.5)
                        .padding(.leading, 16)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Строка архива

struct DeletedArchiveRow: View {
    @EnvironmentObject private var settings: SkySettings

    let item: SkyDeletedMessage
    let showChatTitle: Bool

    private var palette: SkyPalette { settings.palette }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if showChatTitle {
                    Text(item.chatTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(palette.accent)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(palette.accent.opacity(palette.isLight ? 0.12 : 0.18))
                        )
                }
                Text(item.isOutgoing ? "Вы" : item.chatTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(palette.text)
                    .lineLimit(1)
                Text(item.kind)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(SkyFormat.listDate(item.date))
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(palette.secondaryText)
            }

            Text(item.text)
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(palette.text.opacity(0.86))
                .lineLimit(8)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 5) {
                Image(systemName: "trash.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text("Удалено \(SkyFormat.deletedStamp(item.deletedAt))")
                    .font(.system(size: 11.5, weight: .medium))
                Text("· отправлено \(SkyFormat.fullDate(item.date))")
                    .font(.system(size: 11.5, weight: .regular))
                Spacer(minLength: 0)
            }
            .foregroundColor(palette.danger.opacity(0.9))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

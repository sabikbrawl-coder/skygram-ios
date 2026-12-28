import SwiftUI

// MARK: - Звонки: экран в оригинальном стиле Telegram + честный список возможностей сборки

struct CallsView: View {
    @EnvironmentObject private var settings: SkySettings

    private var palette: SkyPalette { settings.palette }

    private let working: [(icon: String, colorHex: String, title: String, subtitle: String)] = [
        ("person.crop.circle.fill", "#2AABEE", "Вход через MTProto", "Телефон, код, облачный пароль (2FA) и регистрация — напрямую через TDLib, без экрана с API-ключами"),
        ("message.fill", "#34C759", "Чаты и история", "Список чатов, история сообщений, отметка о прочтении, отправка текста"),
        ("eye.slash.fill", "#FF3B30", "Удалённые сообщения", "Просмотр удалённых сообщений в ленте чата с пометкой «Удалено» и отдельный архив"),
        ("photo.fill", "#FF9500", "Текст и фото", "Отправка и приём текста, просмотр фото и превью вложений"),
        ("magnifyingglass", "#AF52DE", "Поиск @username", "Локальный фильтр чатов и глобальный поиск через TDLib"),
        ("moon.fill", "#5856D6", "Оформление как в Telegram", "Темы Ночь / День / Чёрная, крупный текст, интерфейс в стиле оригинала"),
        ("music.note", "#FF2D55", "Музыка и брендинг", "Плеер «Избранное» и фирменный значок создателя SkyGram")
    ]

    private let planned: [(icon: String, title: String)] = [
        ("phone.fill", "Аудио- и видеозвонки Telegram"),
        ("paperclip", "Отправка фото, файлов и голосовых"),
        ("arrowshape.turn.up.left.fill", "Реакции, ответы, пересылка и закрепление"),
        ("circle.dashed", "Истории, каналы с подпиской и секретные чаты"),
        ("bell.badge.fill", "Push-уведомления и фоновая доставка")
    ]

    var body: some View {
        ZStack {
            palette.groupedBackground.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    topBar
                    emptyState
                    workingSection
                    plannedSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 26)
            }
        }
    }

    // MARK: Шапка

    private var topBar: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Звонки")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(palette.text)
            Spacer(minLength: 0)
        }
    }

    // MARK: Пустое состояние как в Telegram

    private var emptyState: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(palette.accent.opacity(palette.isLight ? 0.10 : 0.16))
                    .frame(width: 88, height: 88)
                Image(systemName: "phone.down.fill")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundColor(palette.accent)
            }
            .padding(.bottom, 2)

            Text("Нет звонков")
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(palette.text)

            Text("SkyGram Native пока не поддерживает аудио- и видеозвонки Telegram — здесь честная заглушка. Для звонков пользуйтесь официальным Telegram, а для переписки — SkyGram.")
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.top, 22)
        .padding(.bottom, 6)
    }

    // MARK: Что работает

    private var workingSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Что работает в SkyGram Native".uppercased())
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                ForEach(Array(working.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .top, spacing: 12) {
                        iconBox(item.icon, tint: Color(hex: item.colorHex))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(palette.text)
                            Text(item.subtitle)
                                .font(.system(size: 13.5, weight: .regular))
                                .foregroundColor(palette.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                    if index < working.count - 1 {
                        Rectangle()
                            .fill(palette.separator)
                            .frame(height: 0.5)
                            .padding(.leading, 57)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: Чего ещё нет

    private var plannedSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Чего в сборке ещё нет".uppercased())
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                ForEach(Array(planned.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .center, spacing: 12) {
                        iconBox(item.icon, tint: palette.secondaryText.opacity(0.75))
                        Text(item.title)
                            .font(.system(size: 15.5, weight: .regular))
                            .foregroundColor(palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                    if index < planned.count - 1 {
                        Rectangle()
                            .fill(palette.separator)
                            .frame(height: 0.5)
                            .padding(.leading, 57)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func iconBox(_ icon: String, tint: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 29, height: 29)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tint))
    }
}

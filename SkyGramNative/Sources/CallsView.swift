import SwiftUI

// MARK: - Звонки: честный экран-заглушка в стиле Telegram + список возможностей нативной сборки

struct CallsView: View {
    @EnvironmentObject private var settings: SkySettings

    private var palette: SkyPalette { settings.palette }

    private let working: [(String, String)] = [
        ("Вход через MTProto", "Телефон, код, облачный пароль (2FA) и регистрация — напрямую через TDLib, без экрана с API-ключами"),
        ("Чаты и история", "Список чатов, история сообщений, отметка о прочтении, отправка текста"),
        ("Удалённые сообщения", "Просмотр удалённых сообщений в ленте чата с пометкой «Удалено» и отдельный архив"),
        ("Текст и фото", "Отправка и приём текста, просмотр фото и превью вложений"),
        ("Поиск @username", "Локальный фильтр чатов и глобальный поиск через TDLib"),
        ("Оформление как в Telegram", "Темы Ночь / День / Чёрная, крупный текст, интерфейс в стиле оригинала"),
        ("Музыка и брендинг", "Плеер «Избранное» и фирменный значок создателя SkyGram")
    ]

    private let planned: [String] = [
        "Аудио- и видеозвонки Telegram",
        "Отправка фото, файлов и голосовых",
        "Реакции, ответы, пересылка и закрепление",
        "Истории, каналы с подпиской и секретные чаты",
        "Push-уведомления и фоновая доставка"
    ]

    var body: some View {
        ZStack {
            palette.groupedBackground.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    topBar
                    heroCard
                    workingSection
                    plannedSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 118)
            }
        }
    }

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Звонки")
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(palette.text)
            Text("нативный SkyGram · TDLib 1.8.71")
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(palette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroCard: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.accent.opacity(palette.isLight ? 0.12 : 0.18))
                    .frame(width: 84, height: 84)
                Image(systemName: "phone.down.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundColor(palette.accent)
            }
            Text("Звонки пока не поддерживаются")
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(palette.text)
                .multilineTextAlignment(.center)
            Text("В этой нативной сборке SkyGram нет аудио- и видеозвонков Telegram: мы не добавляли непроверенный код звонков и не имитируем их. Для звонков пользуйтесь официальным Telegram, а для переписки — SkyGram.")
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
    }

    private var workingSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Что работает в SkyGram Native".uppercased())
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                ForEach(Array(working.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 17, weight: .regular))
                            .foregroundColor(palette.success)
                            .padding(.top, 1)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.0)
                                .font(.system(size: 15.5, weight: .semibold))
                                .foregroundColor(palette.text)
                            Text(item.1)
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
                            .padding(.leading, 43)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var plannedSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Чего в сборке ещё нет".uppercased())
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                ForEach(Array(planned.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .top, spacing: 10) {
                        Circle()
                            .fill(palette.secondaryText.opacity(0.7))
                            .frame(width: 5, height: 5)
                            .padding(.top, 7)
                        Text(item)
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)

                    if index < planned.count - 1 {
                        Rectangle()
                            .fill(palette.separator)
                            .frame(height: 0.5)
                            .padding(.leading, 31)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cellBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

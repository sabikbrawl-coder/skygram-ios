import SwiftUI

// MARK: - Звонки: честный экран-заглушка + список возможностей нативной сборки

struct CallsView: View {
    @EnvironmentObject private var settings: SkySettings

    private let working: [(String, String)] = [
        ("Вход через MTProto", "Телефон, код, облачный пароль, 2FA и регистрация — напрямую через TDLib"),
        ("Чаты и история", "Список чатов, история сообщений, отметка о прочтении"),
        ("Текст и фото", "Отправка и приём текста, просмотр фото и превью вложений"),
        ("Поиск @username", "Локальный фильтр чатов и глобальный поиск через TDLib"),
        ("Оформление", "Темы, акценты, стиль пузырей, аватары и размер текста"),
        ("Музыка и брендинг", "Плеер «Избранное» и фирменный значок создателя SkyGram")
    ]

    private let planned: [String] = [
        "Аудио- и видеозвонки Telegram",
        "Отправка фото, файлов и голосовых",
        "Реакции, ответы, пересылка и удаление",
        "Истории, каналы с подпиской и секретные чаты",
        "Push-уведомления и фоновая доставка"
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                topBar
                heroCard
                workingCard
                plannedCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 122)
        }
    }

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Звонки")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Text("нативный SkyGram · TDLib 1.8.71")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroCard: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(settings.accent.color.opacity(0.22))
                    .frame(width: 86, height: 86)
                Circle()
                    .strokeBorder(settings.accent.color.opacity(0.5), lineWidth: 1.5)
                    .frame(width: 86, height: 86)
                Image(systemName: "phone.down.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
            }
            Text("Звонки пока не поддерживаются")
                .font(.system(size: 19, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Text("В этой нативной сборке SkyGram нет аудио- и видеозвонков Telegram: мы не добавляли непроверенный код звонков и не имитируем их. Для звонков пользуйтесь официальным Telegram, а для переписки — SkyGram.")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .glassCard(radius: 26, strong: true)
    }

    private var workingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 7) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(settings.accent.color)
                Text("Что работает в SkyGram Native")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }

            ForEach(Array(working.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color(hex: "#3FE0C5"))
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.0)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Text(item.1)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.68))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 24)
    }

    private var plannedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "hammer.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color(hex: "#FFD166"))
                Text("Чего в сборке ещё нет")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }

            ForEach(planned, id: \.self) { item in
                HStack(alignment: .top, spacing: 9) {
                    Circle()
                        .fill(Color.white.opacity(0.5))
                        .frame(width: 5, height: 5)
                        .padding(.top, 6)
                    Text(item)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 24)
    }
}

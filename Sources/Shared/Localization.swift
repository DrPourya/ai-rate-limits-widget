import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case en
    case fa
    case ar
    case es
    case fr
    case de
    case zh
    case ja
    case ko
    case ru
    case pt
    case tr

    var id: String { rawValue }

    var nativeName: String {
        switch self {
        case .en: return "English"
        case .fa: return "فارسی"
        case .ar: return "العربية"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        case .zh: return "中文"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .ru: return "Русский"
        case .pt: return "Português"
        case .tr: return "Türkçe"
        }
    }

    var isRTL: Bool {
        self == .fa || self == .ar
    }

    var layoutDirection: LayoutDirection {
        isRTL ? .rightToLeft : .leftToRight
    }

    static var systemDefault: AppLanguage {
        let code = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "en"
        return AppLanguage(rawValue: String(code)) ?? .en
    }
}

enum WidgetTheme: String, CaseIterable, Identifiable, Codable {
    case glass
    case rings
    case minimalDark
    case aurora

    var id: String { rawValue }

    func title(in lang: AppLanguage) -> String {
        switch self {
        case .glass:
            switch lang {
            case .fa: return "شیشه‌ای (Glass)"
            case .ar: return "زجاجي"
            case .zh: return "玻璃"
            case .ja: return "ガラス"
            case .ko: return "글래스"
            case .ru: return "Стекло"
            default: return "Glass"
            }
        case .rings:
            switch lang {
            case .fa: return "حلقه‌ای (Rings)"
            case .ar: return "حلقات"
            case .zh: return "圆环"
            case .ja: return "リング"
            case .ko: return "링"
            case .ru: return "Кольца"
            default: return "Rings"
            }
        case .minimalDark:
            switch lang {
            case .fa: return "مینیمال تیره"
            case .ar: return "داكن بسيط"
            case .zh: return "极简深色"
            case .ja: return "ミニマルダーク"
            case .ko: return "미니멀 다크"
            case .ru: return "Тёмный"
            default: return "Minimal Dark"
            }
        case .aurora:
            switch lang {
            case .fa: return "شفق رنگی (Aurora)"
            case .ar: return "أورورا"
            case .zh: return "极光"
            case .ja: return "オーロラ"
            case .ko: return "오로라"
            case .ru: return "Аврора"
            default: return "Aurora"
            }
        }
    }
}

enum L10n {
    static func remaining(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Remaining"
        case .fa: return "باقیمانده"
        case .ar: return "المتبقي"
        case .es: return "Restante"
        case .fr: return "Restant"
        case .de: return "Verbleibend"
        case .zh: return "剩余"
        case .ja: return "残り"
        case .ko: return "남음"
        case .ru: return "Осталось"
        case .pt: return "Restante"
        case .tr: return "Kalan"
        }
    }

    static func used(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Used"
        case .fa: return "مصرف‌شده"
        case .ar: return "المستخدم"
        case .es: return "Usado"
        case .fr: return "Utilisé"
        case .de: return "Verwendet"
        case .zh: return "已用"
        case .ja: return "使用済み"
        case .ko: return "사용됨"
        case .ru: return "Использовано"
        case .pt: return "Usado"
        case .tr: return "Kullanılan"
        }
    }

    static func agents(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Agents"
        case .fa: return "ایجنت‌ها"
        case .ar: return "الوكلاء"
        case .es: return "Agentes"
        case .fr: return "Agents"
        case .de: return "Agenten"
        case .zh: return "代理"
        case .ja: return "エージェント"
        case .ko: return "에이전트"
        case .ru: return "Агенты"
        case .pt: return "Agentes"
        case .tr: return "Ajanlar"
        }
    }

    static func activeAgents(_ count: Int, _ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "\(count) active agent\(count == 1 ? "" : "s")"
        case .fa: return "\(count) ایجنت فعال"
        case .ar: return "\(count) وكيل نشط"
        case .es: return "\(count) agente\(count == 1 ? "" : "s") activo\(count == 1 ? "" : "s")"
        case .fr: return "\(count) agent\(count == 1 ? "" : "s") actif\(count == 1 ? "" : "s")"
        case .de: return "\(count) aktive\(count == 1 ? "r" : "") Agent\(count == 1 ? "" : "en")"
        case .zh: return "\(count) 个活跃代理"
        case .ja: return "\(count) 個のアクティブ"
        case .ko: return "활성 \(count)개"
        case .ru: return "Активно: \(count)"
        case .pt: return "\(count) ativo\(count == 1 ? "" : "s")"
        case .tr: return "\(count) aktif ajan"
        }
    }

    static func settings(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Settings"
        case .fa: return "تنظیمات"
        case .ar: return "الإعدادات"
        case .es: return "Ajustes"
        case .fr: return "Réglages"
        case .de: return "Einstellungen"
        case .zh: return "设置"
        case .ja: return "設定"
        case .ko: return "설정"
        case .ru: return "Настройки"
        case .pt: return "Ajustes"
        case .tr: return "Ayarlar"
        }
    }

    static func quit(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Quit"
        case .fa: return "خروج"
        case .ar: return "خروج"
        case .es: return "Salir"
        case .fr: return "Quitter"
        case .de: return "Beenden"
        case .zh: return "退出"
        case .ja: return "終了"
        case .ko: return "종료"
        case .ru: return "Выход"
        case .pt: return "Sair"
        case .tr: return "Çıkış"
        }
    }

    static func menuBarDisplay(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Menu Bar Display"
        case .fa: return "نمایش منوبار"
        case .ar: return "عرض شريط القائمة"
        case .es: return "Barra de menú"
        case .fr: return "Barre de menus"
        case .de: return "Menüleiste"
        case .zh: return "菜单栏显示"
        case .ja: return "メニューバー表示"
        case .ko: return "메뉴 막대 표시"
        case .ru: return "Строка меню"
        case .pt: return "Barra de menus"
        case .tr: return "Menü Çubuğu"
        }
    }

    static func iconOnly(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Icon Only"
        case .fa: return "فقط آیکون"
        case .ar: return "أيقونة فقط"
        case .es: return "Solo icono"
        case .fr: return "Icône seule"
        case .de: return "Nur Symbol"
        case .zh: return "仅图标"
        case .ja: return "アイコンのみ"
        case .ko: return "아이콘만"
        case .ru: return "Только иконка"
        case .pt: return "Só ícone"
        case .tr: return "Sadece simge"
        }
    }

    static func iconAndPercent(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Icon + Percentages"
        case .fa: return "آیکون + درصد"
        case .ar: return "أيقونة + نسب"
        case .es: return "Icono + porcentajes"
        case .fr: return "Icône + pourcentages"
        case .de: return "Symbol + Prozent"
        case .zh: return "图标 + 百分比"
        case .ja: return "アイコン + ％"
        case .ko: return "아이콘 + 퍼센트"
        case .ru: return "Иконка + %"
        case .pt: return "Ícone + %"
        case .tr: return "Simge + yüzde"
        }
    }

    static func widgetStyle(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Widget Style"
        case .fa: return "طرح ویجت"
        case .ar: return "نمط الأداة"
        case .es: return "Estilo de widget"
        case .fr: return "Style du widget"
        case .de: return "Widget-Design"
        case .zh: return "小组件样式"
        case .ja: return "ウィジェットデザイン"
        case .ko: return "위젯 스타일"
        case .ru: return "Стиль виджета"
        case .pt: return "Estilo do widget"
        case .tr: return "Widget stili"
        }
    }

    static func language(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Language"
        case .fa: return "زبان"
        case .ar: return "اللغة"
        case .es: return "Idioma"
        case .fr: return "Langue"
        case .de: return "Sprache"
        case .zh: return "语言"
        case .ja: return "言語"
        case .ko: return "언어"
        case .ru: return "Язык"
        case .pt: return "Idioma"
        case .tr: return "Dil"
        }
    }

    static func refreshInterval(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Refresh Interval"
        case .fa: return "بازهٔ بروزرسانی"
        case .ar: return "فترة التحديث"
        case .es: return "Frecuencia"
        case .fr: return "Actualisation"
        case .de: return "Aktualisierung"
        case .zh: return "刷新间隔"
        case .ja: return "更新間隔"
        case .ko: return "새로고침 주기"
        case .ru: return "Интервал"
        case .pt: return "Intervalo"
        case .tr: return "Yenileme"
        }
    }

    static func everyMinutes(_ min: Int, _ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Every \(min) min"
        case .fa: return "هر \(min) دقیقه"
        case .ar: return "كل \(min) دقائق"
        case .es: return "Cada \(min) min"
        case .fr: return "Toutes les \(min) min"
        case .de: return "Alle \(min) Min."
        case .zh: return "每 \(min) 分钟"
        case .ja: return "\(min) 分ごと"
        case .ko: return "\(min)분마다"
        case .ru: return "Каждые \(min) мин"
        case .pt: return "A cada \(min) min"
        case .tr: return "Her \(min) dk"
        }
    }

    static func refreshNow(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Refresh Now"
        case .fa: return "بروزرسانی الان"
        case .ar: return "تحديث الآن"
        case .es: return "Actualizar"
        case .fr: return "Actualiser"
        case .de: return "Aktualisieren"
        case .zh: return "立即刷新"
        case .ja: return "今すぐ更新"
        case .ko: return "지금 새로고침"
        case .ru: return "Обновить"
        case .pt: return "Atualizar"
        case .tr: return "Şimdi yenile"
        }
    }

    static func loading(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "Fetching quota..."
        case .fa: return "در حال دریافت سهمیه..."
        case .ar: return "جاري التحميل..."
        case .es: return "Cargando..."
        case .fr: return "Chargement..."
        case .de: return "Wird geladen..."
        case .zh: return "获取中..."
        case .ja: return "読み込み中..."
        case .ko: return "불러오는 중..."
        case .ru: return "Загрузка..."
        case .pt: return "Carregando..."
        case .tr: return "Yükleniyor..."
        }
    }

    static func noData(_ lang: AppLanguage) -> String {
        switch lang {
        case .en: return "No data available"
        case .fa: return "داده‌ای موجود نیست"
        case .ar: return "لا توجد بيانات"
        case .es: return "Sin datos"
        case .fr: return "Aucune donnée"
        case .de: return "Keine Daten"
        case .zh: return "暂无数据"
        case .ja: return "データなし"
        case .ko: return "데이터 없음"
        case .ru: return "Нет данных"
        case .pt: return "Sem dados"
        case .tr: return "Veri yok"
        }
    }
}

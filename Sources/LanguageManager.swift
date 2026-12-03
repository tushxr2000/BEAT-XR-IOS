import Combine
import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case en, hi, pa, es, fr, pt, de, ar, ja, ko

    var id: String { rawValue }

    var shortCode: String { rawValue.uppercased() }

    var displayName: String {
        switch self {
        case .en: return "English"
        case .hi: return "हिन्दी (Hindi)"
        case .pa: return "ਪੰਜਾਬੀ (Punjabi)"
        case .es: return "Español"
        case .fr: return "Français"
        case .pt: return "Português"
        case .de: return "Deutsch"
        case .ar: return "العربية"
        case .ja: return "日本語"
        case .ko: return "한국어"
        }
    }
}

@MainActor
final class LanguageManager: ObservableObject {
    @Published var current: AppLanguage {
        didSet { UserDefaults.standard.set(current.rawValue, forKey: "beatxr_lang") }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: "beatxr_lang") ?? "en"
        self.current = AppLanguage(rawValue: saved) ?? .en
    }

    func t(_ key: String) -> String {
        switch current {
        case .hi:
            return [
                "home": "होम", "search": "खोजें", "library": "लाइब्रेरी",
                "trending": "ट्रेंडिंग गाने", "live_radio": "लाइव ग्लोबल रेडियो",
                "search_title": "खोजें", "search_hint": "गाने, कलाकार, रेडियो खोजें...",
                "go": "खोजें", "search_empty": "ऊपर कोई भी कलाकार, गाना या शैली खोजें।",
                "full_tracks": "पूरे गाने और डाउनलोड", "previews": "30 सेकंड प्रीव्यू (iTunes और Deezer)",
                "offline_vault": "ऑफ़लाइन वॉल्ट", "songs": "गाने",
                "downloaded": "डाउनलोड किए गए गाने", "liked": "पसंदीदा गाने",
                "liked_empty": "किसी भी गाने को यहाँ सेव करने के लिए दिल पर टैप करें।",
                "loading": "BEAT-XR कैटलॉग लोड हो रहा है...", "searching": "खोज जारी है...",
                "loading_stream": "स्ट्रीम लोड हो रही है...", "like": "पसंद", "liked_btn": "पसंदीदा",
                "save_offline": "ऑफ़लाइन सेव", "saved_offline": "सेव हो गया", "language": "भाषा"
            ][key] ?? en(key)
        case .pa:
            return [
                "home": "ਹੋਮ", "search": "ਖੋਜੋ", "library": "ਲਾਇਬ੍ਰੇਰੀ",
                "trending": "ਟ੍ਰੈਂਡਿੰਗ ਗੀਤ", "live_radio": "ਲਾਈਵ ਗਲੋਬਲ ਰੇਡੀਓ",
                "search_title": "ਖੋਜੋ", "search_hint": "ਗੀਤ, ਕਲਾਕਾਰ, ਰੇਡੀਓ ਖੋਜੋ...",
                "go": "ਖੋਜੋ", "search_empty": "ਉੱਪਰ ਕੋਈ ਵੀ ਕਲਾਕਾਰ ਜਾਂ ਗੀਤ ਖੋਜੋ।",
                "full_tracks": "ਪੂਰੇ ਗੀਤ ਅਤੇ ਡਾਊਨਲੋਡ", "previews": "30s ਪ੍ਰੀਵਿਊ (iTunes ਅਤੇ Deezer)",
                "offline_vault": "ਆਫ਼ਲਾਈਨ ਵਾਲਟ", "songs": "ਗੀਤ",
                "downloaded": "ਡਾਊਨਲੋਡ ਕੀਤੇ ਗੀਤ", "liked": "ਪਸੰਦੀਦਾ ਗੀਤ",
                "liked_empty": "ਗੀਤ ਸੇਵ ਕਰਨ ਲਈ ਦਿਲ ਦੇ ਆਈਕਨ 'ਤੇ ਟੈਪ ਕਰੋ।",
                "loading": "BEAT-XR ਲੋਡ ਹੋ ਰਿਹਾ ਹੈ...", "searching": "ਖੋਜ ਜਾਰੀ ਹੈ...",
                "loading_stream": "ਸਟ੍ਰੀਮ ਲੋਡ ਹੋ ਰਹੀ ਹੈ...", "like": "ਪਸੰਦ", "liked_btn": "ਪਸੰਦੀਦਾ",
                "save_offline": "ਆਫ਼ਲਾਈਨ ਸੇਵ", "saved_offline": "ਸੇਵ ਹੋ ਗਿਆ", "language": "ਭਾਸ਼ਾ"
            ][key] ?? en(key)
        case .es:
            return [
                "home": "Inicio", "search": "Buscar", "library": "Biblioteca",
                "trending": "Tendencias Completas", "live_radio": "Radio Global en Vivo",
                "search_title": "Buscar", "search_hint": "Busca canciones, artistas, radio...",
                "go": "Ir", "search_empty": "Busca cualquier artista, canción o género arriba.",
                "full_tracks": "Canciones Completas y Descargables", "previews": "Vistas Previas 30s (iTunes y Deezer)",
                "offline_vault": "Bóveda Sin Conexión", "songs": "canciones",
                "downloaded": "Canciones Descargadas", "liked": "Canciones Favoritas",
                "liked_empty": "Toca el corazón en cualquier canción para guardarla aquí.",
                "loading": "Cargando catálogo BEAT-XR...", "searching": "Buscando música...",
                "loading_stream": "Cargando audio...", "like": "Me gusta", "liked_btn": "Guardada",
                "save_offline": "Guardar Offline", "saved_offline": "Guardado", "language": "Idioma"
            ][key] ?? en(key)
        case .fr:
            return [
                "home": "Accueil", "search": "Recherche", "library": "Bibliothèque",
                "trending": "Titres Tendance", "live_radio": "Radio Mondiale en Direct",
                "search_title": "Recherche", "search_hint": "Titres, artistes, radios...",
                "go": "OK", "search_empty": "Recherchez un artiste, un titre ou un genre ci-dessus.",
                "full_tracks": "Titres Complets et Téléchargeables", "previews": "Extraits 30s (iTunes & Deezer)",
                "offline_vault": "Coffre Hors-Ligne", "songs": "titres",
                "downloaded": "Titres Téléchargés", "liked": "Titres Aimés",
                "liked_empty": "Appuyez sur le cœur pour enregistrer un titre ici.",
                "loading": "Chargement du catalogue BEAT-XR...", "searching": "Recherche en cours...",
                "loading_stream": "Chargement du flux...", "like": "Aimer", "liked_btn": "Aimé",
                "save_offline": "Hors-ligne", "saved_offline": "Enregistré", "language": "Langue"
            ][key] ?? en(key)
        case .pt:
            return [
                "home": "Início", "search": "Buscar", "library": "Biblioteca",
                "trending": "Faixas em Alta", "live_radio": "Rádio Global ao Vivo",
                "search_title": "Buscar", "search_hint": "Músicas, artistas, rádios...",
                "go": "Ir", "search_empty": "Busque qualquer artista, música ou gênero acima.",
                "full_tracks": "Faixas Completas e Baixáveis", "previews": "Prévias 30s (iTunes e Deezer)",
                "offline_vault": "Cofre Offline", "songs": "músicas",
                "downloaded": "Músicas Baixadas", "liked": "Músicas Curtidas",
                "liked_empty": "Toque no coração em qualquer faixa para salvar aqui.",
                "loading": "Carregando catálogo BEAT-XR...", "searching": "Buscando...",
                "loading_stream": "Carregando áudio...", "like": "Curtir", "liked_btn": "Curtida",
                "save_offline": "Salvar Offline", "saved_offline": "Salvo", "language": "Idioma"
            ][key] ?? en(key)
        case .de:
            return [
                "home": "Start", "search": "Suche", "library": "Mediathek",
                "trending": "Trending Titel", "live_radio": "Live-Weltradio",
                "search_title": "Suche", "search_hint": "Songs, Künstler, Radio suchen...",
                "go": "Los", "search_empty": "Suche oben nach Künstlern, Songs oder Genres.",
                "full_tracks": "Volle Titel & Downloads", "previews": "30s Vorschau (iTunes & Deezer)",
                "offline_vault": "Offline-Tresor", "songs": "Titel",
                "downloaded": "Heruntergeladene Titel", "liked": "Lieblingssongs",
                "liked_empty": "Tippe auf das Herz, um Songs hier zu speichern.",
                "loading": "BEAT-XR Katalog wird geladen...", "searching": "Suche läuft...",
                "loading_stream": "Stream wird geladen...", "like": "Gefällt mir", "liked_btn": "Gemerkt",
                "save_offline": "Offline speichern", "saved_offline": "Gespeichert", "language": "Sprache"
            ][key] ?? en(key)
        case .ar:
            return [
                "home": "الرئيسية", "search": "بحث", "library": "المكتبة",
                "trending": "الأغاني الرائجة", "live_radio": "راديو مباشر عالمي",
                "search_title": "بحث", "search_hint": "ابحث عن أغنية أو فنان أو راديو...",
                "go": "بحث", "search_empty": "ابحث عن أي فنان أو أغنية في الأعلى.",
                "full_tracks": "أغاني كاملة وقابلة للتنزيل", "previews": "مقاطع 30 ثانية (iTunes و Deezer)",
                "offline_vault": "خزنة بدون إنترنت", "songs": "أغاني",
                "downloaded": "الأغاني المحفوظة", "liked": "الأغاني المفضلة",
                "liked_empty": "اضغط على القلب لحفظ أي أغنية هنا.",
                "loading": "جاري تحميل BEAT-XR...", "searching": "جاري البحث...",
                "loading_stream": "جاري تحميل الصوت...", "like": "إعجاب", "liked_btn": "مفضلة",
                "save_offline": "حفظ بدون نت", "saved_offline": "تم الحفظ", "language": "اللغة"
            ][key] ?? en(key)
        case .ja:
            return [
                "home": "ホーム", "search": "検索", "library": "ライブラリ",
                "trending": "トレンド曲", "live_radio": "世界のライブラジオ",
                "search_title": "検索", "search_hint": "曲名、アーティスト、ラジオを検索...",
                "go": "検索", "search_empty": "上の検索バーからアーティストや曲を検索。",
                "full_tracks": "フル再生・ダウンロード可能", "previews": "30秒プレビュー (iTunes & Deezer)",
                "offline_vault": "オフライン保管庫", "songs": "曲",
                "downloaded": "ダウンロード済みの曲", "liked": "お気に入りの曲",
                "liked_empty": "ハートをタップしてここに保存します。",
                "loading": "BEAT-XRを読み込み中...", "searching": "検索中...",
                "loading_stream": "ストリーム読込中...", "like": "いいね", "liked_btn": "保存済み",
                "save_offline": "オフライン保存", "saved_offline": "保存完了", "language": "言語"
            ][key] ?? en(key)
        case .ko:
            return [
                "home": "홈", "search": "검색", "library": "보관함",
                "trending": "인기 전체 트랙", "live_radio": "실시간 글로벌 라디오",
                "search_title": "검색", "search_hint": "노래, 아티스트, 라디오 검색...",
                "go": "검색", "search_empty": "위에서 아티스트, 노래 또는 장르를 검색하세요.",
                "full_tracks": "전체 재생 및 다운로드", "previews": "30초 미리듣기 (iTunes & Deezer)",
                "offline_vault": "오프라인 보관함", "songs": "곡",
                "downloaded": "다운로드한 곡", "liked": "좋아요한 곡",
                "liked_empty": "하트 아이콘을 눌러 여기에 곡을 저장하세요.",
                "loading": "BEAT-XR 카탈로그 로딩 중...", "searching": "검색 중...",
                "loading_stream": "스트림 로딩 중...", "like": "좋아요", "liked_btn": "저장됨",
                "save_offline": "오프라인 저장", "saved_offline": "저장 완료", "language": "언어"
            ][key] ?? en(key)
        case .en:
            return en(key)
        }
    }

    private func en(_ key: String) -> String {
        [
            "home": "Home",
            "search": "Search",
            "library": "Library",
            "trending": "Trending Full Tracks",
            "live_radio": "Live Global Radio",
            "search_title": "Search",
            "search_hint": "Search songs, artists, radio...",
            "go": "Go",
            "search_empty": "Search any artist, song, or genre above.",
            "full_tracks": "Full Playable & Downloadable",
            "previews": "Official 30s Previews (iTunes & Deezer)",
            "offline_vault": "Offline Vault",
            "songs": "songs",
            "downloaded": "Downloaded Songs",
            "liked": "Liked Songs",
            "liked_empty": "Tap the heart icon on any track to save it here.",
            "loading": "Loading BEAT-XR catalog...",
            "searching": "Searching Audius, iTunes, Deezer & Radio...",
            "loading_stream": "Loading stream...",
            "like": "Like",
            "liked_btn": "Liked",
            "save_offline": "Save Offline",
            "saved_offline": "Saved Offline",
            "language": "Language"
        ][key] ?? key
    }
}

import Foundation

enum ResolvedLanguage: String, CaseIterable, Sendable {
    case ja
    case en
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ko
    case es
    case fr
    case de
    case pt
    case it
}

enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto
    case ja
    case en
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ko
    case es
    case fr
    case de
    case pt
    case it

    var id: String { rawValue }

    var resolved: ResolvedLanguage {
        switch self {
        case .ja: return .ja
        case .en: return .en
        case .zhHans: return .zhHans
        case .zhHant: return .zhHant
        case .ko: return .ko
        case .es: return .es
        case .fr: return .fr
        case .de: return .de
        case .pt: return .pt
        case .it: return .it
        case .auto:
            for pref in Locale.preferredLanguages {
                let lower = pref.lowercased()
                if lower.hasPrefix("ja") { return .ja }
                if lower.hasPrefix("zh-hant") || lower.hasPrefix("zh-tw") || lower.hasPrefix("zh-hk") || lower.hasPrefix("zh-mo") {
                    return .zhHant
                }
                if lower.hasPrefix("zh") { return .zhHans }
                if lower.hasPrefix("ko") { return .ko }
                if lower.hasPrefix("es") { return .es }
                if lower.hasPrefix("fr") { return .fr }
                if lower.hasPrefix("de") { return .de }
                if lower.hasPrefix("pt") { return .pt }
                if lower.hasPrefix("it") { return .it }
                if lower.hasPrefix("en") { return .en }
            }
            return .en
        }
    }

    func displayName(in lang: ResolvedLanguage) -> String {
        switch self {
        case .auto:
            switch lang {
            case .ja: return "自動 (システム)"
            case .en: return "Auto (System)"
            case .zhHans: return "自动 (系统)"
            case .zhHant: return "自動 (系統)"
            case .ko: return "자동 (시스템)"
            case .es: return "Automático"
            case .fr: return "Automatique"
            case .de: return "Automatisch"
            case .pt: return "Automático"
            case .it: return "Automatico"
            }
        case .ja: return "日本語"
        case .en: return "English"
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .ko: return "한국어"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        case .pt: return "Português"
        case .it: return "Italiano"
        }
    }
}

struct L10n: Sendable {
    let lang: ResolvedLanguage

    private func t(
        ja: String, en: String, zhHans: String, zhHant: String, ko: String,
        es: String, fr: String, de: String, pt: String, it: String
    ) -> String {
        switch lang {
        case .ja: return ja
        case .en: return en
        case .zhHans: return zhHans
        case .zhHant: return zhHant
        case .ko: return ko
        case .es: return es
        case .fr: return fr
        case .de: return de
        case .pt: return pt
        case .it: return it
        }
    }

    // MARK: - Header & Navigation

    var settingsButton: String {
        t(ja: "表示設定", en: "Settings", zhHans: "设置", zhHant: "設定", ko: "설정",
          es: "Ajustes", fr: "Réglages", de: "Einstellungen", pt: "Ajustes", it: "Impostazioni")
    }

    var backButton: String {
        t(ja: "戻る", en: "Back", zhHans: "返回", zhHant: "返回", ko: "뒤로",
          es: "Volver", fr: "Retour", de: "Zurück", pt: "Voltar", it: "Indietro")
    }

    var quitTooltip: String {
        t(ja: "StatusViewer を終了", en: "Quit StatusViewer", zhHans: "退出 StatusViewer", zhHant: "結束 StatusViewer", ko: "StatusViewer 종료",
          es: "Salir de StatusViewer", fr: "Quitter StatusViewer", de: "StatusViewer beenden", pt: "Sair do StatusViewer", it: "Esci da StatusViewer")
    }

    // MARK: - Modules

    func moduleName(_ module: MetricModule) -> String {
        switch module {
        case .cpu: return "CPU"
        case .gpu: return "GPU"
        case .memory:
            return t(ja: "メモリ", en: "Memory", zhHans: "内存", zhHant: "記憶體", ko: "메모리",
                     es: "Memoria", fr: "Mémoire", de: "Speicher", pt: "Memória", it: "Memoria")
        case .network:
            return t(ja: "ネットワーク", en: "Network", zhHans: "网络", zhHant: "網路", ko: "네트워크",
                     es: "Red", fr: "Réseau", de: "Netzwerk", pt: "Rede", it: "Rete")
        case .disk:
            return t(ja: "ディスク", en: "Disk", zhHans: "磁盘", zhHant: "磁碟", ko: "디스크",
                     es: "Disco", fr: "Disque", de: "Festplatte", pt: "Disco", it: "Disco")
        case .sensors:
            return t(ja: "温度 / サーマル / ファン", en: "Temp / Thermal / Fan", zhHans: "温度 / 散热 / 风扇", zhHant: "溫度 / 散熱 / 風扇", ko: "온도 / 발열 / 팬",
                     es: "Temp. / Térmico / Ventilador", fr: "Temp. / Thermique / Ventilateur", de: "Temp. / Thermik / Lüfter", pt: "Temp. / Térmico / Ventoinha", it: "Temp. / Termico / Ventola")
        case .battery:
            return t(ja: "バッテリー", en: "Battery", zhHans: "电池", zhHant: "電池", ko: "배터리",
                     es: "Batería", fr: "Batterie", de: "Batterie", pt: "Bateria", it: "Batteria")
        case .processes:
            return t(ja: "トッププロセス", en: "Top Processes", zhHans: "热门进程", zhHant: "主要程序", ko: "상위 프로세스",
                     es: "Procesos principales", fr: "Processus actifs", de: "Top-Prozesse", pt: "Principais processos", it: "Processi principali")
        case .system:
            return t(ja: "システム / ロード", en: "System / Load", zhHans: "系统 / 负载", zhHant: "系統 / 負載", ko: "시스템 / 부하",
                     es: "Sistema / Carga", fr: "Système / Charge", de: "System / Last", pt: "Sistema / Carga", it: "Sistema / Carico")
        case .bluetooth:
            return t(ja: "Bluetooth バッテリー", en: "Bluetooth Battery", zhHans: "蓝牙设备电量", zhHant: "藍牙裝置電量", ko: "Bluetooth 배터리",
                     es: "Batería Bluetooth", fr: "Batterie Bluetooth", de: "Bluetooth-Akku", pt: "Bateria Bluetooth", it: "Batteria Bluetooth")
        }
    }

    func styleName(_ style: MenuBarStyle) -> String {
        switch style {
        case .stacked:
            return t(ja: "2段表示", en: "Stacked", zhHans: "双行显示", zhHant: "雙行顯示", ko: "2줄 표시",
                     es: "Apilado", fr: "Empilé", de: "Zweizeilig", pt: "Empilhado", it: "Su due righe")
        case .compactText:
            return t(ja: "1行テキスト", en: "Inline Text", zhHans: "单行文本", zhHant: "單行文字", ko: "한 줄 텍스트",
                     es: "Texto en línea", fr: "Texte en ligne", de: "Einzeilig", pt: "Texto em linha", it: "Testo su una riga")
        case .iconAndText:
            return t(ja: "アイコン + 数値", en: "Icon + Value", zhHans: "图标 + 数值", zhHant: "圖示 + 數值", ko: "아이콘 + 수치",
                     es: "Icono + Valor", fr: "Icône + Valeur", de: "Symbol + Wert", pt: "Ícone + Valor", it: "Icona + Valore")
        case .miniBars:
            return t(ja: "ミニバー + 数値", en: "Mini Bar + Value", zhHans: "迷你条 + 数值", zhHant: "迷你條 + 數值", ko: "미니 바 + 수치",
                     es: "Minibarra + Valor", fr: "Mini-barre + Valeur", de: "Minibalken + Wert", pt: "Minibarra + Valor", it: "Minibarra + Valore")
        }
    }

    func pressureName(_ level: MemoryPressureLevel) -> String {
        switch level {
        case .normal:
            return t(ja: "正常", en: "Normal", zhHans: "正常", zhHant: "正常", ko: "정상",
                     es: "Normal", fr: "Normal", de: "Normal", pt: "Normal", it: "Normale")
        case .warning:
            return t(ja: "注意", en: "Warning", zhHans: "警告", zhHant: "警告", ko: "주의",
                     es: "Aviso", fr: "Attention", de: "Warnung", pt: "Aviso", it: "Avviso")
        case .critical:
            return t(ja: "逼迫", en: "Critical", zhHans: "严重", zhHant: "嚴重", ko: "위험",
                     es: "Crítico", fr: "Critique", de: "Kritisch", pt: "Crítico", it: "Critico")
        }
    }

    func thermalName(_ level: ThermalLevel) -> String {
        switch level {
        case .nominal:
            return t(ja: "正常", en: "Nominal", zhHans: "正常", zhHant: "正常", ko: "정상",
                     es: "Normal", fr: "Normal", de: "Normal", pt: "Normal", it: "Normale")
        case .fair:
            return t(ja: "やや高め", en: "Fair", zhHans: "偏高", zhHant: "偏高", ko: "보통",
                     es: "Moderado", fr: "Modéré", de: "Erhöht", pt: "Moderado", it: "Moderato")
        case .serious:
            return t(ja: "高温", en: "Serious", zhHans: "较高", zhHant: "較高", ko: "높음",
                     es: "Alto", fr: "Élevé", de: "Hoch", pt: "Alto", it: "Alto")
        case .critical:
            return t(ja: "危険", en: "Critical", zhHans: "过热", zhHant: "過熱", ko: "위험",
                     es: "Crítico", fr: "Critique", de: "Kritisch", pt: "Crítico", it: "Critico")
        }
    }

    func intervalLabel(_ seconds: Double) -> String {
        let s = Int(seconds)
        switch lang {
        case .ja: return "\(s)秒"
        case .zhHans, .zhHant: return "\(s)秒"
        case .ko: return "\(s)초"
        default: return "\(s)s"
        }
    }

    func uptime(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let mins = (total % 3600) / 60
        switch lang {
        case .ja:
            if days > 0 { return "\(days)日 \(hours)時間 \(mins)分" }
            if hours > 0 { return "\(hours)時間 \(mins)分" }
            return "\(mins)分"
        case .zhHans:
            if days > 0 { return "\(days)天 \(hours)小时 \(mins)分" }
            if hours > 0 { return "\(hours)小时 \(mins)分" }
            return "\(mins)分钟"
        case .zhHant:
            if days > 0 { return "\(days)天 \(hours)小時 \(mins)分" }
            if hours > 0 { return "\(hours)小時 \(mins)分" }
            return "\(mins)分鐘"
        case .ko:
            if days > 0 { return "\(days)일 \(hours)시간 \(mins)분" }
            if hours > 0 { return "\(hours)시간 \(mins)분" }
            return "\(mins)분"
        case .fr:
            if days > 0 { return "\(days)j \(hours)h \(mins)m" }
            if hours > 0 { return "\(hours)h \(mins)m" }
            return "\(mins)m"
        case .de:
            if days > 0 { return "\(days)T \(hours)Std \(mins)Min" }
            if hours > 0 { return "\(hours)Std \(mins)Min" }
            return "\(mins)Min"
        case .it:
            if days > 0 { return "\(days)g \(hours)h \(mins)m" }
            if hours > 0 { return "\(hours)h \(mins)m" }
            return "\(mins)m"
        default:
            if days > 0 { return "\(days)d \(hours)h \(mins)m" }
            if hours > 0 { return "\(hours)h \(mins)m" }
            return "\(mins)m"
        }
    }

    func remainingTime(minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        switch lang {
        case .ja: return h > 0 ? "\(h)時間 \(m)分" : "\(m)分"
        case .zhHans: return h > 0 ? "\(h)小时 \(m)分" : "\(m)分钟"
        case .zhHant: return h > 0 ? "\(h)小時 \(m)分" : "\(m)分鐘"
        case .ko: return h > 0 ? "\(h)시간 \(m)분" : "\(m)분"
        case .de: return h > 0 ? "\(h)Std \(m)Min" : "\(m)Min"
        default: return h > 0 ? "\(h)h \(m)m" : "\(m)m"
        }
    }

    // MARK: - Dashboard Empty State

    var emptyDashboardTitle: String {
        t(ja: "表示する項目が選択されていません", en: "No metrics selected", zhHans: "未选择显示项目", zhHant: "未選擇顯示項目", ko: "표시할 항목이 선택되지 않았습니다",
          es: "No hay elementos seleccionados", fr: "Aucun élément sélectionné", de: "Keine Einträge ausgewählt", pt: "Nenhum item selecionado", it: "Nessun elemento selezionato")
    }

    var emptyDashboardSubtitle: String {
        t(ja: "右上の歯車アイコンから表示項目を ON にしてください。", en: "Enable items from the gear icon at the top right.", zhHans: "请点击右上角齿轮图标开启显示项目。", zhHant: "請點擊右上角齒輪圖示開啟顯示項目。", ko: "오른쪽 위 톱니바퀴 아이콘에서 항목을 켜주세요.",
          es: "Activa elementos desde el icono de engranaje arriba a la derecha.", fr: "Activez des éléments via l'icône d'engrenage en haut à droite.", de: "Aktiviere Einträge über das Zahnrad oben rechts.", pt: "Ative itens pelo ícone de engrenagem no canto superior direito.", it: "Attiva gli elementi dall'icona ingranaggio in alto a destra.")
    }

    // MARK: - CPU

    var cpuUser: String {
        t(ja: "ユーザー", en: "User", zhHans: "用户", zhHant: "使用者", ko: "사용자",
          es: "Usuario", fr: "Utilisateur", de: "Benutzer", pt: "Usuário", it: "Utente")
    }

    var cpuSystem: String {
        t(ja: "システム", en: "System", zhHans: "系统", zhHant: "系統", ko: "시스템",
          es: "Sistema", fr: "Système", de: "System", pt: "Sistema", it: "Sistema")
    }

    var cpuIdle: String {
        t(ja: "アイドル", en: "Idle", zhHans: "空闲", zhHant: "閒置", ko: "유휴",
          es: "Inactivo", fr: "Inactif", de: "Inaktiv", pt: "Ocioso", it: "Inattivo")
    }

    func cpuPerCore(_ count: Int) -> String {
        switch lang {
        case .ja: return "コア別使用率 (\(count)コア)"
        case .en: return "Per-Core Usage (\(count) cores)"
        case .zhHans: return "各核心使用率 (\(count)核)"
        case .zhHant: return "各核心使用率 (\(count)核心)"
        case .ko: return "코어별 사용률 (\(count)코어)"
        case .es: return "Uso por núcleo (\(count) núcleos)"
        case .fr: return "Utilisation par cœur (\(count) cœurs)"
        case .de: return "Auslastung pro Kern (\(count) Kerne)"
        case .pt: return "Uso por núcleo (\(count) núcleos)"
        case .it: return "Uso per core (\(count) core)"
        }
    }

    // MARK: - Memory

    var memoryPressure: String {
        t(ja: "プレッシャー", en: "Pressure", zhHans: "内存压力", zhHant: "記憶體壓力", ko: "메모리 압박",
          es: "Presión", fr: "Pression", de: "Speicherdruck", pt: "Pressão", it: "Pressione")
    }

    var memoryWired: String {
        t(ja: "確保中 (Wired)", en: "Wired", zhHans: "联动内存", zhHant: "固定記憶體", ko: "와이어드",
          es: "Fija (Wired)", fr: "Résidente", de: "Reserviert", pt: "Fixa (Wired)", it: "Riservata")
    }

    var memoryCompressed: String {
        t(ja: "圧縮メモリ", en: "Compressed", zhHans: "已压缩", zhHant: "已壓縮", ko: "압축됨",
          es: "Comprimida", fr: "Compressée", de: "Komprimiert", pt: "Comprimida", it: "Compressa")
    }

    var memoryCached: String {
        t(ja: "キャッシュ", en: "Cached", zhHans: "已缓存", zhHant: "快取", ko: "캐시됨",
          es: "En caché", fr: "En cache", de: "Gecacht", pt: "Em cache", it: "In cache")
    }

    var memorySwap: String {
        t(ja: "スワップ使用", en: "Swap Used", zhHans: "交换空间", zhHant: "交換空間", ko: "스왑 사용",
          es: "Swap usado", fr: "Swap utilisé", de: "Swap belegt", pt: "Swap usado", it: "Swap usato")
    }

    // MARK: - GPU

    var unavailable: String {
        t(ja: "取得不可", en: "Unavailable", zhHans: "不可用", zhHant: "無法取得", ko: "사용 불가",
          es: "No disponible", fr: "Indisponible", de: "Nicht verfügbar", pt: "Indisponível", it: "Non disponibile")
    }

    var gpuInUseMem: String {
        t(ja: "使用中メモリ", en: "In-Use Memory", zhHans: "已用显存", zhHant: "使用中記憶體", ko: "사용 중 메모리",
          es: "Memoria en uso", fr: "Mémoire utilisée", de: "Belegter Speicher", pt: "Memória em uso", it: "Memoria in uso")
    }

    var gpuAllocMem: String {
        t(ja: "割当メモリ", en: "Allocated Memory", zhHans: "已分配内存", zhHant: "已分配記憶體", ko: "할당된 메모리",
          es: "Memoria asignada", fr: "Mémoire allouée", de: "Zugewiesener Speicher", pt: "Memória alocada", it: "Memoria allocata")
    }

    var gpuUnavailableNote: String {
        t(ja: "IOAccelerator 統計を取得できませんでした。", en: "Could not read IOAccelerator statistics.", zhHans: "无法读取 IOAccelerator 统计信息。", zhHant: "無法讀取 IOAccelerator 統計資訊。", ko: "IOAccelerator 통계를 가져올 수 없습니다.",
          es: "No se pudieron leer las estadísticas de IOAccelerator.", fr: "Impossible de lire les statistiques IOAccelerator.", de: "IOAccelerator-Statistiken nicht lesbar.", pt: "Não foi possível ler estatísticas do IOAccelerator.", it: "Impossibile leggere le statistiche IOAccelerator.")
    }

    // MARK: - Network

    var netInterfaceIP: String {
        t(ja: "インターフェース / IP", en: "Interface / IP", zhHans: "接口 / IP", zhHant: "介面 / IP", ko: "인터페이스 / IP",
          es: "Interfaz / IP", fr: "Interface / IP", de: "Schnittstelle / IP", pt: "Interface / IP", it: "Interfaccia / IP")
    }

    var netSessionDown: String {
        t(ja: "累計受信 (起動後)", en: "Session Received", zhHans: "本次累计接收", zhHant: "本次累計接收", ko: "누적 수신",
          es: "Recibido (sesión)", fr: "Reçu (session)", de: "Empfangen (Sitzung)", pt: "Recebido (sessão)", it: "Ricevuti (sessione)")
    }

    var netSessionUp: String {
        t(ja: "累計送信 (起動後)", en: "Session Sent", zhHans: "本次累计发送", zhHant: "本次累計傳送", ko: "누적 송신",
          es: "Enviado (sesión)", fr: "Envoyé (session)", de: "Gesendet (Sitzung)", pt: "Enviado (sessão)", it: "Inviati (sessione)")
    }

    // MARK: - Disk

    func diskFree(_ formatted: String) -> String {
        switch lang {
        case .ja: return "空き \(formatted)"
        case .en: return "\(formatted) Free"
        case .zhHans: return "可用 \(formatted)"
        case .zhHant: return "可用 \(formatted)"
        case .ko: return "여유 \(formatted)"
        case .es: return "\(formatted) libres"
        case .fr: return "\(formatted) libres"
        case .de: return "\(formatted) frei"
        case .pt: return "\(formatted) livres"
        case .it: return "\(formatted) liberi"
        }
    }

    var diskRead: String {
        t(ja: "読込", en: "Read", zhHans: "读取", zhHant: "讀取", ko: "읽기",
          es: "Lectura", fr: "Lecture", de: "Lesen", pt: "Leitura", it: "Lettura")
    }

    var diskWrite: String {
        t(ja: "書込", en: "Write", zhHans: "写入", zhHant: "寫入", ko: "쓰기",
          es: "Escritura", fr: "Écriture", de: "Schreiben", pt: "Escrita", it: "Scrittura")
    }

    // MARK: - Sensors

    func thermalPrefix(_ level: ThermalLevel) -> String {
        let name = thermalName(level)
        switch lang {
        case .ja: return "サーマル: \(name)"
        case .zhHans: return "散热: \(name)"
        case .zhHant: return "散熱: \(name)"
        case .ko: return "발열: \(name)"
        case .es: return "Térmico: \(name)"
        case .fr: return "Thermique : \(name)"
        case .de: return "Thermik: \(name)"
        case .pt: return "Térmico: \(name)"
        case .it: return "Termico: \(name)"
        case .en: return "Thermal: \(name)"
        }
    }

    var thermalState: String {
        t(ja: "サーマル状態", en: "Thermal State", zhHans: "散热状态", zhHant: "散熱狀態", ko: "발열 상태",
          es: "Estado térmico", fr: "État thermique", de: "Thermischer Zustand", pt: "Estado térmico", it: "Stato termico")
    }

    var noHIDSensorsNote: String {
        t(ja: "温度センサー: この環境では権限なしで読み取れる HID センサーがありません",
          en: "Temperature: No privilege-free HID sensors available on this Mac",
          zhHans: "温度传感器：此设备无免权限可读的 HID 传感器",
          zhHant: "溫度感測器：此裝置無免權限可讀的 HID 感測器",
          ko: "온도 센서: 관리자 권한 없이 읽을 수 있는 HID 센서가 없습니다",
          es: "Temperatura: No hay sensores HID legibles sin privilegios",
          fr: "Température : Aucun capteur HID lisible sans privilèges",
          de: "Temperatur: Keine ohne Adminrechte lesbaren HID-Sensoren",
          pt: "Temperatura: Sem sensores HID legíveis sem privilégios",
          it: "Temperatura: Nessun sensore HID leggibile senza privilegi")
    }

    var fanLabel: String {
        t(ja: "ファン", en: "Fan", zhHans: "风扇", zhHant: "風扇", ko: "팬",
          es: "Ventilador", fr: "Ventilateur", de: "Lüfter", pt: "Ventoinha", it: "Ventola")
    }

    var fanUnavailable: String {
        t(ja: "ファンレス / 取得不可", en: "Fanless / Unavailable", zhHans: "无风扇 / 不可用", zhHant: "無風扇 / 無法取得", ko: "팬리스 / 사용 불가",
          es: "Sin ventilador / No disp.", fr: "Sans ventilateur / Indisp.", de: "Lüfterlos / Nicht verf.", pt: "Sem ventoinha / Indisp.", it: "Senza ventola / Non disp.")
    }

    // MARK: - Battery

    var acPower: String {
        t(ja: "AC 電源", en: "AC Power", zhHans: "交流电源", zhHant: "交流電源", ko: "AC 전원",
          es: "Corriente CA", fr: "Secteur", de: "Netzteil", pt: "Energia CA", it: "Alimentazione CA")
    }

    var batteryCharged: String {
        t(ja: "満充電", en: "Charged", zhHans: "已充满", zhHant: "已充滿", ko: "완충",
          es: "Cargada", fr: "Chargée", de: "Geladen", pt: "Carregada", it: "Carica")
    }

    var batteryCharging: String {
        t(ja: "充電中", en: "Charging", zhHans: "充电中", zhHant: "充電中", ko: "충전 중",
          es: "Cargando", fr: "En charge", de: "Lädt", pt: "Carregando", it: "In carica")
    }

    var batteryACConnected: String {
        t(ja: "AC 接続", en: "Plugged In", zhHans: "已接电源", zhHant: "已接電源", ko: "전원 연결됨",
          es: "Conectado", fr: "Branché", de: "Angeschlossen", pt: "Conectado", it: "Collegato")
    }

    var batteryACDraining: String {
        t(ja: "AC 接続・放電中", en: "Plugged In (Draining)", zhHans: "已接电源・放电中", zhHant: "已接電源・放電中", ko: "전원 연결・방전 중",
          es: "Conectado (descargando)", fr: "Branché (décharge)", de: "Netzteil (Entlädt)", pt: "Conectado (descarregando)", it: "Collegato (in scarica)")
    }

    var batteryOnBattery: String {
        t(ja: "バッテリー", en: "On Battery", zhHans: "使用电池", zhHant: "使用電池", ko: "배터리 사용",
          es: "Con batería", fr: "Sur batterie", de: "Akkubetrieb", pt: "Na bateria", it: "A batteria")
    }

    var batteryRemaining: String {
        t(ja: "残り時間", en: "Time Remaining", zhHans: "剩余时间", zhHant: "剩餘時間", ko: "남은 시간",
          es: "Tiempo restante", fr: "Temps restant", de: "Verbleibend", pt: "Tempo restante", it: "Tempo residuo")
    }

    var batteryHealth: String {
        t(ja: "最大容量 (劣化度)", en: "Max Capacity (Health)", zhHans: "最大容量 (健康度)", zhHant: "最大容量 (健康度)", ko: "최대 성능 (수명)",
          es: "Capacidad máx.", fr: "Capacité max.", de: "Max. Kapazität", pt: "Capacidade máx.", it: "Capacità max")
    }

    var batteryCycles: String {
        t(ja: "充放電回数", en: "Cycle Count", zhHans: "循环计数", zhHant: "循環使用次數", ko: "사이클 수",
          es: "Ciclos de carga", fr: "Nombre de cycles", de: "Ladezyklen", pt: "Ciclos", it: "Cicli di carica")
    }

    func cycleCountValue(_ n: Int) -> String {
        switch lang {
        case .ja: return "\(n) 回"
        case .zhHans, .zhHant: return "\(n) 次"
        case .ko: return "\(n)회"
        default: return "\(n)"
        }
    }

    var batteryInputPower: String {
        t(ja: "入力電力", en: "Input Power", zhHans: "输入功率", zhHant: "輸入功率", ko: "입력 전력",
          es: "Potencia de entrada", fr: "Puissance d'entrée", de: "Eingangsleistung", pt: "Potência de entrada", it: "Potenza in ingresso")
    }

    var batterySystemLoad: String {
        t(ja: "消費電力", en: "System Power", zhHans: "系统功耗", zhHant: "系統功耗", ko: "소비 전력",
          es: "Consumo del sistema", fr: "Consommation", de: "Leistungsaufnahme", pt: "Consumo do sistema", it: "Consumo di sistema")
    }

    var batteryOutputPower: String {
        t(ja: "出力電力", en: "Output Power", zhHans: "输出功率", zhHant: "輸出功率", ko: "출력 전력",
          es: "Potencia de salida", fr: "Puissance de sortie", de: "Ausgangsleistung", pt: "Potência de saída", it: "Potenza in uscita")
    }

    var batteryChargingPower: String {
        t(ja: "充電電力", en: "Charging Power", zhHans: "充电功率", zhHant: "充電功率", ko: "충전 전력",
          es: "Potencia de carga", fr: "Puissance de charge", de: "Ladeleistung", pt: "Potência de carga", it: "Potenza di carica")
    }

    var batteryAdapter: String {
        t(ja: "AC アダプタ", en: "AC Adapter", zhHans: "电源适配器", zhHant: "電源轉接器", ko: "전원 어댑터",
          es: "Adaptador CA", fr: "Adaptateur secteur", de: "Netzadapter", pt: "Adaptador CA", it: "Alimentatore")
    }

    var batteryTemp: String {
        t(ja: "バッテリー温度", en: "Battery Temp", zhHans: "电池温度", zhHant: "電池溫度", ko: "배터리 온도",
          es: "Temp. batería", fr: "Temp. batterie", de: "Akkutemperatur", pt: "Temp. bateria", it: "Temp. batteria")
    }

    var noInternalBattery: String {
        t(ja: "内蔵バッテリーなし（デスクトップ Mac）", en: "No internal battery (Desktop Mac)", zhHans: "无内置电池（桌面 Mac）", zhHant: "無內建電池（桌上型 Mac）", ko: "내장 배터리 없음 (데스크탑 Mac)",
          es: "Sin batería interna (Mac de escritorio)", fr: "Pas de batterie interne (Mac de bureau)", de: "Kein interner Akku (Desktop-Mac)", pt: "Sem bateria interna (Mac desktop)", it: "Nessuna batteria interna (Mac desktop)")
    }

    // MARK: - Processes

    var topProcessesTitle: String {
        t(ja: "トッププロセス (自ユーザー)", en: "Top Processes (User)", zhHans: "热门进程 (当前用户)", zhHant: "主要程序 (目前使用者)", ko: "상위 프로세스 (사용자)",
          es: "Procesos principales", fr: "Processus actifs", de: "Top-Prozesse (Benutzer)", pt: "Principais processos", it: "Processi principali")
    }

    var sortByCPU: String {
        t(ja: "CPU 順", en: "By CPU", zhHans: "按 CPU", zhHant: "依 CPU", ko: "CPU 순",
          es: "Por CPU", fr: "Par CPU", de: "Nach CPU", pt: "Por CPU", it: "Per CPU")
    }

    var sortByMemory: String {
        t(ja: "メモリ順", en: "By Memory", zhHans: "按内存", zhHant: "依記憶體", ko: "메모리 순",
          es: "Por memoria", fr: "Par mémoire", de: "Nach Speicher", pt: "Por memória", it: "Per memoria")
    }

    var sampling: String {
        t(ja: "計測中…", en: "Sampling…", zhHans: "采样中…", zhHant: "測量中…", ko: "측정 중…",
          es: "Midiendo…", fr: "Mesure…", de: "Wird gemessen…", pt: "Medindo…", it: "Misurazione…")
    }

    // MARK: - System

    var systemCardTitle: String {
        t(ja: "システム / ロードアベレージ", en: "System / Load Average", zhHans: "系统 / 平均负载", zhHant: "系統 / 平均負載", ko: "시스템 / 평균 부하",
          es: "Sistema / Carga media", fr: "Système / Charge moyenne", de: "System / Durchschnittslast", pt: "Sistema / Carga média", it: "Sistema / Carico medio")
    }

    var uptimeLabel: String {
        t(ja: "稼働時間 (Uptime)", en: "Uptime", zhHans: "运行时间", zhHant: "開機時間", ko: "가동 시간",
          es: "Tiempo activo", fr: "Disponibilité", de: "Betriebszeit", pt: "Tempo ativo", it: "Tempo di attività")
    }

    var modelLabel: String {
        t(ja: "モデル", en: "Model", zhHans: "型号", zhHant: "機型", ko: "모델",
          es: "Modelo", fr: "Modèle", de: "Modell", pt: "Modelo", it: "Modello")
    }

    func coresText(_ n: Int) -> String {
        switch lang {
        case .ja: return "\(n)コア"
        case .en: return "\(n) cores"
        case .zhHans: return "\(n)核"
        case .zhHant: return "\(n)核心"
        case .ko: return "\(n)코어"
        case .es: return "\(n) núcleos"
        case .fr: return "\(n) cœurs"
        case .de: return "\(n) Kerne"
        case .pt: return "\(n) núcleos"
        case .it: return "\(n) core"
        }
    }

    // MARK: - Bluetooth

    func deviceCount(_ n: Int) -> String {
        switch lang {
        case .ja: return "\(n) 台"
        case .zhHans: return "\(n) 台"
        case .zhHant: return "\(n) 台"
        case .ko: return "\(n)대"
        default: return "\(n)"
        }
    }

    var noBluetoothDevices: String {
        t(ja: "バッテリー情報を取得できる Bluetooth 機器がありません", en: "No Bluetooth devices with battery info connected", zhHans: "没有可读取电量的蓝牙设备", zhHant: "沒有可讀取電量的藍牙裝置", ko: "배터리 정보를 지원하는 Bluetooth 기기가 없습니다",
          es: "No hay dispositivos Bluetooth con información de batería", fr: "Aucun appareil Bluetooth avec niveau de batterie", de: "Keine Bluetooth-Geräte mit Akkuanzeige verbunden", pt: "Nenhum dispositivo Bluetooth com nível de bateria", it: "Nessun dispositivo Bluetooth con livello batteria")
    }

    // MARK: - Settings

    var noAdminTitle: String {
        t(ja: "管理者権限不要で動作中", en: "Running without Admin Privileges", zhHans: "无需管理员权限运行中", zhHant: "無需管理員權限運作中", ko: "관리자 권한 없이 실행 중",
          es: "Ejecutándose sin privilegios de admin", fr: "Exécution sans droits administrateur", de: "Läuft ohne Administratorrechte", pt: "Executando sem privilégios de admin", it: "In esecuzione senza privilegi di admin")
    }

    var noAdminSubtitle: String {
        t(ja: "一般ユーザー権限の標準 API のみで読み取っています", en: "Uses standard read-only user-level macOS APIs only", zhHans: "仅使用普通用户权限的只读系统 API", zhHant: "僅使用一般使用者權限的唯讀系統 API", ko: "일반 사용자 권한의 표준 읽기 전용 API만 사용합니다",
          es: "Solo usa APIs estándar de solo lectura de macOS", fr: "Utilise uniquement les API macOS standard en lecture seule", de: "Nutzt nur Standard-APIs von macOS im Lesemodus", pt: "Usa apenas APIs padrão somente leitura do macOS", it: "Usa solo API standard macOS in sola lettura")
    }

    var displayOrderHeading: String {
        t(ja: "表示項目・並び順", en: "Items & Order", zhHans: "显示项目与排序", zhHant: "顯示項目與排序", ko: "표시 항목 및 순서",
          es: "Elementos y orden", fr: "Éléments et ordre", de: "Einträge & Reihenfolge", pt: "Itens e ordem", it: "Elementi e ordine")
    }

    var dragToReorderHint: String {
        t(ja: "ドラッグで並び替え", en: "Drag to reorder", zhHans: "拖动排序", zhHant: "拖曳排序", ko: "드래그하여 순서 변경",
          es: "Arrastra para ordenar", fr: "Glisser pour trier", de: "Ziehen zum Sortieren", pt: "Arraste para ordenar", it: "Trascina per ordinare")
    }

    var colItem: String {
        t(ja: "項目", en: "Item", zhHans: "项目", zhHant: "項目", ko: "항목",
          es: "Elemento", fr: "Élément", de: "Eintrag", pt: "Item", it: "Elemento")
    }

    var colMenuBar: String {
        t(ja: "メニューバー", en: "Menu Bar", zhHans: "菜单栏", zhHant: "選單列", ko: "메뉴 막대",
          es: "Barra menú", fr: "Barre menus", de: "Menüleiste", pt: "Barra menu", it: "Barra menu")
    }

    var colPopover: String {
        t(ja: "詳細パネル", en: "Popover", zhHans: "详情面板", zhHant: "詳細面板", ko: "상세 패널",
          es: "Panel", fr: "Panneau", de: "Panel", pt: "Painel", it: "Pannello")
    }

    var menuBarStyleHeading: String {
        t(ja: "メニューバー表示スタイル", en: "Menu Bar Style", zhHans: "菜单栏显示样式", zhHant: "選單列顯示樣式", ko: "메뉴 막대 표시 스타일",
          es: "Estilo de barra de menú", fr: "Style de la barre des menus", de: "Menüleisten-Stil", pt: "Estilo da barra de menu", it: "Stile barra dei menu")
    }

    var refreshIntervalHeading: String {
        t(ja: "更新間隔", en: "Refresh Interval", zhHans: "刷新间隔", zhHant: "更新間隔", ko: "새로고침 간격",
          es: "Intervalo de actualización", fr: "Intervalle de mise à jour", de: "Aktualisierungsintervall", pt: "Intervalo de atualização", it: "Intervallo di aggiornamento")
    }

    var languageHeading: String {
        t(ja: "言語", en: "Language", zhHans: "语言", zhHant: "語言", ko: "언어",
          es: "Idioma", fr: "Langue", de: "Sprache", pt: "Idioma", it: "Lingua")
    }

    var launchAtLoginTitle: String {
        t(ja: "Mac 起動時に自動で開く", en: "Launch at Login", zhHans: "登录时自动启动", zhHant: "登入時自動開啟", ko: "로그인 시 자동 실행",
          es: "Abrir al iniciar sesión", fr: "Ouvrir à la connexion", de: "Bei Anmeldung starten", pt: "Abrir no login", it: "Avvia al login")
    }

    var launchAtLoginSubtitle: String {
        t(ja: "ログイン時にメニューバーへ自動常駐します", en: "Automatically start in the menu bar on login", zhHans: "登录时自动常驻于菜单栏", zhHant: "登入時自動常駐於選單列", ko: "로그인 시 메뉴 막대에 자동으로 표시됩니다",
          es: "Iniciar automáticamente en la barra de menú", fr: "Démarrer automatiquement dans la barre des menus", de: "Automatisch in der Menüleiste starten", pt: "Iniciar automaticamente na barra de menu", it: "Avvia automaticamente nella barra dei menu")
    }

    var resetDefaultsButton: String {
        t(ja: "初期設定に戻す", en: "Reset to Defaults", zhHans: "恢复默认设置", zhHant: "回復預設值", ko: "기본값으로 재설정",
          es: "Restablecer valores", fr: "Réinitialiser", de: "Zurücksetzen", pt: "Restaurar padrões", it: "Ripristina predefiniti")
    }
}

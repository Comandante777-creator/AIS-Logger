# NMEA Target Logger

Android-приложение для логирования навигационных целей по NMEA 0183 через TCP/IP.

Поддерживает:
- **ARPA** (TTM) — цели радара: дистанция, пеленг, CPA/TCPA
- **AIS** (AIVDM/AIVDO) — суда AIS: MMSI, позиция, скорость, курс, имя

Лог пишется в CSV, каждый сеанс — отдельный файл с меткой времени.

---

## Структура проекта

```
nmea_logger/
├── pubspec.yaml
├── lib/
│   ├── main.dart
│   ├── models/
│   │   └── target_entry.dart       — модель цели (AIS + ARPA)
│   ├── services/
│   │   ├── ais_decoder.dart        — декодер AIS payload (типы 1,2,3,5,18,21,24)
│   │   ├── nmea_parser.dart        — парсер NMEA строк + CRC
│   │   ├── nmea_service.dart       — TCP-соединение, CSV-лог, стримы
│   │   └── settings_service.dart   — хранение настроек (SharedPreferences)
│   └── screens/
│       ├── home_screen.dart        — главный экран (таблица целей + консоль)
│       ├── settings_screen.dart    — экран настроек
│       └── target_detail_screen.dart — детали выбранной цели
└── android/
    └── app/src/main/
        ├── AndroidManifest.xml
        └── res/xml/
            └── network_security_config.xml
```

---

## Сборка APK через Docker (рекомендуется)

Не нужно устанавливать Flutter, Android SDK или Java.
Нужен только **Docker Desktop** (Windows/macOS) или **Docker Engine** (Linux).

Скачать Docker: https://www.docker.com/products/docker-desktop

### Windows

```bat
build.bat
```

(двойной клик, или из CMD в папке проекта)

### Linux / macOS

```bash
chmod +x build.sh
./build.sh
```

**APK появится в `./output/nmea_logger.apk`**

---

### Что происходит внутри (первый запуск ~20 мин, повторные ~2 мин):

| Шаг | Действие |
|-----|----------|
| 1 | Скачивается образ Ubuntu 22.04 |
| 2 | Устанавливается Java 17 |
| 3 | Скачивается Android SDK + build-tools 34 |
| 4 | Скачивается Flutter 3.24.5 |
| 5 | Прогревается кэш Gradle |
| 6 | Компилируется APK |
| 7 | APK копируется в `./output/` |

Все скачанные слои Docker кэширует — повторный `build.sh` собирает APK за 1-2 минуты.

---

### Если нет интернета на ПК — перенос образа

Если Docker-образ нужно собрать на машине с интернетом и перенести на изолированную:

```bash
# На машине с интернетом — собрать и сохранить
docker build -t nmea-logger-builder .
docker save nmea-logger-builder | gzip > nmea-logger-builder.tar.gz

# На изолированной машине — загрузить и запустить
docker load < nmea-logger-builder.tar.gz
mkdir output
docker run --rm -v "$(pwd)/output:/output" nmea-logger-builder
```

---

## Сборка APK вручную (если Flutter уже установлен)

### Требования
- Flutter SDK ≥ 3.16 ([flutter.dev](https://flutter.dev/docs/get-started/install))
- Android SDK / Android Studio
- Java 17+

```bash
cd nmea_logger
flutter pub get
flutter build apk --release
# APK: build/app/outputs/flutter-apk/app-release.apk
```

### Установка на телефон

```bash
# Через adb (включить USB-отладку на телефоне)
adb install output/nmea_logger.apk
```

Или скопируй APK на телефон и установи вручную (нужно разрешить установку из неизвестных источников).

---

## Настройка

При первом запуске перейди в **Настройки** (иконка шестерёнки):

| Параметр | Описание | Пример |
|----------|----------|--------|
| IP-адрес | IP CTR / мультиплексора в локальной сети | `192.168.1.100` |
| TCP-порт | Порт NMEA 0183 сервера | `10110` |
| Логировать ARPA | Записывать TTM-цели | ✅ |
| Логировать AIS | Записывать AIVDM/AIVDO | ✅ |

**Стандартные порты NMEA 0183 по TCP:**
- `10110` — стандарт IEC 61162-450
- `2000` — часто используется на мостике
- `4001`, `4002` — некоторые мультиплексоры

---

## Лог-файл

CSV сохраняется в папке приложения:
```
/Android/data/com.example.nmea_target_logger/files/NMEA_Logs/targets_YYYYMMDD_HHmmssZ.csv
```

Доступен через «Файлы» → «Внутреннее хранилище» → «Android/data/...»
Или подключи телефон к ПК и забери через проводник.

### Столбцы CSV

| Столбец | Описание |
|---------|----------|
| `timestamp_utc` | ISO 8601, UTC |
| `sentence_type` | `ARPA_TTM` или `AIS_AIVDM` |
| `target_num` | Номер ARPA-цели |
| `distance_nm` | Дистанция (NM) |
| `bearing_deg` | Пеленг (°) |
| `bearing_ref` | T=истинный, R=относительный |
| `speed_kn` | Скорость (ARPA, уз) |
| `course_deg` | Курс (ARPA) |
| `cpa_nm` | Дистанция кратчайшего сближения (NM) |
| `tcpa_min` | Время до CPA (мин) |
| `target_name` | Имя ARPA-цели (если назначено) |
| `arpa_status` | T=track, Q=acquiring, L=lost |
| `mmsi` | MMSI судна (AIS) |
| `msg_type` | Тип AIS-сообщения (1–24) |
| `lat` / `lon` | Позиция AIS (десятичные градусы) |
| `ais_speed_kn` | Скорость (AIS, уз) |
| `ais_course_deg` | Курс (AIS) |
| `true_heading` | Истинный курс (°) |
| `nav_status` | Навигационный статус AIS |
| `ship_name` | Название судна |
| `callsign` | Позывной |
| `destination` | Порт назначения |
| `ship_type` | Тип судна (код ITU) |

---

## Поддерживаемые типы AIS-сообщений

| Тип | Описание |
|-----|----------|
| 1, 2, 3 | Position Report Class A |
| 5 | Static and Voyage Related Data |
| 18 | Standard Class B CS Position Report |
| 21 | Aid-to-Navigation Report |
| 24A/B | Class B CS Static Data Report |

Остальные типы логируются с MMSI без детального разбора.

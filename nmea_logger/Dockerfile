# ╔══════════════════════════════════════════════════════════════════╗
# ║  NMEA Target Logger — Docker Build                              ║
# ║  Собирает Android APK без локальной установки Flutter/Android   ║
# ╚══════════════════════════════════════════════════════════════════╝
#
# Использование:
#   docker build -t nmea-builder .
#   docker run --rm -v "$(pwd)/output:/output" nmea-builder
#
# APK появится в ./output/app-release.apk

# ── Версии инструментов ───────────────────────────────────────────────────────
ARG FLUTTER_VERSION=3.24.5
ARG ANDROID_CMDTOOLS_VERSION=11076708   # commandlinetools-linux, проверь на dl.google.com
ARG ANDROID_BUILD_TOOLS=34.0.0
ARG ANDROID_PLATFORM=android-34

# ── Базовый образ ─────────────────────────────────────────────────────────────
FROM ubuntu:22.04

ARG FLUTTER_VERSION
ARG ANDROID_CMDTOOLS_VERSION
ARG ANDROID_BUILD_TOOLS
ARG ANDROID_PLATFORM

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8

# ── 1. Системные зависимости ──────────────────────────────────────────────────
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    wget \
    git \
    unzip \
    xz-utils \
    zip \
    libglu1-mesa \
    openjdk-17-jdk-headless \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

ENV JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64

# ── 2. Android SDK ────────────────────────────────────────────────────────────
ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV PATH="${ANDROID_SDK_ROOT}/cmdline-tools/latest/bin:${ANDROID_SDK_ROOT}/platform-tools:${PATH}"

RUN mkdir -p ${ANDROID_SDK_ROOT}/cmdline-tools && \
    cd /tmp && \
    wget -q "https://dl.google.com/android/repository/commandlinetools-linux-${ANDROID_CMDTOOLS_VERSION}_latest.zip" \
        -O cmdtools.zip && \
    unzip -q cmdtools.zip -d /tmp/cmdtools && \
    mv /tmp/cmdtools/cmdline-tools ${ANDROID_SDK_ROOT}/cmdline-tools/latest && \
    rm -rf /tmp/cmdtools cmdtools.zip

# Принимаем лицензии и устанавливаем необходимые компоненты
RUN yes | sdkmanager --licenses > /dev/null 2>&1 || true && \
    sdkmanager \
        "platform-tools" \
        "platforms;${ANDROID_PLATFORM}" \
        "build-tools;${ANDROID_BUILD_TOOLS}" \
        "ndk;25.1.8937393"

# ── 3. Flutter SDK ────────────────────────────────────────────────────────────
ENV FLUTTER_HOME=/opt/flutter
ENV PATH="${FLUTTER_HOME}/bin:${PATH}"
ENV PUB_CACHE=/opt/pub-cache

RUN git clone --depth 1 \
        --branch ${FLUTTER_VERSION} \
        https://github.com/flutter/flutter.git \
        ${FLUTTER_HOME} && \
    flutter config --no-analytics && \
    flutter config --android-sdk ${ANDROID_SDK_ROOT} && \
    flutter precache --android && \
    flutter doctor -v || true

# ── 4. Предварительная загрузка Gradle и зависимостей ─────────────────────────
# Создаём dummy-проект чтобы прогреть кэш Gradle (ускоряет итоговую сборку)
RUN cd /tmp && \
    flutter create --org com.example --project-name warmup warmup_app && \
    cd warmup_app && \
    sed -i 's/minSdk = flutter.minSdkVersion/minSdk = 21/' android/app/build.gradle && \
    flutter build apk --debug 2>&1 | tail -5 && \
    cd / && rm -rf /tmp/warmup_app

# ── 5. Рабочая директория проекта ────────────────────────────────────────────
WORKDIR /app

# Сначала копируем pubspec — Docker закэширует слой зависимостей
COPY pubspec.yaml ./
RUN flutter pub get

# Копируем весь проект
COPY . .

# Повторный pub get после копирования полного проекта
RUN flutter pub get

# ── 6. Сборка APK ────────────────────────────────────────────────────────────
RUN flutter build apk --release 2>&1

# ── 7. Точка входа: копируем APK в /output ───────────────────────────────────
CMD ["/bin/sh", "-c", \
    "mkdir -p /output && \
     cp build/app/outputs/flutter-apk/app-release.apk /output/nmea_logger.apk && \
     echo '' && \
     echo '╔══════════════════════════════════════════╗' && \
     echo '║  APK готов: /output/nmea_logger.apk     ║' && \
     echo '╚══════════════════════════════════════════╝' && \
     ls -lh /output/nmea_logger.apk"]

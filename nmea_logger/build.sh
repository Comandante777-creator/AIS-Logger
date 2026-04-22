#!/usr/bin/env bash
# ──────────────────────────────────────────────────────────────────────────────
#  build.sh — сборка APK через Docker (Linux / macOS)
#  Запуск: ./build.sh
# ──────────────────────────────────────────────────────────────────────────────
set -euo pipefail

IMAGE="nmea-logger-builder:latest"
OUTPUT_DIR="$(pwd)/output"

echo "╔══════════════════════════════════════════════════════╗"
echo "║         NMEA Logger — Docker APK Builder            ║"
echo "╚══════════════════════════════════════════════════════╝"
echo ""

# Проверяем наличие Docker
if ! command -v docker &>/dev/null; then
    echo "❌ Docker не найден. Установи Docker Desktop или Docker Engine."
    exit 1
fi

echo "▶  Шаг 1/3: сборка Docker-образа (первый раз ~15-20 мин)…"
docker build -t "${IMAGE}" .

echo ""
echo "▶  Шаг 2/3: создание папки ./output …"
mkdir -p "${OUTPUT_DIR}"

echo ""
echo "▶  Шаг 3/3: извлечение APK…"
docker run --rm \
    -v "${OUTPUT_DIR}:/output" \
    "${IMAGE}"

echo ""
if [ -f "${OUTPUT_DIR}/nmea_logger.apk" ]; then
    SIZE=$(du -h "${OUTPUT_DIR}/nmea_logger.apk" | cut -f1)
    echo "✅ Готово! APK: ${OUTPUT_DIR}/nmea_logger.apk  (${SIZE})"
    echo ""
    echo "   Установка на Android (USB):"
    echo "   adb install ${OUTPUT_DIR}/nmea_logger.apk"
    echo ""
    echo "   Или скопируй APK на телефон и открой через файловый менеджер."
else
    echo "❌ APK не найден — проверь вывод выше на ошибки."
    exit 1
fi

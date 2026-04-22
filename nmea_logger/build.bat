@echo off
REM ──────────────────────────────────────────────────────────────────────────
REM  build.bat — сборка APK через Docker (Windows)
REM  Запуск: build.bat  (двойной клик или из CMD)
REM ──────────────────────────────────────────────────────────────────────────

setlocal enabledelayedexpansion

echo ╔══════════════════════════════════════════════════════╗
echo ║         NMEA Logger — Docker APK Builder            ║
echo ╚══════════════════════════════════════════════════════╝
echo.

REM Проверяем Docker
where docker >nul 2>&1
if errorlevel 1 (
    echo [ОШИБКА] Docker не найден.
    echo Скачай и установи Docker Desktop: https://www.docker.com/products/docker-desktop
    pause
    exit /b 1
)

set IMAGE=nmea-logger-builder:latest
set OUTPUT_DIR=%~dp0output

echo [1/3] Сборка Docker-образа (первый раз 15-20 мин, последующие — быстро)...
docker build -t %IMAGE% .
if errorlevel 1 (
    echo [ОШИБКА] Сборка образа не удалась.
    pause
    exit /b 1
)

echo.
echo [2/3] Создание папки output...
if not exist "%OUTPUT_DIR%" mkdir "%OUTPUT_DIR%"

echo.
echo [3/3] Извлечение APK из контейнера...
docker run --rm -v "%OUTPUT_DIR%:/output" %IMAGE%
if errorlevel 1 (
    echo [ОШИБКА] Запуск контейнера не удался.
    pause
    exit /b 1
)

echo.
if exist "%OUTPUT_DIR%\nmea_logger.apk" (
    echo [OK] APK готов: %OUTPUT_DIR%\nmea_logger.apk
    echo.
    echo Установка через adb:
    echo   adb install "%OUTPUT_DIR%\nmea_logger.apk"
    echo.
    echo Или скопируй APK на телефон вручную.
) else (
    echo [ОШИБКА] APK не найден — проверь вывод выше.
)

pause

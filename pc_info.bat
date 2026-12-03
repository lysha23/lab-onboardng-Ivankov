@echo off
chcp 65001 >nul
setlocal DisableDelayedExpansion
REM Аудит компьютера. Иванков Илья Александрович. 04.12.2026.
title Аудит компьютера
set "report=%~dp0pc_report.txt"
set "apps=%TEMP%\pc_apps_%RANDOM%_%RANDOM%.txt"
set "matches=%apps%.matches"
set /a checked=0, recommendations=0

REM Проверяем возможность записи отчёта.
type nul >"%report%"
if errorlevel 1 (
    echo Не удалось создать отчёт рядом со скриптом.
    pause
    exit /b 1
)

call :log "АУДИТ КОМПЬЮТЕРА"
set "line=Дата и время: %date% %time%"
call :log
call :log "========================================"
call :log "Получение сведений о системе..."

REM Каждый запрос независим. Перед запросом значение очищается.
call :collect "Операционная система" "(Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).Caption"
call :collect "Версия ОС" "(Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).Version"
call :collect "Процессор" "((Get-CimInstance Win32_Processor -ErrorAction Stop).Name -join ', ')"
call :collect "Всего памяти, ГБ" "[math]::Round((Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).TotalVisibleMemorySize / 1MB, 2)"
call :collect "Свободно памяти, ГБ" "[math]::Round((Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).FreePhysicalMemory / 1MB, 2)"
call :collect "Диск C, всего ГБ" "[math]::Round((Get-CimInstance Win32_LogicalDisk -Filter 'DeviceID=''C:''' -ErrorAction Stop).Size / 1GB, 2)"
call :collect "Диск C, свободно ГБ" "[math]::Round((Get-CimInstance Win32_LogicalDisk -Filter 'DeviceID=''C:''' -ErrorAction Stop).FreeSpace / 1GB, 2)"

call :log ""
call :log "Сбор списка установленных программ..."

REM Читаем обе разрядности реестра, а также программы пользователя.
REM Названия сортируются, повторы удаляются. Системные файлы не меняются.
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; try { $paths=@('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'); $names=@(Get-ItemProperty -Path $paths -ErrorAction SilentlyContinue | ForEach-Object { if ($_.DisplayName) { $_.DisplayName } }); $names | Sort-Object -Unique | Set-Content -LiteralPath $env:apps -Encoding UTF8 } catch { exit 1 }"
if errorlevel 1 goto apps_error
if not exist "%apps%" goto apps_error

REM Не выдаём отсутствие данных за отсутствие всех программ.
set "hasApps="
for /f "usebackq delims=" %%A in ("%apps%") do set "hasApps=1"
if not defined hasApps goto apps_error

call :log "УСТАНОВЛЕННЫЕ ПРОГРАММЫ"
for /f "usebackq delims=" %%A in ("%apps%") do (
    set "line=%%A"
    call :log
)

call :log ""
call :log "ПРОВЕРКА БАЗОВОГО ПО"

REM Поиск без учёта регистра. Достаточно одного совпадения.
call :category "Офисный пакет" "Office LibreOffice OpenOffice МойОфис" "Рекомендуется установить LibreOffice или согласованный офисный пакет."
call :category "Браузер" "Chrome Firefox Edge Яндекс Yandex" "Рекомендуется установить согласованный браузер."
call :category "Просмотр PDF" "Acrobat Foxit SumatraPDF" "Рекомендуется установить SumatraPDF или Foxit Reader."
call :category "Архиватор" "7-Zip WinRAR WinZip" "Рекомендуется установить 7-Zip или WinRAR."

REM Defender может отсутствовать в списке Uninstall.
call :log ""
call :log "Категория: антивирус"
set /a checked+=1
set "defender="
for /f "delims=" %%A in ('powershell.exe -NoProfile -Command "try { if ((Get-MpComputerStatus -ErrorAction Stop).AntivirusEnabled) { 'ACTIVE' } } catch {}" 2^>nul') do set "defender=%%A"
if defined defender (
    call :log "Выполнено: активен встроенный Microsoft Defender."
) else (
    findstr /i /l /c:"Kaspersky" /c:"ESET" /c:"Dr.Web" /c:"Avast" /c:"Bitdefender" "%apps%" >"%matches%"
    if errorlevel 1 (
        call :log "Антивирусная защита не подтверждена. Проверьте Безопасность Windows или корпоративный антивирус."
        set /a recommendations+=1
    ) else (
        call :log "Найден антивирус. Его активность необходимо проверить отдельно:"
        call :showmatches
    )
)

call :log ""
call :log "Edge может быть компонентом Windows, а не результатом настройки."
call :log "Просмотр PDF в браузере возможен; отдельный PDF-просмотрщик выбран как офисный стандарт."

call :log ""
call :log "ПРОГРАММЫ ДЛЯ ДОПОЛНИТЕЛЬНОЙ ПРОВЕРКИ"
call :group "Игровое ПО" "Steam Epic GOG Origin Ubisoft Battle.net Riot game gaming"
call :group "Торрент-клиенты" "torrent uTorrent BitTorrent qBittorrent Vuze"
call :group "Мессенджеры" "Discord Telegram WhatsApp Viber Skype"
call :group "Развлечения и оформление" "Wallpaper OBS Soundpad VLC AIMP"

call :log ""
call :log "Совпадение по названию не доказывает ненужность программы."
call :log "Рекомендации не являются указанием удалить ПО."
call :log "Необходимость программ определяет администратор с учётом рабочих задач."
goto finish

:apps_error
call :log "Не удалось получить непустой список программ."
call :log "Анализ ПО пропущен: отсутствие данных не означает отсутствие программ."

:finish
call :log ""
call :log "========================================"
set "line=Проверено категорий базового ПО: %checked%"
call :log
set "line=Рекомендаций: %recommendations%"
call :log
set "line=Отчёт сохранён: %report%"
call :log

REM Удаляем только временные файлы этого запуска.
if exist "%apps%" del /q "%apps%"
if exist "%matches%" del /q "%matches%"
pause
exit /b

:log
REM Аргумент для постоянного текста; line для данных из внешних источников.
REM Отложенное раскрытие защищает &, <, >, | в значениях от исполнения.
REM Пустой аргумент даёт пустую строку через echo(.
if not "%~1"=="" set "line=%~1"
setlocal EnableDelayedExpansion
echo(!line!
>>"!report!" echo(!line!
endlocal
set "line="
exit /b

:collect
REM Очищаем результат перед каждым запросом.
set "value="
for /f "delims=" %%A in ('powershell.exe -NoProfile -Command "[Console]::OutputEncoding=[Text.UTF8Encoding]::new(); try { %~2 } catch { exit 1 }" 2^>nul') do set "value=%%A"
if not defined value set "value=Данные получить не удалось"
setlocal EnableDelayedExpansion
set "line=%~1: !value!"
call :log
endlocal
exit /b

:category
set /a checked+=1
call :log ""
call :log "Категория: %~1"
findstr /i /l "%~2" "%apps%" >"%matches%"
if errorlevel 1 (
    call :log "Подходящая программа не обнаружена."
    call :log "%~3"
    set /a recommendations+=1
) else (
    call :log "Выполнено. Найдено:"
    call :showmatches
)
exit /b

:group
call :log ""
call :log "%~1"
findstr /i /l "%~2" "%apps%" >"%matches%"
if errorlevel 1 (
    call :log "Совпадений не найдено."
) else (
    call :log "Проверьте необходимость следующих программ:"
    call :showmatches
    REM Одна рекомендация на найденную группу.
    set /a recommendations+=1
)
exit /b

:showmatches
for /f "usebackq delims=" %%A in ("%matches%") do (
    set "line=%%A"
    call :log
)
exit /b

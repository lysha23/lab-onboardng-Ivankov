@echo off
chcp 65001 >nul
setlocal DisableDelayedExpansion
title Проверка логики аудита

set "apps=%TEMP%\audit_test_%RANDOM%_%RANDOM%.txt"
set "matches=%apps%.matches"
set "report=%~dp0test_results.txt"
set /a failures=0

type nul >"%report%"
if errorlevel 1 (
    echo Не удалось создать файл результатов.
    pause
    exit /b 1
)

call :log "ТЕСТИРОВАНИЕ ЛОГИКИ АУДИТА"
set "line=Дата: %date% %time%"
call :log

REM Тестовый список вместо реальных программ.
>"%apps%" echo LibreOffice
>>"%apps%" echo Mozilla Firefox
>>"%apps%" echo SumatraPDF
>>"%apps%" echo 7-Zip
>>"%apps%" echo Steam

call :log ""
call :log "ТЕСТ 1: архиватор и игровая платформа присутствуют."

REM Те же команды поиска, что используются в основном скрипте.
findstr /i /l "7-Zip WinRAR WinZip" "%apps%" >"%matches%"
if errorlevel 1 (
    call :log "ОШИБКА: архиватор не найден."
    set /a failures+=1
) else (
    call :log "УСПЕХ: архиватор найден, установка не требуется."
    call :showmatches
)

findstr /i /l "Steam Epic GOG Origin Ubisoft Battle.net Riot game gaming" "%apps%" >"%matches%"
if errorlevel 1 (
    call :log "ОШИБКА: игровая платформа не найдена."
    set /a failures+=1
) else (
    call :log "УСПЕХ: рекомендуется проверить необходимость игрового ПО:"
    call :showmatches
)

REM Второй набор: архиватора больше нет.
>"%apps%" echo LibreOffice
>>"%apps%" echo Mozilla Firefox
>>"%apps%" echo SumatraPDF
>>"%apps%" echo Steam

call :log ""
call :log "ТЕСТ 2: архиватор отсутствует."

findstr /i /l "7-Zip WinRAR WinZip" "%apps%" >"%matches%"
if errorlevel 1 (
    call :log "УСПЕХ: отсутствие архиватора обнаружено."
    call :log "Рекомендуется установить 7-Zip или WinRAR."
) else (
    call :log "ОШИБКА: обнаружен отсутствующий архиватор."
    set /a failures+=1
)

call :log ""
if "%failures%"=="0" (
    call :log "ИТОГ: обе тестовые ситуации проверены успешно."
) else (
    set "line=ИТОГ: обнаружено ошибок: %failures%"
    call :log
)
set "line=Результаты сохранены: %report%"
call :log

REM Удаляются только временные файлы этого теста.
if exist "%apps%" del /q "%apps%"
if exist "%matches%" del /q "%matches%"
pause
exit /b

:log
if not "%~1"=="" set "line=%~1"
setlocal EnableDelayedExpansion
echo(!line!
>>"!report!" echo(!line!
endlocal
set "line="
exit /b

:showmatches
for /f "usebackq delims=" %%A in ("%matches%") do (
    set "line=%%A"
    call :log
)
exit /b

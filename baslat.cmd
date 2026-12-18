@echo off
rem Overtime'i acar (konsol penceresi acmadan). En yeni exe (v10.7.1 > v10.7 > v10.6 > v10.5.1 > v10.5 > v10.4.1 > v10.4 > v10.3 > v10.2 > v10.1 > v10 > v9.6.5 > v9.6.4 > v9.6.3 > v9.6.2 > v9.6.1 > v9.6 > v9.5.1 > v9.5 > v9.4.4 > v9.4.3 > v9.4.2 > v9.4.1 > v9.4 > v9.3 > v9.2.1 > v9.2 > v9.1 > v9 > v8 > eski), yoksa Godot ile.
if exist "%~dp0build\Overtime_v10_7_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_7_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_7\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_7\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_6\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_6\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_5_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_5_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_5\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_5\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_4_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_4_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_4\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_4\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_3\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_3\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_2\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_2\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v10\Overtime.exe" (
  start "" "%~dp0build\Overtime_v10\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_6_5\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_6_5\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_6_4\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_6_4\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_6_3\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_6_3\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_6_2\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_6_2\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_6_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_6_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_6\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_6\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_5_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_5_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_5\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_5\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_4_4\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_4_4\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_4_3\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_4_3\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_4_2\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_4_2\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_4_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_4_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_4\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_4\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_3\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_3\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_2_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_2_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_2\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_2\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9_1\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9_1\Overtime.exe"
) else if exist "%~dp0build\Overtime_v9\Overtime.exe" (
  start "" "%~dp0build\Overtime_v9\Overtime.exe"
) else if exist "%~dp0build\Overtime\Overtime_v8.exe" (
  start "" "%~dp0build\Overtime\Overtime_v8.exe"
) else if exist "%~dp0build\Overtime\Overtime.exe" (
  start "" "%~dp0build\Overtime\Overtime.exe"
) else if defined OFIS_GODOT (
  start "" "%OFIS_GODOT%" --path "%~dp0."
) else (
  start "" "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "%~dp0."
)

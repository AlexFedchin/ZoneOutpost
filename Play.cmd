@echo off
rem Starts Zone Outpost (see play.ps1). It also starts and stops the local LLM.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0play.ps1"

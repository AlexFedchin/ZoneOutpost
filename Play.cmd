@echo off
rem Starts Zone Outpost. The game launches the local LLM (llm\llama-server.exe)
rem by itself and stops it when you quit.
cd /d "%~dp0"
start "" "engine\Godot_v4.7.2-stable_win64.exe" --path game

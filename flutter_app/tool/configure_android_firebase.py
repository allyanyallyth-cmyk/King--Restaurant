#!/usr/bin/env python3
"""Enable Google Services Gradle plugin for a Firebase-configured Flutter Android build."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
config = root / "android" / "app" / "google-services.json"
settings = root / "android" / "settings.gradle.kts"
app_gradle = root / "android" / "app" / "build.gradle.kts"

if not config.is_file():
    raise SystemExit("google-services.json is missing")
data = json.loads(config.read_text(encoding="utf-8"))
apps = data.get("client", [])
packages = {
    c.get("client_info", {}).get("android_client_info", {}).get("package_name")
    for c in apps
}
expected = "com.example.king_restaurant_app"
if expected not in packages:
    raise SystemExit(
        f"Firebase Android app package mismatch. Expected {expected}; found {sorted(p for p in packages if p)}"
    )
if not settings.is_file() or not app_gradle.is_file():
    raise SystemExit("Expected Flutter Kotlin Gradle files were not generated")

settings_text = settings.read_text(encoding="utf-8")
plugin_decl = '    id("com.google.gms.google-services") version "4.4.2" apply false'
if "com.google.gms.google-services" not in settings_text:
    marker = "plugins {"
    if marker not in settings_text:
        raise SystemExit("Could not locate plugins block in settings.gradle.kts")
    settings_text = settings_text.replace(marker, marker + "\\n" + plugin_decl, 1)
    settings.write_text(settings_text, encoding="utf-8")

app_text = app_gradle.read_text(encoding="utf-8")
app_apply = '    id("com.google.gms.google-services")'
if "com.google.gms.google-services" not in app_text:
    marker = "plugins {"
    if marker not in app_text:
        raise SystemExit("Could not locate plugins block in app/build.gradle.kts")
    app_text = app_text.replace(marker, marker + "\\n" + app_apply, 1)
    app_gradle.write_text(app_text, encoding="utf-8")

print(f"Configured Firebase Android app: {expected}")

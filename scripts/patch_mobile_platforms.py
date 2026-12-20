from pathlib import Path
import re

root = Path(__file__).resolve().parents[1] / "frontend"

manifest = root / "android/app/src/main/AndroidManifest.xml"
if manifest.exists():
    text = manifest.read_text(encoding="utf-8")
    permissions = [
        '    <uses-permission android:name="android.permission.INTERNET" />',
        '    <uses-permission android:name="android.permission.CAMERA" />',
    ]
    for permission in permissions:
        if permission not in text:
            text = text.replace("<application", permission + "\n    <application", 1)
    if "android:usesCleartextTraffic" not in text:
        text = text.replace("<application", '<application android:usesCleartextTraffic="true"', 1)
    manifest.write_text(text, encoding="utf-8")

for gradle_name in ("build.gradle", "build.gradle.kts"):
    gradle = root / "android/app" / gradle_name
    if gradle.exists():
        text = gradle.read_text(encoding="utf-8")
        text = text.replace("minSdk = flutter.minSdkVersion", "minSdk = 21")
        text = text.replace("minSdkVersion flutter.minSdkVersion", "minSdkVersion 21")
        gradle.write_text(text, encoding="utf-8")

plist = root / "ios/Runner/Info.plist"
if plist.exists():
    text = plist.read_text(encoding="utf-8")
    entries = '''\n\t<key>NSCameraUsageDescription</key>\n\t<string>SmartExpense uses the camera to read a receipt you choose to scan.</string>\n\t<key>NSPhotoLibraryUsageDescription</key>\n\t<string>SmartExpense accesses a selected receipt image for local text recognition.</string>\n\t<key>NSPhotoLibraryAddUsageDescription</key>\n\t<string>SmartExpense may save a receipt image only when you request it.</string>\n'''
    if "NSCameraUsageDescription" not in text:
        text = text.replace("</dict>", entries + "</dict>")
    plist.write_text(text, encoding="utf-8")

print("Mobile platform permissions and OCR minimum SDK settings are applied.")

# Google ML Kit text recognition requires an iOS deployment target of 15.0+.
podfile = root / "ios/Podfile"
if podfile.exists():
    text = podfile.read_text(encoding="utf-8")
    if re.search(r"^\s*platform :ios,", text, flags=re.MULTILINE):
        text = re.sub(r"^\s*platform :ios,.*$", "platform :ios, '15.0'", text, count=1, flags=re.MULTILINE)
    else:
        text = "platform :ios, '15.0'\n" + text
    podfile.write_text(text, encoding="utf-8")

pbxproj = root / "ios/Runner.xcodeproj/project.pbxproj"
if pbxproj.exists():
    text = pbxproj.read_text(encoding="utf-8")
    text = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;", "IPHONEOS_DEPLOYMENT_TARGET = 15.0;", text)
    pbxproj.write_text(text, encoding="utf-8")

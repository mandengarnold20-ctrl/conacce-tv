"""Ajoute les réglages iPhone de Conacce Afrique après `flutter create --platforms ios`.

- Nom affiché : « Conacce Afrique »
- Radio et cultes audio en arrière-plan (écran verrouillé)
- Déclaration de chiffrement (aucun chiffrement propre : HTTPS seulement)
- Flux audio/vidéo des radios partenaires autorisés même en http
- iPhone uniquement (pas de version iPad à faire valider)
- Icône Conacce, écran de lancement bleu nuit
- Manifeste de confidentialité (PrivacyInfo.xcprivacy) exigé par Apple
Le script peut être relancé : il ne duplique rien.
"""
import json
import plistlib
import re
import shutil
import subprocess
from pathlib import Path

ios = Path("ios")
runner = ios / "Runner"

# ─── Info.plist ───
info_path = runner / "Info.plist"
with info_path.open("rb") as f:
    info = plistlib.load(f)
info["CFBundleDisplayName"] = "Conacce Afrique"
info["CFBundleName"] = "Conacce Afrique"
info["UIBackgroundModes"] = ["audio"]
info["ITSAppUsesNonExemptEncryption"] = False
info["NSAppTransportSecurity"] = {"NSAllowsArbitraryLoadsForMedia": True}
info["LSApplicationQueriesSchemes"] = ["https", "http", "mailto", "tel", "whatsapp"]
info["UIStatusBarStyle"] = "UIStatusBarStyleLightContent"
info["UIViewControllerBasedStatusBarAppearance"] = False
# iPhone : portrait, et paysage pour regarder la TV en grand.
info["UISupportedInterfaceOrientations"] = [
    "UIInterfaceOrientationPortrait",
    "UIInterfaceOrientationLandscapeLeft",
    "UIInterfaceOrientationLandscapeRight",
]
info.pop("UISupportedInterfaceOrientations~ipad", None)
with info_path.open("wb") as f:
    plistlib.dump(info, f)
print("Info.plist configuré.")

# ─── Projet Xcode : iPhone uniquement, version minimale iOS 13 ───
pbx_path = ios / "Runner.xcodeproj" / "project.pbxproj"
pbx = pbx_path.read_text(encoding="utf-8")
pbx = pbx.replace('TARGETED_DEVICE_FAMILY = "1,2";', 'TARGETED_DEVICE_FAMILY = 1;')
if "TARGETED_DEVICE_FAMILY" not in pbx:
    pbx = pbx.replace("SDKROOT = iphoneos;", "SDKROOT = iphoneos;\n\t\t\t\tTARGETED_DEVICE_FAMILY = 1;")
pbx = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = \d+(\.\d+)?;", "IPHONEOS_DEPLOYMENT_TARGET = 13.0;", pbx)
pbx_path.write_text(pbx, encoding="utf-8")

podfile = ios / "Podfile"
if podfile.exists():
    pod = podfile.read_text(encoding="utf-8")
    pod = re.sub(r"^#?\s*platform :ios, '[\d.]+'", "platform :ios, '13.0'", pod, count=1, flags=re.M)
    podfile.write_text(pod, encoding="utf-8")
print("Projet : iPhone uniquement, iOS 13 minimum.")

# ─── Icône (toutes les tailles, sans transparence) ───
src = Path("assets/icon/icon-1024.png")
icons = runner / "Assets.xcassets" / "AppIcon.appiconset"
if src.exists() and icons.exists():
    for png in icons.glob("*.png"):
        out = subprocess.run(["sips", "-g", "pixelWidth", str(png)], capture_output=True, text=True).stdout
        m = re.search(r"pixelWidth: (\d+)", out)
        if not m:
            continue
        size = m.group(1)
        # Apple refuse une icône avec transparence (canal alpha) : passage par le JPEG, qui n'en a pas.
        tmp = png.with_suffix(".tmp.jpg")
        subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "100", "-z", size, size, str(src), "--out", str(tmp)], check=True, capture_output=True)
        subprocess.run(["sips", "-s", "format", "png", str(tmp), "--out", str(png)], check=True, capture_output=True)
        tmp.unlink()
    alpha = subprocess.run(["sips", "-g", "hasAlpha", str(next(icons.glob("*.png")))], capture_output=True, text=True).stdout
    print("Icône Conacce installée (sans transparence) :", alpha.strip().splitlines()[-1])

# ─── Écran de lancement : fond bleu nuit (comme l'appli) au lieu du blanc ───
launch = runner / "Base.lproj" / "LaunchScreen.storyboard"
if launch.exists():
    sb = launch.read_text(encoding="utf-8")
    sb = re.sub(
        r'<color key="backgroundColor"[^>]*/>',
        '<color key="backgroundColor" red="0.031" green="0.059" blue="0.263" alpha="1" colorSpace="custom" customColorSpace="sRGB"/>',
        sb,
    )
    launch.write_text(sb, encoding="utf-8")
    print("Écran de lancement bleu nuit.")

# ─── Manifeste de confidentialité ───
# Données déclarées : commentaires et messages (contenu écrit par l'utilisateur, prénom et téléphone facultatifs,
# pays déduit de la connexion et modifiable),
# identifiant aléatoire pour les statistiques (non lié à l'identité) ; aucun pistage, aucune publicité.
def collected(kind, purposes, linked=False):
    return {
        "NSPrivacyCollectedDataType": kind,
        "NSPrivacyCollectedDataTypeLinked": linked,
        "NSPrivacyCollectedDataTypeTracking": False,
        "NSPrivacyCollectedDataTypePurposes": purposes,
    }

APP = "NSPrivacyCollectedDataTypePurposeAppFunctionality"
ANALYTICS = "NSPrivacyCollectedDataTypePurposeAnalytics"
privacy = {
    "NSPrivacyTracking": False,
    "NSPrivacyTrackingDomains": [],
    "NSPrivacyCollectedDataTypes": [
        collected("NSPrivacyCollectedDataTypeName", [APP], linked=True),
        collected("NSPrivacyCollectedDataTypeCoarseLocation", [APP], linked=True),
        collected("NSPrivacyCollectedDataTypePhoneNumber", [APP], linked=True),
        collected("NSPrivacyCollectedDataTypeOtherUserContent", [APP], linked=True),
        collected("NSPrivacyCollectedDataTypeDeviceID", [APP, ANALYTICS]),
        collected("NSPrivacyCollectedDataTypeProductInteraction", [ANALYTICS]),
    ],
    "NSPrivacyAccessedAPITypes": [
        {"NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
         "NSPrivacyAccessedAPITypeReasons": ["CA92.1"]},
    ],
}
manifest = runner / "PrivacyInfo.xcprivacy"
with manifest.open("wb") as f:
    plistlib.dump(privacy, f)

# Ajout du fichier au projet Xcode (cible Runner) avec l'outil xcodeproj fourni avec CocoaPods.
ruby = r'''
require "xcodeproj"
p = Xcodeproj::Project.open("ios/Runner.xcodeproj")
t = p.targets.find { |x| x.name == "Runner" }
g = p.main_group["Runner"]
unless g.files.any? { |f| f.path == "PrivacyInfo.xcprivacy" }
  ref = g.new_reference("PrivacyInfo.xcprivacy")
  t.add_resources([ref])
  p.save
end
puts "Manifeste de confidentialité ajouté au projet."
'''
subprocess.run(["ruby", "-e", ruby], check=True)
print("Réglages iPhone terminés.")

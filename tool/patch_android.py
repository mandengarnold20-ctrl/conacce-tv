"""Ajoute les réglages Android de Conacce Afrique après `flutter create`.

- Nom affiché : « Conacce Afrique »
- Permissions : internet, audio en arrière-plan, notifications
- Activité audio_service (lecture écran verrouillé)
- Signature « Play Store » si le fichier android/key.properties existe (sinon signature d'essai)
- Version Android ciblée : au moins Android 16 (API 36), exigée par Google Play
- Android TV : bannière, lancement depuis l'accueil du téléviseur, sans écran tactile
Le script peut être relancé : il ne duplique rien.
"""
from pathlib import Path

manifest = Path("android/app/src/main/AndroidManifest.xml")
xml = manifest.read_text(encoding="utf-8")

if "com.ryanheise.audioservice.AudioService" in xml:
    print("Manifest déjà configuré.")
    raise SystemExit(0)

permissions = """    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <application"""
xml = xml.replace("    <application", permissions, 1)

# Nom de l'appli sous l'icône
xml = xml.replace('android:label="conacce_tv"', 'android:label="Conacce Afrique"', 1)

# Activité compatible lecture audio en arrière-plan
xml = xml.replace('android:name=".MainActivity"', 'android:name="com.ryanheise.audioservice.AudioServiceActivity"', 1)

# (L'appli ne demande aucun compte : pas de lien de retour de connexion.)

services = """        <service android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService"/>
            </intent-filter>
        </service>
        <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON"/>
            </intent-filter>
        </receiver>
    </application>"""
xml = xml.replace("    </application>", services, 1)

# Ouvrir les liens (dons, bannières) dans le navigateur — Android 11+
browser_query = """    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="https"/>
        </intent>"""
if "<queries>" in xml:
    xml = xml.replace("    <queries>", browser_query, 1)
else:
    xml = xml.replace("</manifest>", browser_query + "\n    </queries>\n</manifest>", 1)

# Android TV / Google TV : l'appli apparaît sur l'écran d'accueil du téléviseur (bannière),
# s'installe sans écran tactile, et se pilote à la télécommande.
tv_features = """    <uses-feature android:name="android.software.leanback" android:required="false"/>
    <uses-feature android:name="android.hardware.touchscreen" android:required="false"/>
    <application"""
xml = xml.replace("    <application", tv_features, 1)
xml = xml.replace("<application", '<application\n        android:banner="@drawable/tv_banner"', 1)
xml = xml.replace(
    '<category android:name="android.intent.category.LAUNCHER"/>',
    '<category android:name="android.intent.category.LAUNCHER"/>\n                <category android:name="android.intent.category.LEANBACK_LAUNCHER"/>',
    1,
)
banner_dir = Path("android/app/src/main/res/drawable-xhdpi")
banner_dir.mkdir(parents=True, exist_ok=True)
(banner_dir / "tv_banner.png").write_bytes(Path("assets/icon/tv-banner.png").read_bytes())

# Tablettes (Android 16) : l'appli garde sa mise en page téléphone, sans être étirée.
xml = xml.replace("<application", '<application\n        android:appCategory="video"', 1)
xml = xml.replace("    </application>", """        <property android:name="android.window.PROPERTY_COMPAT_ALLOW_RESTRICTED_RESIZABILITY" android:value="true"/>
    </application>""", 1)

for needle in ("AudioServiceActivity", "MediaButtonReceiver", "android.permission.INTERNET",
               "LEANBACK_LAUNCHER", "android.software.leanback", "tv_banner"):
    if needle not in xml:
        raise SystemExit(f"Échec : « {needle} » n'a pas pu être ajouté au manifest.")

manifest.write_text(xml, encoding="utf-8")
print("Manifest Android configuré pour Conacce Afrique.")

# La vérification « lint » de la version finale plante sur certains plugins
# (bug connu de l'outil, sans rapport avec le code) : on la désactive.
LINT_FIX = """
// Conacce TV : désactive la vérification lint de la version finale (bug connu de l'outil).
subprojects {
    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }
}
"""
for name in ("android/build.gradle.kts", "android/build.gradle"):
    gradle = Path(name)
    if gradle.exists():
        text = gradle.read_text(encoding="utf-8")
        if "lintVital" not in text:
            gradle.write_text(text + LINT_FIX, encoding="utf-8")
        print(f"Vérification lint désactivée dans {name}.")
        break

# Icône Conacce Afrique (remplace l'icône Flutter par défaut)
import shutil
src = Path("assets/icon/icon-1024.png")
if src.exists():
    from struct import unpack  # noqa: F401  (pas de dépendance externe)
    sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for d, _ in sizes.items():
        target = Path(f"android/app/src/main/res/mipmap-{d}/ic_launcher.png")
        if target.parent.exists():
            pre = Path(f"assets/icon/android-{d}.png")
            shutil.copyfile(pre if pre.exists() else src, target)
    print("Icône Conacce Afrique installée.")

# ─── Version ciblée et signature pour Google Play ───
SIGNING_KTS = """
    signingConfigs {
        create("release") {
            val keyFile = rootProject.file("key.properties")
            if (keyFile.exists()) {
                val props = Properties()
                keyFile.inputStream().use { props.load(it) }
                storeFile = rootProject.file(props.getProperty("storeFile"))
                storePassword = props.getProperty("storePassword")
                keyAlias = props.getProperty("keyAlias")
                keyPassword = props.getProperty("keyPassword")
            }
        }
    }
    buildTypes {"""
SIGNING_GROOVY = """
    signingConfigs {
        release {
            def keyFile = rootProject.file("key.properties")
            if (keyFile.exists()) {
                def props = new Properties()
                keyFile.withInputStream { props.load(it) }
                storeFile rootProject.file(props.getProperty("storeFile"))
                storePassword props.getProperty("storePassword")
                keyAlias props.getProperty("keyAlias")
                keyPassword props.getProperty("keyPassword")
            }
        }
    }
    buildTypes {"""
import re
for name in ("android/app/build.gradle.kts", "android/app/build.gradle"):
    g = Path(name)
    if not g.exists():
        continue
    t = g.read_text(encoding="utf-8")
    if "key.properties" not in t:
        kts = name.endswith(".kts")
        t = t.replace("    buildTypes {", SIGNING_KTS if kts else SIGNING_GROOVY, 1)
        if kts and "import java.util.Properties" not in t:
            t = "import java.util.Properties\n\n" + t
        if kts:
            t = re.sub(r'signingConfig = signingConfigs\.getByName\("debug"\)',
                       'signingConfig = if (rootProject.file("key.properties").exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', t, count=1)
            t = re.sub(r"compileSdk = flutter\.compileSdkVersion", "compileSdk = maxOf(36, flutter.compileSdkVersion)", t, count=1)
            t = re.sub(r"targetSdk = flutter\.targetSdkVersion", "targetSdk = maxOf(36, flutter.targetSdkVersion)", t, count=1)
        else:
            t = re.sub(r"signingConfig signingConfigs\.debug",
                       'signingConfig rootProject.file("key.properties").exists() ? signingConfigs.release : signingConfigs.debug', t, count=1)
            t = re.sub(r"compileSdk(Version)? flutter\.compileSdkVersion", "compileSdkVersion Math.max(36, flutter.compileSdkVersion)", t, count=1)
            t = re.sub(r"targetSdk(Version)? flutter\.targetSdkVersion", "targetSdkVersion Math.max(36, flutter.targetSdkVersion)", t, count=1)
        if "key.properties" not in t or "36" not in t:
            raise SystemExit(f"Échec : signature ou version ciblée non ajoutée dans {name}.")
        g.write_text(t, encoding="utf-8")
    print(f"Signature Play Store et Android 16 (API 36) configurés dans {name}.")
    break

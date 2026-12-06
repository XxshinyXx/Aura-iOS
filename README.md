# Aura iOS (Native Swift + SwiftUI)

Komplett native iOS-App für **Aura** (`Swift 5`, `SwiftUI`, `AVFoundation`/`AVPlayer`, `MediaPlayer` Lockscreen-Controls, `CryptoKit` Offline-`.m4a`-Cache, keine WebView, keine PWA).

## Kostenlos `.ipa` bauen & aufs iPhone installieren (0 €, ohne eigenen Mac)

1. Lade den gesamten Ordner (inkl. verstecktem `.github/workflows/build-ipa.yml`-Ordner!) in ein neues **Public GitHub Repository** hoch (bei Public Repos sind `macos-latest` Runner von GitHub unbegrenzt & kostenlos).
2. Öffne auf GitHub den Tab **Actions** → klicke auf **Build Aura iOS IPA** (startet automatisch beim Push oder manuell über **Run workflow**).
3. Lade nach ca. 2–3 Minuten das fertige Artifact **`Aura-iOS-IPA`** (`Aura-Unsigned.ipa`) herunter.
4. Installiere `Aura-Unsigned.ipa` mit **Sideloadly** (Windows/Mac) oder **AltStore / SideStore** mit deiner normalen kostenlosen Apple-ID aufs iPhone.

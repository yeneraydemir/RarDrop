# Unpackly'yi Mac App Store'a gönderme

Proje App Store'un teknik şartlarına göre hazırlandı. Geriye yalnızca Apple hesabınızla yapılan adımlar kalıyor.

## Projede hazır olanlar

| Şart | Durum |
| --- | --- |
| App Sandbox | `Resources/Unpackly.entitlements` — sandbox + kullanıcının seçtiği dosyalar + güvenlik kapsamlı yer imleri + İndirilenler |
| Gizlilik bildirimi | `Resources/PrivacyInfo.xcprivacy` — veri toplama yok, izleme yok; UserDefaults, dosya zaman damgası, boş disk alanı ve sistem saati API'leri için gerekçeler yazıldı |
| Evrensel ikili | arm64 + x86_64 (`--appstore` başka türlüsüne izin vermez) |
| Hardened Runtime | açık |
| Info.plist | bundle id, sürüm / derleme numarası, `LSApplicationCategoryType = Utilities`, `LSMinimumSystemVersion = 14.0`, belge türleri |
| Simge | `AppIcon.icns` 16 px – 1024 px (512@2x dahil) |
| Ağ erişimi | yok (ağ yetkisi istenmiyor) |
| Marka | Uygulama adında "RAR" yok; "RAR" yalnızca desteklenen biçimi anlatmak için geçiyor |

## Sizin yapmanız gerekenler

1. **Apple Developer Program** üyeliği (yıllık ücretli).
2. developer.apple.com → *Certificates, IDs & Profiles*:
   - `com.yeneraydemir.Unpackly` bundle ID'sini kaydedin (başka bir ID isterseniz `Resources/Info.plist` ve
     `scripts/build-app.sh` içindeki `BUNDLE_ID` değerini değiştirin).
   - **Apple Distribution** ve **Mac Installer Distribution** sertifikalarını oluşturup anahtar zincirine yükleyin.
   - Bu bundle ID için bir **Mac App Store** provisioning profile oluşturup indirin.
3. **App Store Connect**'te yeni bir macOS uygulaması açın:
   - Ad: **Unpackly** (alınmışsa küçük bir ek yapın, ör. "Unpackly – Archive Extractor").
   - Alt başlık önerisi: *"Open RAR & RAR5 archives"*. "RAR" burada yalnızca biçimi anlatır; uygulama adına koymayın.
   - Kategori: Utilities · Yaş sınırı: 4+ · Gizlilik: **Data Not Collected**.
4. Paketi oluşturun ve yükleyin:

   ```bash
   SIGN_IDENTITY="Apple Distribution: Adınız (TEAMID)" \
   INSTALLER_IDENTITY="3rd Party Mac Developer Installer: Adınız (TEAMID)" \
   PROVISIONING_PROFILE=~/Downloads/Unpackly.provisionprofile \
   TEAM_ID=TEAMID VERSION=1.2.0 \
   ./scripts/build-app.sh --appstore
   ```

   Oluşan `build/Unpackly-1.2.0-appstore.pkg` dosyasını **Transporter** uygulamasıyla yükleyin. Her yüklemede
   `BUILD_NUMBER` büyümelidir (varsayılan değer tarih-saattir, yani bu kendiliğinden sağlanır).
5. **Ekran görüntüleri:** 2880×1800, 2560×1600, 1440×900 veya 1280×800. `docs/` klasöründekiler fikir verir.
6. **İnceleme notu (App Review):** Şunu yazmanız faydalı olur: *"İndirilenler klasörü dışındaki bir klasörde
   arşivin yanına çıkarırken uygulama, sandbox nedeniyle o klasöre bir kez erişim izni ister."* İncelemecinin
   deneyebilmesi için örnek bir `.rar` dosyası ekleyin.
7. **Şifreleme beyanı (export compliance):** Unpackly, şifreli arşivleri açmak için UnRAR'ın AES şifre çözme kodunu
   içerir. App Store Connect "uygulamanız şifreleme kullanıyor mu" diye sorar: cevap **evet**. Bunun bir muafiyet
   kapsamına girip girmediğini Apple'ın *Export Compliance* belgelerine göre siz belirleyin. Karar verince
   isterseniz `Info.plist` dosyasına `ITSAppUsesNonExemptEncryption` anahtarını ekleyerek her yüklemede aynı soruyu
   yanıtlamaktan kurtulabilirsiniz.

## GitHub için imzalı ve notarize edilmiş indirme

*Developer ID Application* ve *Developer ID Installer* sertifikalarınız varsa, indirenler Gatekeeper uyarısı görmez:

```bash
xcrun notarytool store-credentials unpackly --apple-id you@example.com --team-id TEAMID
SIGN_IDENTITY="Developer ID Application: Adınız (TEAMID)" \
INSTALLER_IDENTITY="Developer ID Installer: Adınız (TEAMID)" NOTARY_PROFILE=unpackly \
./scripts/build-app.sh --notarize
```

## Lisans notu

UnRAR lisansı, kodun ücretli dağıtımı da dahil kullanılmasına izin verir. Şartı, RAR arşivi oluşturan bir program
geliştirilmemesi ve lisans metninin pakete eklenmesidir. Lisans metni `Contents/Resources/licenses/` klasöründe
uygulamayla birlikte gelir.

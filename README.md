<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Unpackly icon">
</p>

<h1 align="center">Unpackly</h1>

<p align="center">
  <b>macOS için hızlı, sade ve tamamen yerel (native) bir RAR açıcı.</b><br>
  A fast, clean, fully native RAR extractor for macOS.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-blue">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-orange">
  <img alt="Universal" src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-purple">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-green">
</p>

<p align="center">
  <img src="docs/screenshot-tr.png" width="820" alt="Unpackly ekran görüntüsü">
</p>

[🇹🇷 Türkçe](#-türkçe) · [🇬🇧 English](#-english)

---

## 🇹🇷 Türkçe

Unpackly, RAR arşivlerini açmak için yazılmış küçük ve hızlı bir macOS uygulamasıdır. SwiftUI ile yazılmıştır,
Apple Silicon ve Intel Mac'lerde yerel olarak çalışır ve RAR'ın sahibi RARLAB'ın resmi **UnRAR** kütüphanesini
kullanır — bu yüzden her RAR sürümünü (RAR 1.5'ten RAR 7'ye, RAR5 dahil) doğru şekilde açar.

### Özellikler

- **Sürükle-bırak:** Arşivleri pencereye, Dock simgesine bırakın ya da Finder'da çift tıklayın.
- **Tüm RAR sürümleri:** RAR 1.5 – 4.x, RAR5 ve RAR 7 (büyük sözlük boyutları dahil).
- **Şifreli arşivler:** Dosyaları şifreli veya *dosya adları da şifreli* arşivler. Şifre doğrudan pencerede istenir,
  yanlış şifre anlaşılır şekilde bildirilir.
- **Çok parçalı arşivler:** `film.part1.rar`, `part01.rar` … veya eski `.rar/.r00/.r01` adlandırması.
  Hangi parçayı açarsanız açın Unpackly ilk parçayı kendisi bulur; eksik parça varsa adını söyler.
- **İçeriğe göz atma:** Klasör ağacı, Finder simgeleri, boyut / sıkıştırılmış boyut / tarih sütunları,
  sıralama ve arama. İstediğiniz dosya veya klasörleri **seçip yalnızca onları** çıkarabilirsiniz.
- **Akıllı yerleştirme:** Arşivde tek bir öğe varsa doğrudan yerine konur; birden çok öğe varsa arşiv adıyla
  bir klasör oluşturulur. **Var olan hiçbir dosyanın üzerine yazılmaz** (`Klasör 2`, `dosya 2.txt` …).
- **Güvenli çıkarma:** Dosyalar önce gizli geçici bir klasöre açılır, iş bitince yerine taşınır. İptal edilen
  veya hata veren işlem hedef klasörde iz bırakmaz.
- **Canlı ilerleme:** Yüzde, hız (MB/sn), kalan süre, o an açılan dosya ve Dock simgesinde yüzde rozeti. İstediğiniz an iptal.
- **Bütünlük testi:** Çıkarmadan tüm dosyaların sağlama (CRC/BLAKE2) değerlerini doğrulayın (⌘T).
- **Sıra (kuyruk):** Birden fazla arşiv bırakın, "Tümünü Çıkar" ile sırayla açılsın.
- **Ayarlar:** Finder'dan açınca hemen çıkar / önce içeriği göster, hedef klasör (arşivin yanı / her seferinde sor /
  sabit klasör), klasör oluşturma kuralı, Finder'da göster, ses çal, arşivi Çöp'e taşı, iş bitince uygulamadan çık,
  RAR dosyaları için varsayılan uygulama yap.
- **Türkçe ve İngilizce** arayüz (sistem diline göre otomatik).

<p align="center">
  <img src="docs/screenshot-drop.png" width="400" alt="Boş ekran">
  <img src="docs/screenshot-password.png" width="400" alt="Şifre ekranı">
</p>

### Kurulum

#### Seçenek 1 — Yükleyici (.pkg)

1. [Releases](https://github.com/yeneraydemir/RarDrop/releases/latest) sayfasından `Unpackly-x.y.z.pkg` dosyasını indirip
   çift tıklayın.
2. Yükleyici Unpackly'yi doğrudan **Uygulamalar** klasörüne kurar; Launchpad'de ve Spotlight'ta görünür.
   Güncellemek için yeni sürümün `.pkg` dosyasını çalıştırmanız yeterlidir, ayarlarınız korunur.

Sürüm notarize edilmemişse macOS yükleyiciyi ilk açılışta engeller: **Sistem Ayarları → Gizlilik ve Güvenlik →
"Yine de Aç"** deyin. Bu uyarıyı yalnızca Apple Developer hesabıyla imzalanıp notarize edilmiş bir sürüm kaldırır.

#### Seçenek 2 — Tek komutla kurulum

Terminal'e yapıştırın. Son sürümü indirir, sağlamasını doğrular ve Uygulamalar'a kurar:

```bash
curl -fsSL https://raw.githubusercontent.com/yeneraydemir/RarDrop/main/scripts/install.sh | bash
```

#### Seçenek 3 — Kaynaktan derleyin

Gereken: macOS 14+ ve Xcode (veya Xcode Command Line Tools, Swift 6).

```bash
git clone https://github.com/yeneraydemir/RarDrop.git
cd RarDrop
./scripts/build-app.sh --install
```

Bu komut Apple Silicon + Intel için evrensel bir uygulama derler, `/Applications/Unpackly.app` olarak kurar ve
`.rar` dosya türünü macOS'a kaydeder. Kendi bilgisayarınızda derlediğiniz için Gatekeeper uyarısı çıkmaz.

`.rar` dosyalarının her zaman Unpackly ile açılması için: **Unpackly → Ayarlar → Varsayılan Yap** veya Finder'da bir
`.rar` dosyasına sağ tıklayın → Bilgi Al → Birlikte Aç → Unpackly → **Tümünü Değiştir**.

### Kullanım

| İşlem | Nasıl |
| --- | --- |
| Arşiv aç | Pencereye / Dock simgesine sürükleyin, Finder'da çift tıklayın veya ⌘O |
| Çıkar | **Çıkar** düğmesi, Return veya ⌘E |
| Yalnızca seçilenleri çıkar | Tabloda dosya/klasör seçin → **Seçilenleri Çıkar** |
| Hepsini çıkar | ⇧⌘E |
| Bütünlüğü doğrula | ⌘T |
| Finder'da göster | ⌘R |
| Listeden kaldır | ⌘⌫ |
| Ayarlar | ⌘, |

### Mimari

```
Sources/
├── CUnrar/              C++ hedefi: resmi UnRAR 7.3.2 kaynağı (değiştirilmeden) + küçük bir C köprüsü
│   ├── unrar/           RARLAB UnRAR kaynak kodu (license.txt ile birlikte)
│   ├── bridge.cpp       UnRAR DLL API'sini Swift dostu, UTF-8 tabanlı bir C API'sine çevirir
│   └── include/CUnrar.h
├── RarKit/              Swift kütüphanesi (UI'dan bağımsız, test edilebilir)
│   ├── RarArchive.swift     listeleme, çıkarma, test, ilerleme, iptal, şifre, hata eşleme
│   ├── RarVolumes.swift     çok parçalı set algılama, imza (magic bytes) kontrolü
│   └── SmartExtractor.swift geçici klasöre çıkarma + akıllı yerleştirme, üzerine yazmama
└── Unpackly/             SwiftUI uygulaması (Model + Views)
Tests/RarKitTests/       Swift Testing ile 20 test (RAR4, RAR5, şifreli, başlık şifreli, çok parçalı, bozuk arşiv…)
scripts/
├── build-app.sh         evrensel .app derler, imzalar; kurar, zip veya .pkg yükleyici üretir
├── install.sh           son sürümü (ya da yerel derlemeyi) Uygulamalar klasörüne kurar
├── check-install.sh     CI: gerçekten kurup macOS'un uygulamayı tanıdığını doğrular
└── make-icon.swift      uygulama simgesini kodla çizer (.icns)
```

Notlar:
- UnRAR'ın süreç genelinde paylaşılan bir hata durumu olduğundan tüm arşiv işlemleri tek bir seri kuyrukta
  çalışır; arayüz hiçbir zaman donmaz.
- Uygulama, Mac App Store'un zorunlu tuttuğu **App Sandbox** içinde çalışır. Yalnızca açtığınız/sürüklediğiniz
  dosyalara ve izin verdiğiniz klasörlere erişir. **İndirilenler** klasörü için izin gerekmez; başka bir klasörde
  arşivin yanına çıkarmak (veya çok parçalı bir setin diğer parçalarını okumak) için Unpackly o klasöre bir kez izin
  ister ve bunu hatırlar. İzinler Ayarlar → *Klasör erişimi → Sıfırla* ile temizlenebilir.
- `Resources/PrivacyInfo.xcprivacy` gizlilik bildirimi: uygulama hiçbir veri toplamaz, izleme yapmaz, ağa çıkmaz.

### Geliştirme

```bash
swift build          # derle
swift test           # testleri çalıştır
swift run Unpackly    # .app paketlemeden çalıştır (dosya ilişkilendirmesi olmadan)
./scripts/build-app.sh --zip --pkg   # dağıtım için zip ve .pkg yükleyici (build/ içinde)
```

Yeni sürüm yayımlamak için `v1.2.0` gibi bir etiket gönderin; GitHub Actions derler, kurulumu sınar ve dosyaları
Releases sayfasına ekler.

Developer ID sertifikanız varsa: `SIGN_IDENTITY="Developer ID Application: Adınız (TEAMID)" ./scripts/build-app.sh`

### App Store / imzalı dağıtım

Uygulama App Store'a hazır olacak şekilde yapılandırılmıştır (App Sandbox, gizlilik bildirimi, evrensel ikili,
uygulama kategorisi, sürüm bilgileri). Göndermek için bir Apple Developer hesabı gerekir; adımlar
[docs/APP_STORE.md](docs/APP_STORE.md) dosyasında. Kısaca:

```bash
# App Store Connect'e yüklenecek imzalı .pkg
SIGN_IDENTITY="Apple Distribution: Adınız (TEAMID)" \
INSTALLER_IDENTITY="3rd Party Mac Developer Installer: Adınız (TEAMID)" \
PROVISIONING_PROFILE=~/Downloads/Unpackly.provisionprofile TEAM_ID=TEAMID \
./scripts/build-app.sh --appstore

# GitHub için Developer ID ile imzalı + notarize edilmiş zip ve pkg (Gatekeeper uyarısı çıkmaz)
SIGN_IDENTITY="Developer ID Application: Adınız (TEAMID)" \
INSTALLER_IDENTITY="Developer ID Installer: Adınız (TEAMID)" NOTARY_PROFILE=unpackly \
./scripts/build-app.sh --notarize
```

> Ad hakkında: Uygulamanın eski adı *RarDrop* idi. "RAR", Alexander Roshal'ın tescilli markası olduğu için uygulama
> adında kullanılmıyor; "RAR" yalnızca desteklenen dosya biçimini anlatmak için geçiyor.

### Lisans

- Unpackly'un kendi kodu **MIT** lisanslıdır — bkz. [LICENSE](LICENSE).
- `Sources/CUnrar/unrar` klasöründeki UnRAR kaynak kodu © Alexander Roshal'a aittir ve
  [kendi lisansıyla](Sources/CUnrar/unrar/license.txt) dağıtılır: ücretsiz kullanılabilir, ancak RAR (WinRAR)
  uyumlu bir arşivleyici geliştirmek veya RAR sıkıştırma algoritmasını yeniden oluşturmak için kullanılamaz.
  Unpackly yalnızca arşiv **açar**, RAR arşivi oluşturmaz.

---

## 🇬🇧 English

<p align="center">
  <img src="docs/screenshot-en.png" width="820" alt="Unpackly screenshot">
</p>

Unpackly is a small, fast macOS app for opening RAR archives. It is written in SwiftUI, runs natively on Apple
Silicon and Intel, and is built on RARLAB's official **UnRAR** library, so every RAR version (1.5 through 7,
including RAR5) is handled correctly.

### Features

- **Drag & drop** onto the window or Dock icon, or double-click in Finder.
- **All RAR versions:** RAR 1.5–4.x, RAR5 and RAR 7 (large dictionaries).
- **Encrypted archives:** encrypted files and encrypted file names, with an inline password prompt.
- **Multi-volume sets:** `.partN.rar` and old `.rar/.r00` naming. Open any part; Unpackly finds the first one and
  names a missing part if there is one.
- **Browse before extracting:** folder tree with Finder icons, sizes, dates, sorting and search; extract only the selection.
- **Smart placement:** a single item goes straight into place, several items get a folder named after the archive.
  **Nothing is ever overwritten.**
- **Safe extraction:** files go to a hidden staging folder first; cancelled or failed runs leave no trace.
- **Live progress:** percentage, speed, time left, current file, Dock badge, cancel at any time.
- **Integrity test** without extracting (⌘T), **queue** with Extract All (⇧⌘E).
- **Settings:** Finder behaviour, destination (next to archive / ask / fixed folder), folder policy, reveal in Finder,
  sound, move archive to Trash, quit when done, make default app for `.rar`.
- **English and Turkish** UI.

### Install

**Installer:** download `Unpackly-x.y.z.pkg` from [Releases](https://github.com/yeneraydemir/RarDrop/releases/latest)
and double-click it. It installs Unpackly into Applications, where Launchpad and Spotlight find it. If the build is not
notarized, macOS blocks the first launch: choose **System Settings → Privacy & Security → Open Anyway**.

**One command:** downloads the latest release, verifies its checksum and installs it into Applications:

```bash
curl -fsSL https://raw.githubusercontent.com/yeneraydemir/RarDrop/main/scripts/install.sh | bash
```

The app runs in the **App Sandbox** (required by the Mac App Store): it only touches files you open and folders you
allow; Downloads needs no permission. It ships a privacy manifest (no data collected, no tracking, no network).
See [docs/APP_STORE.md](docs/APP_STORE.md) for App Store submission and `./scripts/build-app.sh --notarize` for a
Developer ID signed, notarized download. *Unpackly was formerly called RarDrop; "RAR" is a registered trademark of
Alexander Roshal and is only used to describe the file format.*

**Build from source** (macOS 14+, Xcode / Swift 6):

```bash
git clone https://github.com/yeneraydemir/RarDrop.git
cd RarDrop
./scripts/build-app.sh --install
```

### Development

```bash
swift build && swift test
./scripts/build-app.sh --zip --pkg
```

### License

Unpackly's own code is MIT licensed ([LICENSE](LICENSE)). The bundled UnRAR source in `Sources/CUnrar/unrar` is
© Alexander Roshal and distributed under the [UnRAR license](Sources/CUnrar/unrar/license.txt): free to use, but it
may not be used to develop a RAR (WinRAR) compatible archiver or to re-create the RAR compression algorithm.
Unpackly only extracts archives; it never creates them.

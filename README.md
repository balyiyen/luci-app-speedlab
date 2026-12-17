<p align="center">
  <img src="docs/kapak.jpg" alt="Gece sarayı" width="100%">
</p>

<h1 align="center">SpeedLab</h1>

<p align="center"><i>Gerçekten kullandığın siteler ne kadar hızlı?</i></p>

<p align="center">
  <a href="https://github.com/balyiyen/luci-app-speedlab/actions/workflows/build.yml"><img alt="build" src="https://github.com/balyiyen/luci-app-speedlab/actions/workflows/build.yml/badge.svg"></a>
  <img alt="" src="https://img.shields.io/badge/OpenWrt-LuCI-c9a24a?style=flat-square">
  <img alt="" src="https://img.shields.io/badge/TR%20%2F%20EN-2b2620?style=flat-square">
</p>

<p align="center"><img src="docs/ayrac.svg" alt="" width="360"></p>

<p align="center">🇹🇷 <a href="#türkçe">Türkçe</a> · 🇬🇧 <a href="#english">English</a></p>

**SpeedLab** is a small LuCI app that measures how fast *the sites you actually
use* load, not just a generic speed-test server. It ships three platform tests
(YouTube, Instagram, TikTok), a general line test, and optional support for the
official Ookla CLI if you install it yourself.

A test engine is downloaded **once**, the first time you press its button, and
then stays on the device (`/usr/share/speedlab/engines`). Later runs reuse it;
an update only re-downloads an engine whose checksum changed. Uninstalling the
package deletes every downloaded engine.

### ⬇️ İndir / Download

[![.ipk](https://img.shields.io/badge/Download-.ipk-f0a020?style=for-the-badge)](https://github.com/balyiyen/luci-app-speedlab/releases/latest/download/luci-app-speedlab.ipk)
[![.apk](https://img.shields.io/badge/Download-.apk-27ae60?style=for-the-badge)](https://github.com/balyiyen/luci-app-speedlab/releases/latest/download/luci-app-speedlab.apk)

- **.ipk** — OpenWrt 24.10 and older / 24.10 ve öncesi (`opkg`)
- **.apk** — OpenWrt 25.12 and newer / 25.12 ve sonrası (`apk`)

![SpeedLab overview](docs/speedlab-overview.jpg)

![SpeedLab results](docs/speedlab-result.jpg)

---

## Türkçe

### Ne yapar?

- **YouTube / Instagram / TikTok** testleri: ölçüm doğrudan platformun kendi
  CDN'ine yapılır. Gerçek indirme hızı, TTFB, toplam süre ve yükleme hızı
  raporlanır.
- **Genel hız**: Cloudflare hız uçlarıyla hat testi (25 MB indirme, 5 MB
  yükleme, TCP gecikmesi).
- **Ookla (isteğe bağlı)**: resmî `speedtest` CLI kuruluysa onu kullanır.
  Ookla'nın ikili dosyası lisansı gereği paketle **dağıtılmaz**; test
  çalıştırıldığında CLI yoksa kartta çıkan **Ookla CLI kur** düğmesi resmî
  sunucudan (`install.speedtest.net`) indirip `/usr/bin/speedtest` olarak kurar.
- Sonuçlar tarayıcıda canlı güncellenir; testler arka planda çalışır, sayfayı
  kapatsanız da devam eder.
- Test sürerken kartta yarım daire kadran görünür: ibre ve sayı **o an ölçülen
  gerçek hızı** gösterir (uydurma animasyon yok). Test bitince ibre ölçülen
  indirme hızına oturur, altında indirme / yükleme / gecikme kutuları gelir.
- Arayüz **TR / EN** dillerini destekler, seçim tarayıcıda saklanır.

### Motorlar (bir kez indirilir)

Paket yalnızca arayüzü ve `speedlab` çekirdeğini taşır (~35 KB). Butonlar başta
soluk görünür ve `⤓` işareti taşır. Basınca **yalnızca o testin motoru** (2–5 KB)
indirilir, SHA-256 ile doğrulanır ve `/usr/share/speedlab/engines` içinde kalır.
Sonraki testler aynı dosyayı yeniden indirmeden kullanır.

- Bir motor yalnızca ilk kullanımda (veya güncellemede checksum değiştiyse) iner.
- Kullanılmayan test kodu cihazda durmaz.
- "Motorları temizle" düğmesi indirilen motorları siler; sonraki testte yeniden iner.
- Paket kaldırılınca indirilen tüm motorlar da silinir.
- Motor indirme adresi `uci` ile değiştirilebilir:
  `uci set speedlab.main.engine_base='https://.../main/'`

### Kurulum

1. [Releases](https://github.com/balyiyen/luci-app-speedlab/releases) sayfasından
   sürümünüze uygun dosyayı indirin: `luci-app-speedlab.ipk` (24.10 ve öncesi)
   veya `luci-app-speedlab.apk` (25.12 ve sonrası).
2. Router'a kopyalayıp kurun:

```sh
# OpenWrt 24.10 ve öncesi (opkg)
opkg install /tmp/luci-app-speedlab.ipk

# OpenWrt 25.12 ve sonrası (apk)
apk add --allow-untrusted /tmp/luci-app-speedlab.apk
```

Paket mimariden bağımsızdır (`all`), bu yüzden tek dosya tüm router'larda
çalışır. `curl` bağımlılığı otomatik kurulur. `--allow-untrusted` gerekir
çünkü paket OpenWrt'nin resmî anahtarıyla imzalı değildir.

Alternatif olarak LuCI'de **System → Software → Upload Package** ile de
yükleyebilirsiniz.

Kurulumdan sonra **Services → SpeedLab** menüsünde görünür.

### Kaldırma (iz bırakmadan)

Paket `System → Software` listesinde görünür. Oradaki **Remove** düğmesi ile
uygulamanın altındaki **Paketi kaldır** düğmesi aynı paket yöneticisi komutunu
çağırır; ikisi de aynı sonucu verir ve geride iz kalmaz:

- `/etc/config/speedlab` (ayarlar) silinir — güncellemelerde korunur, kaldırmada
  gider.
- `/etc/speedlab/` (kendi motor tanımlarınız dahil) silinir.
- `/usr/share/speedlab/` (indirilen motorlar ve katalog) silinir.
- Uygulama içinden kurduysanız Ookla CLI (`/usr/bin/speedtest`) de silinir;
  kendiniz kurduysanız dokunulmaz.
- RAM'deki `/tmp/speedlab` klasörü temizlenir, süren test durdurulur.
- LuCI menü önbelleği temizlenir; menü hemen kaybolur.

Yani kaldırdıktan sonra cihaz, paket hiç kurulmamış gibi olur; tekrar
kurulum sıfırdan başlar.

### Güncelleme (tek tık)

Sayfanın altında **Güncellemeyi denetle** düğmesi var. Yeni sürüm yayınlandığında
düğme yeşil **⬆ 1.0.14** biçimine döner; bastığınızda son sürüm GitHub'dan indirilip
cihaza kurulur ve sayfa kendini yeniler.

- Hangi paket yöneticisi varsa (`opkg` / `apk`) ona göre doğru dosya indirilir.
- Sürüm karşılaştırması sayısaldır (`1.0.10` > `1.0.9`).
- Denetim normalde 15 dakika RAM'de tutulur; düğmeye bastığınızda hemen
  yeniden denetlenir, GitHub'ın anonim istek sınırı boşa gitmez.
- Kurulumda ayarlarınız ve indirilmiş motorlarınız korunur; yalnızca checksum'ı
  değişen motor yeniden indirilir.

### Kendi testinizi ekleyin

`/etc/speedlab/engines.d/*.json` dosyalarına kendi tanımlarınızı bırakabilirsiniz:

```json
{
  "base": "https://example.com/speedlab/",
  "engines": [
    {
      "id": "mysite",
      "name": "My Site",
      "group": "platform",
      "color": "#8e44ad",
      "desc": "My own CDN test",
      "path": "engines/mysite.sh",
      "sha256": "<motorun sha256 değeri>",
      "size": 2500
    }
  ]
}
```

Motor sözleşmesi: `KEY=VALUE` satırları basar, en sonda `ok=1` (veya hata için
`ok=0` + `err=mesaj`) yazar. Kullanılan anahtarlar `engines/*.sh` dosyalarında
örneklenmiştir.

### Gizlilik ve kaynak kullanımı

- Ölçümler doğrudan ilgili platformun sunucusuna gider; SpeedLab kendi sunucusuna
  hiçbir veri göndermez.
- İndirmeler `/dev/null`'a yapılır, yükleme gövdesi RAM'de üretilir.
- Motorlar yalnızca sabitlenmiş bir sürüm etiketinden (`v1.0.14`) çekilir ve
  SHA-256 doğrulanmadan çalıştırılmaz.
- TikTok yükleme ucu WAF tarafından kesilebilir; bu durumda arayüz "ölçülemedi"
  gösterir. Bu normaldir.

### Geliştirme

Depo kökü bir OpenWrt feed'i olarak kullanılabilir:

```sh
echo "src-git speedlab https://github.com/balyiyen/luci-app-speedlab.git" >> feeds.conf.default
./scripts/feeds update speedlab && ./scripts/feeds install luci-app-speedlab
make menuconfig   # LuCI → Applications → luci-app-speedlab
```

Motor kataloğunu güncelledikten sonra:

```sh
sh scripts/gen-catalog.sh
sh scripts/check-engines.sh
```

GitHub Actions her push'ta ipk üretir, `v*` etiketinde Releases'e ekler.

### Lisans

MIT — ayrıntılar [LICENSE](LICENSE).

---

## English

### What it does

- **YouTube / Instagram / TikTok** tests measure against each platform's own
  CDN: real download speed, TTFB, total time and upload speed.
- **General** test uses Cloudflare's speed endpoints (25 MB down, 5 MB up, TCP
  latency).
- **Ookla (optional)** uses the official `speedtest` CLI if it is installed.
  The Ookla binary is **not** redistributed because its licence forbids it; if
  the CLI is missing, the card offers an **Install Ookla CLI** button that
  fetches the official build from `install.speedtest.net` into
  `/usr/bin/speedtest`.
- Results update live in the browser; tests run in the background and survive
  page reloads.
- While a test runs, a half-dial shows the speed being measured right now —
  the needle and the number come from the live transfer, no fake animation.
  When the test ends the needle settles on the measured download speed and the
  download / upload / latency boxes appear below it.
- UI supports **TR / EN**, the choice is stored in the browser.

### Engines (downloaded once)

The package only carries the UI and the `speedlab` core (~35 KB). Buttons start
faded with a `⤓` mark. Pressing one downloads **only that test's engine**
(2–5 KB), verifies its SHA-256 and keeps it in `/usr/share/speedlab/engines`.
Later runs reuse the cached copy.

- An engine is downloaded on first use only (or when an update changes its checksum).
- Unused test code never sits on the device.
- “Clear engines” deletes the downloaded engines; the next test downloads them again.
- Uninstalling the package deletes every downloaded engine.
- The engine base URL can be overridden:
  `uci set speedlab.main.engine_base='https://.../main/'`

### Install

1. Grab `luci-app-speedlab.ipk` (24.10 and older) or `luci-app-speedlab.apk`
   (25.12 and newer) from
   [Releases](https://github.com/balyiyen/luci-app-speedlab/releases).
2. Copy it to the router and install:

```sh
# OpenWrt 24.10 and older (opkg)
opkg install /tmp/luci-app-speedlab.ipk

# OpenWrt 25.12 and newer (apk)
apk add --allow-untrusted /tmp/luci-app-speedlab.apk
```

The package is architecture independent (`all`), so one file works on every
router. The `curl` dependency is installed automatically. `--allow-untrusted`
is required because the package is not signed with OpenWrt's official key.

You can also upload it from **System → Software → Upload Package** in LuCI.
After installation it appears under **Services → SpeedLab**.

### Uninstall (no leftovers)

The package shows up in `System → Software`. Its **Remove** button and the
**Uninstall package** button at the bottom of the app run the same package
manager command, so both end the same way with nothing left behind:

- `/etc/config/speedlab` (settings) is deleted — kept across upgrades, gone on
  removal.
- `/etc/speedlab/` (including your own engine drop-ins) is deleted.
- `/usr/share/speedlab/` (downloaded engines and the catalog) is deleted.
- The Ookla CLI (`/usr/bin/speedtest`) is deleted only if the app installed it;
  a copy you installed yourself is left alone.
- The RAM work dir `/tmp/speedlab` is cleared and a running test is stopped.
- The LuCI menu cache is refreshed, so the menu entry disappears immediately.

After removal the device behaves as if the package was never installed; a
fresh install starts from scratch.

### Update (one click)

The footer has a **Check for updates** button. When a newer release exists it
turns into a green **⬆ 1.0.14**; pressing it downloads the right asset for the
package manager in use (`opkg` / `apk`), installs it and reloads the page.

- Version comparison is numeric (`1.0.10` > `1.0.9`).
- The check is cached in RAM for 15 minutes; pressing the button checks again
  immediately, so GitHub's anonymous rate limit is not wasted.
- Your settings and downloaded engines survive the update; only an engine whose
  checksum changed is downloaded again.

### Add your own test

Drop JSON files into `/etc/speedlab/engines.d/`:

```json
{
  "base": "https://example.com/speedlab/",
  "engines": [
    {
      "id": "mysite",
      "name": "My Site",
      "group": "platform",
      "color": "#8e44ad",
      "desc": "My own CDN test",
      "path": "engines/mysite.sh",
      "sha256": "<sha256 of the engine>",
      "size": 2500
    }
  ]
}
```

Engine contract: print `KEY=VALUE` lines and finish with `ok=1` (or `ok=0` plus
`err=message`). See `engines/*.sh` for all supported keys.

### Privacy and resource use

- Measurements go straight to the platform's own servers; SpeedLab never sends
  data to a server of its own.
- Downloads go to `/dev/null`; upload bodies are generated in RAM.
- Engines are fetched from a pinned release tag (`v1.0.14`) and never run without
  a SHA-256 match.
- TikTok's upload endpoint may be cut by its WAF; the UI then shows “not
  measured”. That is expected.

### Development

The repository root works as an OpenWrt feed:

```sh
echo "src-git speedlab https://github.com/balyiyen/luci-app-speedlab.git" >> feeds.conf.default
./scripts/feeds update speedlab && ./scripts/feeds install luci-app-speedlab
make menuconfig   # LuCI → Applications → luci-app-speedlab
```

After touching an engine:

```sh
sh scripts/gen-catalog.sh
sh scripts/check-engines.sh
```

GitHub Actions builds an ipk on every push and attaches it to Releases on `v*`
tags.

### Licence

MIT — see [LICENSE](LICENSE).

<p align="center"><img src="docs/ayrac.svg" alt="" width="360"></p>

<p align="center">
  <b>balyiyen</b> · <a href="https://t.me/yeb_dbm">Telegram</a> · <a href="https://github.com/balyiyen?tab=repositories">More tools</a>
</p>

<p align="center"><sub>Built with vibecoding.</sub></p>

<p align="center"><sub>Cover photo: Topkapı Palace Harem — <a href="https://commons.wikimedia.org/wiki/File:Topkapi_Palace_Harem_Interior_Rococo_Room.jpg">Emirrnk1</a>, <a href="https://creativecommons.org/licenses/by-sa/4.0/">CC BY-SA 4.0</a></sub></p>

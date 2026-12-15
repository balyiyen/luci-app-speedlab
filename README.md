# SpeedLab

ğŸ‡¹ğŸ‡· [TÃ¼rkÃ§e](#tÃ¼rkÃ§e) Â· ğŸ‡¬ğŸ‡§ [English](#english)

[![build](https://github.com/balyiyen/luci-app-speedlab/actions/workflows/build.yml/badge.svg)](https://github.com/balyiyen/luci-app-speedlab/actions/workflows/build.yml)

**SpeedLab** is a small LuCI app that measures how fast *the sites you actually
use* load, not just a generic speed-test server. It ships three platform tests
(YouTube, Instagram, TikTok), a general line test, and optional support for the
official Ookla CLI if you install it yourself.

Test engines are **downloaded on demand into RAM** when you press a button, so
unused tests take no flash space and nothing is written to NAND while testing.

### â¬‡ï¸ Ä°ndir / Download

[![.ipk](https://img.shields.io/badge/Download-.ipk-f0a020?style=for-the-badge)](https://github.com/balyiyen/luci-app-speedlab/releases/latest/download/luci-app-speedlab.ipk)
[![.apk](https://img.shields.io/badge/Download-.apk-27ae60?style=for-the-badge)](https://github.com/balyiyen/luci-app-speedlab/releases/latest/download/luci-app-speedlab.apk)

- **.ipk** â€” OpenWrt 24.10 and older / 24.10 ve Ã¶ncesi (`opkg`)
- **.apk** â€” OpenWrt 25.12 and newer / 25.12 ve sonrasÄ± (`apk`)

![SpeedLab overview](docs/speedlab-overview.jpg)

![SpeedLab results](docs/speedlab-result.jpg)

---

## TÃ¼rkÃ§e

### Ne yapar?

- **YouTube / Instagram / TikTok** testleri: Ã¶lÃ§Ã¼m doÄŸrudan platformun kendi
  CDN'ine yapÄ±lÄ±r. GerÃ§ek indirme hÄ±zÄ±, TTFB, toplam sÃ¼re ve yÃ¼kleme hÄ±zÄ±
  raporlanÄ±r.
- **Genel hÄ±z**: Cloudflare hÄ±z uÃ§larÄ±yla hat testi (25 MB indirme, 5 MB
  yÃ¼kleme, TCP gecikmesi).
- **Ookla (isteÄŸe baÄŸlÄ±)**: resmÃ® `speedtest` CLI kuruluysa onu kullanÄ±r.
  Ookla'nÄ±n ikili dosyasÄ± lisansÄ± gereÄŸi paketle **daÄŸÄ±tÄ±lmaz**.
- SonuÃ§lar tarayÄ±cÄ±da canlÄ± gÃ¼ncellenir; testler arka planda Ã§alÄ±ÅŸÄ±r, sayfayÄ±
  kapatsanÄ±z da devam eder.
- Test sÃ¼rerken kartta yarÄ±m daire kadran gÃ¶rÃ¼nÃ¼r: ibre ve sayÄ± **o an Ã¶lÃ§Ã¼len
  gerÃ§ek hÄ±zÄ±** gÃ¶sterir (uydurma animasyon yok). Test bitince ibre Ã¶lÃ§Ã¼len
  indirme hÄ±zÄ±na oturur, altÄ±nda indirme / yÃ¼kleme / gecikme kutularÄ± gelir.
- ArayÃ¼z **TR / EN** dillerini destekler, seÃ§im tarayÄ±cÄ±da saklanÄ±r.

### On-demand motorlar (NAND dostu)

Paket yalnÄ±zca arayÃ¼zÃ¼ ve `speedlab` Ã§ekirdeÄŸini taÅŸÄ±r (~35 KB). Butonlar baÅŸta
soluk gÃ¶rÃ¼nÃ¼r ve `â¤“` iÅŸareti taÅŸÄ±r. BasÄ±nca **yalnÄ±zca o testin motoru** (2â€“5 KB)
indirilir, SHA-256 ile doÄŸrulanÄ±r ve `/tmp` (RAM) iÃ§inde Ã§alÄ±ÅŸtÄ±rÄ±lÄ±r.

- NAND'a hiÃ§bir ÅŸey yazÄ±lmaz.
- KullanÄ±lmayan test kodu cihazda durmaz.
- "RAM'deki motorlarÄ± temizle" dÃ¼ÄŸmesi her ÅŸeyi siler.
- Motor indirme adresi `uci` ile deÄŸiÅŸtirilebilir:
  `uci set speedlab.main.engine_base='https://.../main/'`

### Kurulum

1. [Releases](https://github.com/balyiyen/luci-app-speedlab/releases) sayfasÄ±ndan
   sÃ¼rÃ¼mÃ¼nÃ¼ze uygun dosyayÄ± indirin: `luci-app-speedlab.ipk` (24.10 ve Ã¶ncesi)
   veya `luci-app-speedlab.apk` (25.12 ve sonrasÄ±).
2. Router'a kopyalayÄ±p kurun:

```sh
# OpenWrt 24.10 ve Ã¶ncesi (opkg)
opkg install /tmp/luci-app-speedlab.ipk

# OpenWrt 25.12 ve sonrasÄ± (apk)
apk add --allow-untrusted /tmp/luci-app-speedlab.apk
```

Paket mimariden baÄŸÄ±msÄ±zdÄ±r (`all`), bu yÃ¼zden tek dosya tÃ¼m router'larda
Ã§alÄ±ÅŸÄ±r. `curl` baÄŸÄ±mlÄ±lÄ±ÄŸÄ± otomatik kurulur. `--allow-untrusted` gerekir
Ã§Ã¼nkÃ¼ paket OpenWrt'nin resmÃ® anahtarÄ±yla imzalÄ± deÄŸildir.

Alternatif olarak LuCI'de **System â†’ Software â†’ Upload Package** ile de
yÃ¼kleyebilirsiniz.

Kurulumdan sonra **Services â†’ SpeedLab** menÃ¼sÃ¼nde gÃ¶rÃ¼nÃ¼r.

### KaldÄ±rma (iz bÄ±rakmadan)

Paket `System â†’ Software` listesinde gÃ¶rÃ¼nÃ¼r. Oradaki **Remove** dÃ¼ÄŸmesi ile
uygulamanÄ±n altÄ±ndaki **Paketi kaldÄ±r** dÃ¼ÄŸmesi aynÄ± paket yÃ¶neticisi komutunu
Ã§aÄŸÄ±rÄ±r; ikisi de aynÄ± sonucu verir ve geride iz kalmaz:

- `/etc/config/speedlab` (ayarlar) silinir â€” gÃ¼ncellemelerde korunur, kaldÄ±rmada
  gider.
- `/etc/speedlab/` (kendi motor tanÄ±mlarÄ±nÄ±z dahil) silinir.
- RAM'deki `/tmp/speedlab` klasÃ¶rÃ¼ temizlenir, sÃ¼ren test durdurulur.
- LuCI menÃ¼ Ã¶nbelleÄŸi temizlenir; menÃ¼ hemen kaybolur.

Yani kaldÄ±rdÄ±ktan sonra cihaz, paket hiÃ§ kurulmamÄ±ÅŸ gibi olur; tekrar
kurulum sÄ±fÄ±rdan baÅŸlar.

### GÃ¼ncelleme (tek tÄ±k)

SayfanÄ±n altÄ±nda **GÃ¼ncellemeyi denetle** dÃ¼ÄŸmesi var. Yeni sÃ¼rÃ¼m yayÄ±nlandÄ±ÄŸÄ±nda
dÃ¼ÄŸme yeÅŸil **â¬† 1.0.7** biÃ§imine dÃ¶ner; bastÄ±ÄŸÄ±nÄ±zda son sÃ¼rÃ¼m GitHub'dan indirilip
cihaza kurulur ve sayfa kendini yeniler.

- Hangi paket yÃ¶neticisi varsa (`opkg` / `apk`) ona gÃ¶re doÄŸru dosya indirilir.
- SÃ¼rÃ¼m karÅŸÄ±laÅŸtÄ±rmasÄ± sayÄ±saldÄ±r (`1.0.10` > `1.0.9`).
- Denetim sonucu 6 saat RAM'de tutulur, GitHub'Ä±n anonim istek sÄ±nÄ±rÄ± boÅŸa gitmez.
- Kurulumda ayarlarÄ±nÄ±z korunur; yalnÄ±zca RAM'deki motor Ã¶nbelleÄŸi yenilenir.

### Kendi testinizi ekleyin

`/etc/speedlab/engines.d/*.json` dosyalarÄ±na kendi tanÄ±mlarÄ±nÄ±zÄ± bÄ±rakabilirsiniz:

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
      "sha256": "<motorun sha256 deÄŸeri>",
      "size": 2500
    }
  ]
}
```

Motor sÃ¶zleÅŸmesi: `KEY=VALUE` satÄ±rlarÄ± basar, en sonda `ok=1` (veya hata iÃ§in
`ok=0` + `err=mesaj`) yazar. KullanÄ±lan anahtarlar `engines/*.sh` dosyalarÄ±nda
Ã¶rneklenmiÅŸtir.

### Gizlilik ve kaynak kullanÄ±mÄ±

- Ã–lÃ§Ã¼mler doÄŸrudan ilgili platformun sunucusuna gider; SpeedLab kendi sunucusuna
  hiÃ§bir veri gÃ¶ndermez.
- Ä°ndirmeler `/dev/null`'a yapÄ±lÄ±r, yÃ¼kleme gÃ¶vdesi RAM'de Ã¼retilir.
- Motorlar yalnÄ±zca sabitlenmiÅŸ bir sÃ¼rÃ¼m etiketinden (`v1.0.8`) Ã§ekilir ve
  SHA-256 doÄŸrulanmadan Ã§alÄ±ÅŸtÄ±rÄ±lmaz.
- TikTok yÃ¼kleme ucu WAF tarafÄ±ndan kesilebilir; bu durumda arayÃ¼z "Ã¶lÃ§Ã¼lemedi"
  gÃ¶sterir. Bu normaldir.

### GeliÅŸtirme

Depo kÃ¶kÃ¼ bir OpenWrt feed'i olarak kullanÄ±labilir:

```sh
echo "src-git speedlab https://github.com/balyiyen/luci-app-speedlab.git" >> feeds.conf.default
./scripts/feeds update speedlab && ./scripts/feeds install luci-app-speedlab
make menuconfig   # LuCI â†’ Applications â†’ luci-app-speedlab
```

Motor kataloÄŸunu gÃ¼ncelledikten sonra:

```sh
sh scripts/gen-catalog.sh
sh scripts/check-engines.sh
```

GitHub Actions her push'ta ipk Ã¼retir, `v*` etiketinde Releases'e ekler.

### Lisans

MIT â€” ayrÄ±ntÄ±lar [LICENSE](LICENSE).

---

## English

### What it does

- **YouTube / Instagram / TikTok** tests measure against each platform's own
  CDN: real download speed, TTFB, total time and upload speed.
- **General** test uses Cloudflare's speed endpoints (25 MB down, 5 MB up, TCP
  latency).
- **Ookla (optional)** uses the official `speedtest` CLI if you installed it.
  The Ookla binary is **not** redistributed because its licence forbids it.
- Results update live in the browser; tests run in the background and survive
  page reloads.
- While a test runs, a half-dial shows the speed being measured right now â€”
  the needle and the number come from the live transfer, no fake animation.
  When the test ends the needle settles on the measured download speed and the
  download / upload / latency boxes appear below it.
- UI supports **TR / EN**, the choice is stored in the browser.

### On-demand engines (flash friendly)

The package only carries the UI and the `speedlab` core (~35 KB). Buttons start
faded with a `â¤“` mark. Pressing one downloads **only that test's engine**
(2â€“5 KB), verifies its SHA-256 and runs it from `/tmp` (RAM).

- Nothing is written to flash.
- Unused test code never sits on the device.
- â€œClear engines from RAMâ€ removes everything.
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

You can also upload it from **System â†’ Software â†’ Upload Package** in LuCI.
After installation it appears under **Services â†’ SpeedLab**.

### Uninstall (no leftovers)

The package shows up in `System â†’ Software`. Its **Remove** button and the
**Uninstall package** button at the bottom of the app run the same package
manager command, so both end the same way with nothing left behind:

- `/etc/config/speedlab` (settings) is deleted â€” kept across upgrades, gone on
  removal.
- `/etc/speedlab/` (including your own engine drop-ins) is deleted.
- The RAM work dir `/tmp/speedlab` is cleared and a running test is stopped.
- The LuCI menu cache is refreshed, so the menu entry disappears immediately.

After removal the device behaves as if the package was never installed; a
fresh install starts from scratch.

### Update (one click)

The footer has a **Check for updates** button. When a newer release exists it
turns into a green **â¬† 1.0.7**; pressing it downloads the right asset for the
package manager in use (`opkg` / `apk`), installs it and reloads the page.

- Version comparison is numeric (`1.0.10` > `1.0.9`).
- The check result is cached in RAM for six hours, so GitHub's anonymous rate
  limit is not wasted.
- Your settings survive the update; only the RAM engine cache is refreshed.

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
- Engines are fetched from a pinned release tag (`v1.0.8`) and never run without
  a SHA-256 match.
- TikTok's upload endpoint may be cut by its WAF; the UI then shows â€œnot
  measuredâ€. That is expected.

### Development

The repository root works as an OpenWrt feed:

```sh
echo "src-git speedlab https://github.com/balyiyen/luci-app-speedlab.git" >> feeds.conf.default
./scripts/feeds update speedlab && ./scripts/feeds install luci-app-speedlab
make menuconfig   # LuCI â†’ Applications â†’ luci-app-speedlab
```

After touching an engine:

```sh
sh scripts/gen-catalog.sh
sh scripts/check-engines.sh
```

GitHub Actions builds an ipk on every push and attaches it to Releases on `v*`
tags.

### Licence

MIT â€” see [LICENSE](LICENSE).

---

ğŸ’¬ [Telegram](https://t.me/yeb_dbm)

> This project was built with vibecoding.

[![Sürüm](https://img.shields.io/badge/version-1.0.3--beta.2-blue)](murmurbox.bash)
[![English](https://img.shields.io/badge/language-English-blue)](README.md)
[![Türkçe](https://img.shields.io/badge/dil-T%C3%BCrk%C3%A7e-red)](README_TR.md)

```mathematica
Authors; murmur Feathea reepNao

888888b.                              .d8888b.  888888b.            8888888b.                   888
888  "88b                            d88P  Y88b 888  "88b           888   Y88b                  888    
888  .88P                                   888 888  .88P           888    888                  888    
8888888K.   .d88b.  888d888 88888b.       .d88P 8888888K.   .d88b.  888   d88P .d88b.   .d88b.  888888 
888  "Y88b d88" 88b 888P"   888 "88b  .od888P"  888  "Y88b d8P  Y8b 8888888P" d88 "88b d88 "88b 888    
888    888 888  888 888     888  888 d88P"      888    888 88888888 888 T88b  888  888 888  888 888    
888   d88P Y88..88P 888     888  888 888"       888   d88P Y8b.     888  T88b Y88..88P Y88..88P Y88b.  
8888888P"   "Y88P"  888     888  888 888888888  8888888P"   "Y8888  888   T88b "Y88P"   "Y88P"   "Y888 
```
<img src="https://github.com/user-attachments/assets/a0c209ab-0592-4053-bcf3-8214b3430205"
    style="width: 100%; object-fit: cover;">
<!-- ![alt text](https://www.born2beroot.com/images/b2r.png "© born2beroot") -->
---

# murmurBOX script paketi

![murmurBOX ana menüsü](assets/menu.png)

## Kurulum / güncelleme

```bash
git clone https://github.com/murmurlab/scripts.git ~/.murmurbox ; bash ~/.murmurbox/murmurbox.bash
```

> [!NOTE]
> Menüyü açmak için `bash ~/.murmurbox/murmurbox.bash` komutunu çalıştırın.

### ~~Alternatif kurulum~~

> [!WARNING]
> Şu anda çalışmıyor; bu kurulum yöntemi ileride geliştirilecek.

~~`curl -sSL https://raw.githubusercontent.com/murmurlab/scripts/master/murmurbox.bash |bash`~~

## Kaldırma

```bash
rm -fr ~/.murmurbox
```

---

## Özellikler

### SSH sunucusu (`ss`)

Linux'ta systemd kullanıcı servisi üzerinden bir SSH sunucusu yapılandırır ve
başlatır; varsayılan port `4444`'tür. OpenSSH sunucusunun kurulu olması gerekir.
Bu modül macOS'ta SSH sunucusu kurulumu yapmaz.

Başka bir bilgisayardan bağlanmak için:

```bash
ssh -p 4444 username@192.168.1.10
```

`username` ve `192.168.1.10` yerine sunucunun çalıştığı bilgisayardaki kullanıcı
adını ve o bilgisayarın IP adresini yazın. Sunucuya SSH portundan erişilebilmelidir.

Örneğin SSH üzerinden bir depoyu klonlamak için:

```text
$ git clone ssh://murmur@k1m10s04.101example.com.tr:4444/home/murmur/sgoinfre/testrepo /tmp/test
Cloning into '/tmp/test'...
(murmur@k1m10s04.101example.com.tr) Password:
client_input_hostkeys: received duplicated ssh-rsa host key
pyenv: cannot rehash: /opt/pyenv/shims isn't writable
remote: Enumerating objects: 434, done.
remote: Counting objects: 100% (434/434), done.
remote: Compressing objects: 100% (181/181), done.
remote: Total 434 (delta 241), reused 431 (delta 240), pack-reused 0
Receiving objects: 100% (434/434), 425.32 KiB | 30.38 MiB/s, done.
Resolving deltas: 100% (241/241), done.
```

Kaynak depo, bare veya normal bir Git deposu olabilir.

### Yerel Git deposu (`vg`)

Git remote olarak kullanılmak üzere `~/.vogsphere` konumunda boş bir bare Git
deposu oluşturur. Sunucu bilgisayarda `vg` seçeneğini çalıştırın; ardından Linux'ta
`ss` ile SSH sunucusunu başlatın. Başka bir bilgisayardan depoyu klonlamak için:

```bash
GIT_SSH_COMMAND='ssh -p 4444' git clone username@192.168.1.10:.vogsphere project
```

Yukarıdaki SSH örneğindeki gibi sunucu bilgisayarın kullanıcı adını ve IP adresini
kullanın. Depo, yerel `project` klasörüne klonlanır. Başlangıçta boştur; bir çalışma
kopyasından commit'ler bu depoya push edilebilir.

### Ev dizini yedekleme (`b`)

Ana menüde `b` seçeneğiyle yedek oluşturabilir, yedeğe nelerin ekleneceğini
önizleyebilir veya mevcut bir arşivi doğrulayabilirsiniz. Yedeklemeden önce kaynak,
hedef, hariç tutulacaklar ve sıkıştırma yöntemini seçin.

### YENİ! web ftp explorer (canary) (`w`)

Web üzerinden açılan bir FTP sunucusuna benzer LAN/WAN dosya yöneticisi.
![alt text](assets/wfm.png "ss")

### dynamic goinfre

> [!CAUTION]
> Kullanımdan kaldırıldı; bu özellik artık bakımlanmıyor.

### büyük dosya bulucu (`f`)

  > Verilen dizindeki, belirtilen boyuttan büyük dizinleri belirtilen derinliğe kadar listeler.

  ![alt text](assets/bigsmoke.jpeg "© born2beroot")

### Mac depolama temizleyici (`c`)

  Program/komut şunları siler:
- Çöp kutusunun içeriği.
- Library ve ev dizinlerindeki 42 önbellekleri.
- Chrome önbellekleri.
- VS Code önbellekleri ve çalışma alanı önbelleği.
- Slack ve Discord gibi sosyal medya uygulamalarının önbellekleri.
- Chrome ve Chromium gibi tarayıcıların profil dizinlerindeki FileSystems verileri.

https://github.com/ombhd/Cleaner_42

### 42 diskini kurtarma (diski bağlama) (`i`)

> [!NOTE]
> Eski (legacy) bir özelliktir ve yalnızca macOS'ta kullanılabilir. 42 ev dizini disklerinde görülen `Failed to find an iSCSI volume with the right name` oturum açma hatası için hazırlanmıştır.

### sleepwipe (`s`)

sleepwipe, sistemin uykuya geçmesini engelleyen bir caffeinate alternatifidir.

> [!NOTE]
> Aşağıdaki komut, tanıtım amacıyla verilen bir kullanım örneğidir.

```bash
sleepwipe -t 60
```

[Kaynak kodu](https://github.com/fleizean/sleepwipe)

### matrix (`m`)
  >
  >sleepwipe ile bit matrisi görünümünü başlatır.

  ```text
  $>
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010
  0101010101010101001010101010101010...

  ```

### Murminette

42 projeleri için Murminette test aracını çalıştırır; başlatmadan önce yerel
dosyalarını kurar veya günceller. Örneğin bir libft projesini test etmek için:

```bash
bash ~/.murmurbox/murmurbox.bash murminette libft /path/to/libft
```

`/path/to/libft` yerine proje dizininizi yazın. Menüdeki `5` → `f` seçeneği ayrıca
Docker üzerinden çalışan bir `murminette` komutu tanımlar; bu seçenek Docker
gerektirir.

[Proje deposu](https://github.com/murmurlab/murminette)

### brew kurulumu (`1`)

> [!NOTE]
> Homebrew paket yöneticisi için eski (legacy) kurulum aracıdır.

### valgrind kurulumu (`v`)

> [!NOTE]
> Valgrind'i Homebrew üzerinden kuran eski (legacy) kurulum aracıdır.

Valgrind, bellek hatalarını ve performans sorunlarını tespit etmek için kullanılan açık kaynaklı bir araçtır.

### Apple Clang için libstdc++ kurulumu

> [!NOTE]
> Yalnızca macOS için hazırlanmış eski (legacy) bir betiktir.

[Kurulum betiği](modules/apple_clang12_gnulibstdcxx_abi_installer.bash), verilen
GCC ZIP arşivini açar ve Apple Clang ile libstdc++ kullanmak için kütüphane yollarını
ve derleme/bağlama bayraklarını `~/.bash_profile` dosyasına ekler. Ana menüden
bağımsız çalıştırılır.

### gnirehtet kurulumu (`7`)

> [!WARNING]
> Kendi sorumluluğunuzda kullanın. Cihazınızda ve ağ ayarlarınızda yapılan değişikliklerden siz sorumlusunuz.

  Usb debug açık olması gerekiyor
  Bridge'e vpn olarak bağlanılıyor vpn konfigürasyonlarını apk direkt yapıyor (sadece vpn için degil serverdaki adb ile androiddeki adb nin haberleşmesi için gerekli adb forward, reverse komutlarını çalıştırması için)

  Detaylı kullanım yazmak istemiyorum çünkü program aşağıdaki repoda anlatılmış

  İlk kurulumda scriptteki en son satırda programı çalıştırıyor tekrar çalıştırmak istediğinizde en son satırı çalıştırmanız yeterli

  Kablosuz olarak da usb debug yapılabiliyor bu yüzden kablosuz olarak da aynı şeyler geçerli

  tek adb servera birden fazla cihaz eklenebiliyor manuel belirtmek isterseniz gnirehtet [ip:port | serialid]

  bu sadece setup scriptidir
  gnirehtetin java versiyonu icin brewsiz java kurup calistirir

  gnirehtetin rust versiyonu 650mb civari oldugu icin indirmesi haric 30dk suruyor brew reposunda mevcuttur
  brewli javada derlemesi uzun suruyodu oyuzden derlenmis source java 8u331 indirip hizli sekilde kuruluyor

  scriptin indirdigi dosyalar adbtools java ve kaynagi assagidaki link olan programimiz

  https://github.com/Genymobile/gnirehtet

---

© [born2beroot](https://www.born2beroot.com/) · [GitHub](https://github.com/Born2beRoot) · [LinkedIn](https://www.linkedin.com/company/born2beroot/) · [admin@born2beroot.com](mailto:admin@born2beroot.com)

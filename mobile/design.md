# Roomly tasarım sistemi

Kaynak karar: [spec 0003](../docs/specs/0003-design-system.md). Bu dosya ekranları yazarken başvurduğun kısa rehber.

## İlke

Material 3, ek paket yok. Marka dili: açık yeşil zemin, koyu yeşil mürekkep, lime ana düğme, hap (stadyum) biçimli alan ve düğmeler. Ekranın görünümünü tema verir; sen yalnızca doğru bileşeni ve doğru token'ı seçersin.

## Renk

| Token (`AppColors`) | Değer | Tema rolü | Kullanım |
|---|---|---|---|
| `ink` (= `seed`) | `#1F2E23` | açıkta `primary`, `onSurface`, `onPrimaryContainer` | yazı, ikon, odak kenarlığı, logo |
| `background` | `#F6F8F3` | açıkta `surface`, scaffold zemini | ekran zemini |
| `lime` | `#A7F432` | `primaryContainer` | ana eylem düğmesi (`PrimaryButton`) dolgusu |
| `limeAccent` | `#93E81E` | yok | yalnızca marka alt başlığı; zeminde kontrastı düşük, gövde metni için kullanma |
| `fieldFill` | `#F8FAF6` | açıkta alan dolgusu | form alanı |
| `fieldBorder` | `#9E9E9E` | açıkta `outline` | alan ve düğme kenarlığı |
| `inkDeep` | `#141C16` | yok | koyu özet kartı (`HeroCard`) zemini, koyu rozet |
| `inkRaised` | `#243328` | yok | koyu kart üstündeki mini metrik ve etiket zemini |
| `onInkMuted` | `#E4EBDF` %70 | yok | koyu kart üstünde soluk yazı |
| `card` / `cardBorder` | `#FFFFFF` / `#E2E8DF` | `cardTheme` | beyaz kart ve ince kenarlığı |
| `muted` | `#5B665E` | yok | açık zeminde ikincil yazı ve ok ikonları |
| `limeSoft` | `#EAFBD0` | yok | yumuşak ikon rozeti, boş durum halkası |

- Palet `ColorScheme.fromSeed(seedColor: AppColors.seed)` ile türetilir, yukarıdaki roller üstüne yazılır. Koyu tema aynı seed'den türer, yalnızca `primaryContainer` lime kalır; uygulama sistem temasını izler.
- Renkleri her zaman `Theme.of(context).colorScheme` üzerinden oku: `primary`, `onPrimary`, `primaryContainer`, `surface`, `onSurface`, `outline`, `error` vb.
- Ekran kodunda `Color(0x...)` ya da `Colors.<renk>` yazma.

## Yazı

- Roboto (Android sistemi, Türkçe karakterler tam). Material 3 tip ölçeği değişmez.
- Ekran başlığı `headlineSmall`, kart ve bölüm başlığı `titleMedium`, gövde `bodyLarge` / `bodyMedium`, yardımcı metin `bodySmall`.
- `TextStyle(fontSize: ...)` yazma; `textTheme.x?.copyWith(color: ...)` ile yalnızca rengi değiştir.

## Boşluk ve köşe

| Token | Değer | Ne zaman |
|---|---|---|
| `AppSpacing.xs` | 4 | ikon ile metin arası |
| `AppSpacing.sm` | 8 | sıkı öğeler |
| `AppSpacing.md` | 12 | liste öğeleri arası |
| `AppSpacing.lg` | 16 | form alanları arası, kart iç boşluğu |
| `AppSpacing.xl` | 24 | bölümler arası |
| `AppSpacing.xxl` | 32 | ekran üstü büyük boşluk |
| `AppSpacing.screen` | 16 | ekran kenar boşluğu |
| `AppRadius.sm / md / lg` | 8 / 12 / 16 | çip / küçük öğe / kart |
| `AppRadius.pill` | 28 | hap biçimli form alanı (düğmeler `StadiumBorder`) |
| `AppSizes.minTouch` | 48 | en küçük dokunma hedefi |
| `AppSizes.control` | 54 | düğme ve form alanı yüksekliği |

## Bileşenler (`lib/core/widgets/`)

| Bileşen | Kullanım |
|---|---|
| `AppTextField` | Her form alanı, hap biçimli. `obscure: true` şifre alanı, göster / gizle düğmesiyle. `prefixIcon` soldaki ikon, `floatingLabel: false` etiketi yer tutucu gibi içte tutar. `autofillHints` ver. |
| `PrimaryButton` | Ekranın ana eylemi, tam genişlik, lime dolgulu hap. Etiket büyük harf ("GİRİŞ YAP"). İstek sürerken `isLoading: true`. |
| `SecondaryButton` | İkincil eylem, tam genişlik, kenarlıklı hap. |
| `RoomlyLogo` | CustomPaint bina logosu; `size`, isteğe bağlı `color` (varsayılan `onSurface`). |
| `BrandHeader` | Logo + "ROOMLY" + lime alt başlık. |
| `BrandFormScaffold` | Marka başlıklı, kaydırılabilir, duyarlı form ekranı (giriş, kayıt); alanlar en fazla 520 dp. |
| `LoadingView` | Veri yüklenirken tüm alanı kaplayan gösterge. |
| `ErrorView` | Yükleme hatası; `onRetry` ile "Tekrar dene". |
| `EmptyView` | Liste boşken ikon, başlık, açıklama, isteğe bağlı eylem. |
| `showAppSnackBar` | Kısa geri bildirim; hata için `isError: true`. |
| `UnderDevelopmentScreen` | Henüz yapılmamış modül: başlık, UC kodu, sorumlu. |
| `RoomlyPressable` | Basınca 0.97'ye esneyen dokunma yüzeyi; `onTap` verilirse dalga efekti ve `HapticFeedback.lightImpact()`. Düğmeleri sarmak için `onTap`'sız kullanılır. |
| `HeroCard` | Koyu (`inkDeep`) özet kartı, hafif lime ışıma; içindeki yazı varsayılan beyaz. Ekranın üstündeki tek özet için. |
| `SurfaceCard` | Beyaz, ince kenarlıklı, çok hafif gölgeli kart; `onTap` ile basılabilir. |
| `IconBadge` | Yuvarlatılmış kare ikon rozeti: `soft`, `dark`, `lime` tonları. |
| `Pill` | Küçük etiket (rol, tür); `onDark` koyu kart üstü, `accent` lime vurgu. |
| `AvatarStack` | Üst üste baş harf avatarları (koyu / lime sırayla). |
| `HeroMetric` | Koyu kart üstünde mini metrik (soluk etiket + değer). |
| `SectionLabel` | Kalın bölüm başlığı, isteğe bağlı sağ eylem. |
| `MoneyText` | Kuruş tutarını büyük lira + küçük kuruş olarak yazar. |
| `ScreenIntro` | Form ekranı üstü: koyu rozet, başlık, açıklama. |
| `FadeSlideIn` | Açılışta süzülerek belirme; `index` ile sıralı gecikme. Kaydırılarak sonradan kurulan öğeler animasyonsuz gelir. |
| `AnimatedCount` / `ProgressRing` | Sayıların ve halkanın 0'dan değerine dolması. |
| `EmptyIllustration` | Boş durum rozeti; `EmptyView` bunu ve isteğe bağlı `tip` kartını çizer. |

### Hareket (`AppMotion`)

180–280 ms, `Curves.easeOutCubic`: basma `press` 180 ms, giriş `enter` 280 ms, sayaç `count` 650 ms, basılı ölçek `pressedScale` 0.97. Sistem "animasyonları kapat" ayarı açıksa giriş ve basma animasyonları atlanır. Sekme değişiminde kısa fade/slide (`DashboardShell`).

### Koyu kart istisnası

`HeroCard` içinde tema rolleri koyu zemine uymadığı için yazı rengi `Colors.white` / `AppColors.onInkMuted` / `AppColors.lime` ile, özet rakamları özel boyutla yazılır. Bu istisna yalnızca koyu kartlar ve `MoneyText` içindir.

## Kurallar

- Metinler sabit Türkçe, l10n yok. Hata mesajları kullanıcının anlayacağı dilde ("Sunucuya ulaşılamadı, bağlantını kontrol et.").
- Dokunma hedefi en az 48 dp (tema düğmeleri zaten öyle). İkon düğmelerine `tooltip` ver (ekran okuyucu etiketi olur).
- Form düzeni: dikey, alanlar arası `AppSpacing.lg`, en altta `PrimaryButton`. Klavye açılınca içerik kaydırılabilir olsun (`SingleChildScrollView`).
- Her asenkron ekran üç durumu gösterir: yükleniyor (`LoadingView`), hata (`ErrorView`), veri (boşsa `EmptyView`).
- Gezinme: dashboard'da M3 `NavigationBar` (dashboard spec'i).
- Yeni ortak bileşen gerekiyorsa `lib/core/widgets/`'a ekle (ortak klasör, ekip onayı) ve bu tabloya yaz.

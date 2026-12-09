# 0009. Borç görüntüleme ve hesaplaşma (UC5)

**Date**: 2026-12-09
**Status**: In Progress — modül, testler ve entegrasyon dosyaları yazıldı; `dotnet build`,
`dotnet test`, `flutter analyze` ve `flutter test` henüz bu makinede çalıştırılamadı
(bkz. [Entegrasyon durumu](#entegrasyon-durumu))

## Summary

Aynı yaşam alanındaki üyeler aralarındaki borçları tek bir listede görür ve kapatır: borç kaydı açılır
(kim kime, ne kadar, ne için), borçlu "ödedim" diyerek hesaplaşma başlatır, alacaklı onaylar ya da
reddeder. Ekran ayrıca kişi başına net bakiyeyi gösterir ("Ece sana 150 ₺ borçlu", "Ali'ye 50 ₺ borcun
var"). Liste yalnızca o alanın üyelerine açıktır; üye olmayan için alan yokmuş gibi davranılır
(404 `SPACE_NOT_FOUND`, SEC-03 ile aynı). Kapanmış borç değişmez: silinemez, yeniden açılmaz.

## Context

Scope Deferred listesi: "Borç görüntüleme ve hesaplaşma (UC5): Mehmet". Spec 0002 grup ve üyelik
tablolarını, spec 0005 modül kaydını (`/debts`, `debtsModule`), spec 0007 de alan üyeliğini modül
dışından okuma kalıbını (`ISpaceRepository.GetRoleAsync`) kurdu.

UC4 (gider ekleme ve bölüşme, Eda) henüz yok. UC5 onu beklemek yerine kendi borç kayıtlarını tutar:
üyeler borcu elle açar ("Ortak market alışverişi", "Taksi"). UC4 geldiğinde gider bölüşmesi aynı
tabloya satır yazabilir; bu yüzden `debts` tablosunda borcu açan kişi (`created_by_user_id`) borçlu ve
alacaklıdan ayrı tutulur. UC5 için daha önce gereksinim kimliği yoktu; bu spec `DEBT-01`–`DEBT-10`
kimliklerini tanımlar.

## Requirements

**User stories**:
- Ev arkadaşı olarak kime ne kadar borçlu olduğumu ve kimin bana borcu olduğunu tek ekranda net
  olarak görmek istiyorum.
- Borcunu ödeyen kişi olarak ödediğimi işaretlemek, karşı tarafın onayıyla borcun kapanmasını
  istiyorum.
- Alacaklı olarak ödemeyi onaylamak, yanlışsa reddedip borcu açık bırakmak istiyorum.
- Yönetici olarak yanlış açılmış bir borç kaydını silebilmek istiyorum.

**Acceptance criteria**:
- **DEBT-01** (AC-1): `GET /api/groups/{groupId}/debts` üyeye tek yanıtta üç şeyi döner:
  `members` (istek sahibi dışındaki üyeler, ada göre sıralı), `balances` (istek sahibinin kişi başına
  net bakiyesi, yalnızca sıfırdan farklı olanlar, nete göre azalan) ve `debts` (alanın bütün borçları:
  önce kapanmamışlar yeniden eskiye, sonra kapanmışlar kapanma zamanına göre yeniden eskiye). Her
  borçta `id`, `amount`, `description`, `status`, `debtor`, `creditor`, `createdBy`, `createdAt`,
  `settlementRequestedAt`, `settledAt` ve istek sahibine göre hesaplanan `canRequestSettlement`,
  `canConfirm`, `canReject`, `canDelete` bulunur.
- **DEBT-02** (AC-2): `POST /api/groups/{groupId}/debts`
  `{ debtorUserId, creditorUserId, amount, description }` 201 ve borcu döner. `createdBy` istek
  sahibi, `createdAt` `IClock.UtcNow`, durum `Open`. İstek sahibi borçlu ya da alacaklı değilse 403
  `DEBT_FORBIDDEN`; taraflardan biri alanın üyesi değilse 400 `DEBT_PARTY_NOT_MEMBER`.
- **DEBT-03** (AC-3): Doğrulama: `amount` 0,01 ile 999999,99 arası ve en fazla iki ondalık;
  `description` kırpılmış hâliyle 1–100 karakter; `debtorUserId` ve `creditorUserId` boş olamaz ve
  birbirinden farklı olmalı. Aksi 400 `VALIDATION_FAILED` ve alan hataları.
- **DEBT-04** (AC-4): `POST .../debts/{debtId}/settle-request` borcu `PendingConfirmation` yapar
  (`settlementRequestedAt` = `IClock.UtcNow`), 200 ve borcu döner. Yalnızca borçlu çağırabilir
  (diğerlerine 403 `DEBT_FORBIDDEN`); zaten beklemedeyse ilk zaman korunur (idempotent); kapanmış
  borçta 409 `DEBT_ALREADY_SETTLED`.
- **DEBT-05** (AC-5): `POST .../debts/{debtId}/confirm` borcu `Settled` yapar (`settledAt` =
  `IClock.UtcNow`), 200 ve borcu döner. Yalnızca alacaklı çağırabilir; `Open` durumundan da
  onaylanabilir (elden ödeme); zaten kapanmışsa ilk `settledAt` korunur (idempotent). Yarışan iki
  istekte tek kapanış zamanı yazılır.
- **DEBT-06** (AC-6): `POST .../debts/{debtId}/reject` hesaplaşma talebini geri alır
  (`settlementRequestedAt` = null), borç `Open` olur, 200 ve borcu döner. Yalnızca alacaklı
  çağırabilir; durum `Open` ise 409 `DEBT_NOT_PENDING`, kapanmışsa 409 `DEBT_ALREADY_SETTLED`.
- **DEBT-07** (AC-7): `DELETE .../debts/{debtId}` yalnızca borcu açan kişi ya da yönetici için 204;
  diğer üyelere 403 `DEBT_FORBIDDEN`. Kapanmış borç silinemez: 409 `DEBT_ALREADY_SETTLED`.
- **DEBT-08** (AC-8): Net bakiye yalnızca kapanmamış borçlardan hesaplanır: istek sahibinin alacaklı
  olduğu borçlar artı, borçlu olduğu borçlar eksi yazılır; aynı kişiyle olan borçlar tek satırda
  netleşir ve net sıfırsa satır gösterilmez. Netleşme kişi bazlıdır: farklı kişilerle olan alacak ve
  borç birbirini mahsup etmez, özet bunları ayrı toplar olarak gösterir ("Sana borçlu", "Senin
  borcun"); ikisi de sıfırsa "Hesabın temiz". Kuralın tamamı saf bir sınıfta (`DebtRules`), kuruşta
  yuvarlama yok (`decimal`).
- **DEBT-09** (AC-9, SEC-03): Alanın üyesi olmayan (ayrılmış, hiç katılmamış ya da alan kapatılmış)
  her istek 404 `SPACE_NOT_FOUND`; başka alana ait ya da olmayan borç 404 `DEBT_NOT_FOUND`. Oturumsuz
  istek 401. Hata gövdesinde `code` bulunur.
- **DEBT-10** (AC-10): Mobil `/debts` ekranı net durumu bir özet kartında, kişi başına bakiyeleri
  satırlarda, borçları "Açık borçlar" ve "Kapanmış" bölümlerinde gösterir. Özet kartı liste boşken de
  görünür; boş listede ayrıca "Borç yok" mesajı ve "Borç ekle" düğmesi durur. Her satırda açıklama,
  tutar, yön ("Ece → sen") ve durum etiketi vardır; eylem düğmeleri yalnızca yetkisi olana görünür
  ("Ödedim", "Onayla", "Reddet", sil). "Borç ekle" düğmesi yön, kişi, tutar ve açıklama soran bir alt
  sayfa açar. Tutar alanı Türkçe yazımı okur: son ayıraçtan sonra 1–2 basamak varsa ondalık
  (`150,50`, `150.50` → 150,50), tam 3 basamak varsa binlik (`1.250` → 1250, `999.999,99` →
  999999,99); belirsiz girdi (`1.2.3`, `0,005`, `12,3456`) yanlış tutara dönüşmez, reddedilir.
  Yükleniyor, hata (tekrar dene) ve boş liste durumları vardır. `USE_MOCK=true` iken liste bellekte
  çalışır.

## Decision

Ayrı `debts` tablosu, modül `Features/Debts/` altında. Borcun durumu ayrı bir sütun değil, iki zaman
damgasından türetilir (`settlement_requested_at`, `settled_at`): böylece "kim ne zaman kapattı"
bilgisi kaybolmaz ve durum geçişleri tek koşullu `UPDATE` ile yarışa dayanıklı yazılır
(`UPDATE ... WHERE settled_at IS NULL`). Kilit ve transaction gerekmez.

Bakiye saklanmaz, her istekte borçlardan hesaplanır: alanda en çok 20 üye ve az sayıda borç olduğu
için (BND-02) bu yeterli, ayrıca tutarsız özet durumu hiç oluşmaz.

## Feature design

### Veri

`debts`:

| Sütun | Tür | Not |
|---|---|---|
| `id` | uuid PK | uygulama üretir |
| `group_id` | uuid FK → `groups` | `Restrict` |
| `debtor_user_id` | uuid FK → `asp_net_users` | ödeyecek olan, `Restrict` |
| `creditor_user_id` | uuid FK → `asp_net_users` | alacaklı, `Restrict` |
| `amount` | numeric(10,2) | > 0 |
| `description` | varchar(100) | zorunlu |
| `created_by_user_id` | uuid FK → `asp_net_users` | borcu açan, `Restrict` |
| `created_at` | timestamptz | |
| `settlement_requested_at` | timestamptz | null olabilir |
| `settled_at` | timestamptz | null olabilir |

Kısıt ve index adları `DebtsDbNames`'te: `ck_debts_amount_positive` (`amount > 0`),
`ck_debts_parties_differ` (`debtor_user_id <> creditor_user_id`),
`ix_debts_group_id_created_at`.

Durum (`DebtStatus`) türetilir: `settled_at` dolu → `Settled`, `settlement_requested_at` dolu →
`PendingConfirmation`, ikisi de boş → `Open`.

### API

Tümü `api/groups/{groupId}/debts` altında, `[Authorize]`:

| Uç | Başarı | Hatalar |
|---|---|---|
| `GET` | 200 `DebtOverview` | 404 `SPACE_NOT_FOUND` |
| `POST` | 201 `Debt` | 400 `VALIDATION_FAILED`, 400 `DEBT_PARTY_NOT_MEMBER`, 403 `DEBT_FORBIDDEN`, 404 `SPACE_NOT_FOUND` |
| `POST /{debtId}/settle-request` | 200 `Debt` | 403 `DEBT_FORBIDDEN`, 404 `SPACE_NOT_FOUND` / `DEBT_NOT_FOUND`, 409 `DEBT_ALREADY_SETTLED` |
| `POST /{debtId}/confirm` | 200 `Debt` | 403 `DEBT_FORBIDDEN`, 404 `SPACE_NOT_FOUND` / `DEBT_NOT_FOUND` |
| `POST /{debtId}/reject` | 200 `Debt` | 403 `DEBT_FORBIDDEN`, 404 `SPACE_NOT_FOUND` / `DEBT_NOT_FOUND`, 409 `DEBT_NOT_PENDING` / `DEBT_ALREADY_SETTLED` |
| `DELETE /{debtId}` | 204 | 403 `DEBT_FORBIDDEN`, 404 `SPACE_NOT_FOUND` / `DEBT_NOT_FOUND`, 409 `DEBT_ALREADY_SETTLED` |

Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` → `DEBT_NOT_FOUND` → `DEBT_FORBIDDEN` →
`DEBT_ALREADY_SETTLED` / `DEBT_NOT_PENDING`.

```json
{
  "members": [{ "id": "a1…", "displayName": "Ece Yılmaz" }],
  "balances": [{ "user": { "id": "a1…", "displayName": "Ece Yılmaz" }, "net": 150.00 }],
  "debts": [
    {
      "id": "6f1c…",
      "amount": 150.00,
      "description": "Ortak market alışverişi",
      "status": "PendingConfirmation",
      "debtor": { "id": "a1…", "displayName": "Ece Yılmaz" },
      "creditor": { "id": "b2…", "displayName": "Mehmet" },
      "createdBy": { "id": "b2…", "displayName": "Mehmet" },
      "createdAt": "2026-12-09T10:00:00+00:00",
      "settlementRequestedAt": "2026-12-09T12:00:00+00:00",
      "settledAt": null,
      "canRequestSettlement": false,
      "canConfirm": true,
      "canReject": true,
      "canDelete": true
    }
  ]
}
```

`balances[].net` istek sahibine göredir: artı değer "bu kişi sana borçlu", eksi değer "bu kişiye
borcun var".

### Mobil

`lib/features/debts/`: `data/debt_models.dart` (modeller, doğrulama, sıralama),
`data/debts_repository.dart` (arayüz + `RemoteDebtsRepository` + provider),
`data/mock_debts_repository.dart`, `application/debts_controller.dart` (`AsyncNotifier`, grup
kimliğiyle `family`), `presentation/debts_screen.dart`, `presentation/debt_tile.dart`,
`presentation/debt_summary_card.dart`, `presentation/add_debt_sheet.dart`. Modül
`debts_module.dart`'ta `screenBuilder` ile bağlanır; router ve `lib/core/` değişmez.

## Entegrasyon durumu

Spec numarası: taslak 0008 olarak yazıldı, ancak `main`'e önce UC9 (`0008-rule-voting.md`) girdiği için
0009'a alındı; kod ve testlerdeki "spec 0009" referansları buna göre güncellendi.

Ortak dosyalarda yapılanlar (ekip onayı gerektirir):

| Dosya | Değişiklik |
|---|---|
| `backend/src/Roomly.Api/Program.cs` | `using Roomly.Api.Features.Debts;` ve `builder.Services.AddRoomlyDebts();` |
| `Infrastructure/Persistence/Migrations/20261209190000_AddDebts.cs` (+ `.Designer.cs`) | `debts` tablosu, iki check kısıtı, üç FK index'i ve `ix_debts_group_id_created_at`. **Elle yazıldı** (bu makinede .NET SDK yok); en güncel `main` üzerinde `dotnet ef migrations add AddDebts` ile yeniden üretilmesi güvenli yoldur |
| `Infrastructure/Persistence/Migrations/AppDbContextModelSnapshot.cs` | `Debt` entity'si model ve ilişki bölümlerine eklendi, mevcut girdilere dokunulmadı |
| `tests/.../DataModel/SchemaTests.cs` | DM01 beklenen tablolarına `debts`; DM14 sabit kaynaklarına `DebtsDbNames`, beklenen sayı 16 → 19 |
| `mobile/test/core/module_registry_test.dart` | DASH-6 gerçek modül listesine `UC5` (artık placeholder değil) |

Bekleyen doğrulamalar: `dotnet format --verify-no-changes`, `dotnet build`, `dotnet test`,
`flutter analyze`, `flutter test`.

## Consequences

- Yeni migration (`AddDebts`) ve `Program.cs`'teki tek satırlık kayıt ortak dosyalara dokunur: ekip
  onayı gerekir.
- `SchemaTests.Migrate_OnEmptyDatabase_CreatesExpectedSchema_DM01` beklenen tablolara `debts`
  eklenir; `DM14` borç kısıt adlarını da doğrular.
- Hesap silme (scope #12) kullanıcı satırını silmediği için `Restrict` FK'ler sorun çıkarmaz; silinen
  üyenin borçları anonimleştirilmiş adla görünmeye devam eder, finansal geçmiş korunur (TRG-02).
- Alandan ayrılan üyenin borçları silinmez; ayrılan kişi listeyi göremez ama kalanlar borcu görür.

## Follow-up

- UC4 (gider bölüşme) gider kaydından otomatik borç satırı yazabilir; `created_by_user_id` ve
  `description` bunun için hazır.
- Çoklu borcun tek işlemde netleştirilmesi ("ikimiz arasında hesap kapandı").
- Para birimi şimdilik sabit ₺; çoklu kur kapsam dışı.

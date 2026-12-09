# 0009. Kira, aidat ve fatura yönetimi (UC6)

**Date**: 2026-12-09
**Status**: In Progress

## Summary

Yönetici, alanın tekrarlayan ödemelerini tanımlar: evde kira ve faturalar (elektrik, su, doğalgaz, internet, diğer), yurtta aidat. Sistem her ay her tanım için bir dönem kaydı açar ve dönemi o anki üyelere paylaştırır. Herkes kendi payını ev sahibine, kuruma ya da yurda kendisi öder ve uygulamada "ödedim" olarak işaretler; yönetici başkası adına da işaretleyebilir. Son ödeme gününü geçen ödenmemiş paylar "Gecikti" görünür. UC6 bir borç ilişkisi oluşturmaz, bu yüzden UC4 gider kaydı ve UC5 borç hesabıyla bağlantısı yoktur.

## Context

Görev dağılımı: UC6 "Kira, aidat ve fatura yönetimi", sahibi Yusuf, aktörler Yönetici, Üye ve Sistem; yapı tipi "Ev: kira + fatura; Yurt: aidat"; gereksinim FR-06; öncelik Ek. Spec 0002 grup ve üyelik tablolarını, spec 0005 modül kaydını (`/more/bills`, `billsModule`) kurdu. Üyelik ve rol `ISpaceRepository.GetAsync` ile okunur (alan türü dahil). UC8'in (spec 0007) modül kalıbı izlenir.

Kararlar (Yusuf ile, 09.12.2026):
- Herkes kendi payını kendisi öder; bir kişinin herkes adına ödeyip diğerlerinden alacaklı olduğu senaryo UC6'nın değil UC4'ün konusudur. UC6 para hareketini UC4'e yazmaz.
- Fatura tanımını yalnızca yönetici ekler, düzenler ve siler. Ödeme durumunu her üye kendisi için, yönetici herkes için işaretler.
- Öncelik "Ek" olduğu için kapsam dar: tanım, aylık dönem, kişi bazlı ödeme, Ana Sayfa kartı.

## Requirements

**User stories**:
- Yönetici olarak evin kira ve faturalarını (yurtta aidatı) bir kez tanımlamak istiyorum, böylece her ay kimin ne kadar ödeyeceği kendiliğinden çıksın.
- Üye olarak bu ay payımı ve son ödeme tarihini görmek, ödediğimde işaretlemek istiyorum.
- Ev arkadaşı olarak kimin ödediğini, kimin geciktiğini görmek istiyorum.
- Değişken faturada (elektrik, su) fatura gelince tutarı girmek istiyorum.

**Acceptance criteria**:
- **BILL-01** (FR-06): Yönetici `POST /api/groups/{groupId}/bills` `{ name, type, amountKurus?, dueDay }` ile tanım ekler (201). `name` kırpılmış 1–50 karakter; `dueDay` 1–28; `amountKurus` boş (değişken) ya da 1–100.000.000. Aksi 400 `VALIDATION_FAILED`.
- **BILL-02** (FR-06, yapı tipi): Tür alanın türüne bağlıdır. `Ev`: `Kira`, `Elektrik`, `Su`, `Dogalgaz`, `Internet`, `Diger`. `Yurt`: yalnızca `Aidat`. Uymayan tür 400 `BILL_TYPE_NOT_ALLOWED`.
- **BILL-03**: Tanım ekleme, düzenleme (`PUT .../bills/{billId}`) ve silme (`DELETE .../bills/{billId}`, 204) yalnızca yöneticiye açık; üyeye 403 `BILL_FORBIDDEN`. `GET .../bills` aktif tanımları her üyeye döner.
- **BILL-04** (Sistem): Bulunulan ay için dönem listesi istendiğinde, ilk ayı gelmiş her aktif tanımın o ay dönemi yoksa açılır. Bir tanım için aynı ayda en fazla bir dönem olur (eşzamanlı isteklerde de). Dönemin payları o anki üyelerdir. Tanım ayın son ödeme gününden sonra eklenirse ilk dönemi sonraki aydır.
- **BILL-05** (pay): `Aidat` tutarı kişi başıdır, herkesin payı tutarın kendisidir. Diğer türlerde tutar katılımcılara eşit bölünür; kuruş artığı katılım sırasına göre (`joined_at`, `user_id`) ilk kişilere birer kuruş eklenir. Payların toplamı tutara eşittir.
- **BILL-06** (değişken tutar): Tutarı boş dönemin payları boştur. Her üye `PUT .../bills/periods/{periodId}/amount` `{ amountKurus }` ile tutarı girer ya da düzeltir; paylar yeniden hesaplanır. Dönemde ödenmiş bir pay varsa 409 `BILL_PERIOD_LOCKED`.
- **BILL-07** (kişi bazlı ödeme): `PUT .../bills/periods/{periodId}/payments/{userId}` payı ödendi yapar (`paidAt` = `IClock.UtcNow`, `markedBy` = istek sahibi), `DELETE` aynı yolda geri alır; ikisi de idempotent ve dönemi döner. Yalnızca payın sahibi ya da yönetici: aksi 403 `BILL_FORBIDDEN`. Tutar girilmemişse 409 `BILL_AMOUNT_MISSING`. Kişi dönemde yoksa 404 `BILL_PAYMENT_NOT_FOUND`.
- **BILL-08** (durum): `GET .../bills/periods?month=YYYY-MM` (boşsa bulunulan ay) ayın dönemlerini son ödeme tarihine, sonra ada göre döner. Her pay `Paid`, `Pending` ya da `Overdue` durumundadır: ödendiyse `Paid`, Türkiye saatiyle bugün son ödeme tarihinden sonraysa `Overdue`, değilse `Pending`. Gelecek aylar boş döner; geçmiş aylar için yeni dönem açılmaz.
- **BILL-09** (silme ve düzenleme): Tanım silinince arşivlenir, sonraki aylarda dönem açılmaz, geçmiş dönemler kalır; bulunulan ayın hiç ödenmemiş dönemi silinir. Düzenleme sonraki dönemleri etkiler; bulunulan ayın hiç ödenmemiş dönemi de yeni tutar ve tarihle güncellenir.
- **BILL-10** (SEC-03): Alanın üyesi olmayan her istek 404 `SPACE_NOT_FOUND`; başka alana ait tanım 404 `BILL_NOT_FOUND`, dönem 404 `BILL_PERIOD_NOT_FOUND`. Oturumsuz 401.
- **BILL-11** (mobil): `/more/bills` ekranı ay seçici, "Senin payın" özeti ve dönem kartları gösterir (tür simgesi, ad, son ödeme tarihi, tutar, kişilerin payı ve durumu). Kendi payında "Ödedim" / "Geri al", yöneticide herkesin payında aynı düğmeler; tutarı boş dönemde "Tutarı gir". Yönetici için "Faturaları yönet" ekranı (liste, ekle, düzenle, sil). Ana Sayfa kartı bu ayın ödenmemiş payını gösterir. Yükleniyor, hata ve boş durumları vardır; `USE_MOCK=true` iken bellekte çalışır.

## Decision

Üç tablo, modül `Features/Bills/` altında. Dönemler arka plan işi yerine listeleme sırasında, benzersiz index'e güvenerek tembel açılır: ek paket ve zamanlayıcı yok, eşzamanlı istekte ikinci ekleme `23505` alır ve yok sayılır. Durum saklanmaz, tarihten hesaplanır. Türkiye 2016'dan beri sabit UTC+3 olduğu için "bugün" `IClock.UtcNow + 3 saat` ile bulunur (Windows ve Linux saat dilimi adlarına bağımlılık yok).

## Feature design

### Veri

`bills` (tanım):

| Sütun | Tür | Not |
|---|---|---|
| `id` | uuid PK | |
| `group_id` | uuid FK → `groups` | `Restrict` |
| `name` | varchar(50) | |
| `type` | varchar(10) | `Kira`, `Aidat`, `Elektrik`, `Su`, `Dogalgaz`, `Internet`, `Diger` |
| `amount_kurus` | bigint | boş = değişken; check `> 0` |
| `due_day` | integer | check 1–28 |
| `first_period` | date | ilk dönemin ayı (ayın 1'i) |
| `created_by_user_id` | uuid FK → `asp_net_users` | `Restrict` |
| `created_at` | timestamptz | |
| `archived_at` | timestamptz | boş = aktif |

`bill_periods` (aylık dönem): `id`, `bill_id` FK → `bills` (`Restrict`), `period` date (ayın 1'i), `due_date` date, `amount_kurus` bigint (boş olabilir, check `> 0`), `created_at`. Benzersiz `(bill_id, period)`.

`bill_payments` (kişi payı): PK `(period_id, user_id)`, `period_id` FK → `bill_periods` (`Cascade`), `user_id` FK → `asp_net_users` (`Restrict`), `position` integer (katılım sırası, BILL-05), `share_kurus` bigint (boş olabilir), `paid_at` timestamptz, `marked_by_user_id` FK → `asp_net_users` (`Restrict`). Check: `paid_at` ve `marked_by_user_id` ya ikisi dolu ya ikisi boş.

Adlar `BillsDbNames`'te: `ux_bill_periods_bill_id_period`, `ix_bills_group_id`, `ck_bills_due_day`, `ck_bills_amount_positive`, `ck_bill_periods_amount_positive`, `ck_bill_payments_paid_pair`.

### API

Tümü `api/groups/{groupId}/bills` altında, `[Authorize]`.

| Uç | Başarı | Hatalar |
|---|---|---|
| `GET /bills` | 200 `Bill[]` | 404 `SPACE_NOT_FOUND` |
| `POST /bills` | 201 `Bill` | 400 `VALIDATION_FAILED`, `BILL_TYPE_NOT_ALLOWED`; 403; 404 |
| `PUT /bills/{billId}` | 200 `Bill` | 400; 403; 404 `BILL_NOT_FOUND` |
| `DELETE /bills/{billId}` | 204 | 403; 404 |
| `GET /bills/periods?month=YYYY-MM` | 200 `BillPeriod[]` | 400 `VALIDATION_FAILED` (ay biçimi); 404 |
| `PUT /bills/periods/{periodId}/amount` | 200 `BillPeriod` | 400; 404 `BILL_PERIOD_NOT_FOUND`; 409 `BILL_PERIOD_LOCKED` |
| `PUT /bills/periods/{periodId}/payments/{userId}` | 200 `BillPeriod` | 403; 404 `BILL_PAYMENT_NOT_FOUND`; 409 `BILL_AMOUNT_MISSING` |
| `DELETE /bills/periods/{periodId}/payments/{userId}` | 200 `BillPeriod` | 403; 404 |

Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` → `BILL_FORBIDDEN` (tanım uçları) → `BILL_NOT_FOUND` / `BILL_PERIOD_NOT_FOUND` / `BILL_PAYMENT_NOT_FOUND` → `BILL_FORBIDDEN` (ödeme uçları) → `BILL_TYPE_NOT_ALLOWED` / `BILL_AMOUNT_MISSING` / `BILL_PERIOD_LOCKED`.

```json
{
  "id": "…",
  "bill": { "id": "…", "name": "Kira", "type": "Kira", "perPerson": false },
  "month": "2026-12",
  "dueDate": "2026-12-05",
  "amountKurus": 1500000,
  "locked": true,
  "payments": [
    {
      "user": { "id": "…", "displayName": "Yusuf" },
      "shareKurus": 750000,
      "status": "Paid",
      "paidAt": "2026-12-03T09:00:00+00:00",
      "markedBy": { "id": "…", "displayName": "Yusuf" },
      "canToggle": true
    }
  ]
}
```

### Mobil

`lib/features/bills/`: `data/` (`bill_models.dart`, `bill_repository.dart` arayüz ve provider, `remote_bill_repository.dart`, `mock_bill_repository.dart`), `application/` (`bill_periods_controller.dart`, `bills_controller.dart`), `presentation/` (`bills_screen.dart`, `bill_period_card.dart`, `bills_manage_screen.dart`, `bill_form_screen.dart`, `amount_sheet.dart`, `bills_dashboard_card.dart`). Rotalar modülün `routes` listesinde: `/more/bills/manage`, `/more/bills/new`, `/more/bills/:id/edit`. Router ve `lib/core/` değişmez.

## Consequences

- Yeni migration (`AddBills`) ve `Program.cs`'te tek satır ortak dosyalara dokunur: ekip onayı gerekir. Başka bir dal önce migration eklerse sonra birleşen dal kendi migration'ını yeniden üretir (model snapshot çakışması).
- `SchemaTests` beklenen tablolarına `bills`, `bill_periods`, `bill_payments` eklenir.
- Kuruş ayrıştırma ve biçimlendirme UC4'ün `features/expenses/data/money.dart` dosyasından okunur (değiştirilmeden); ileride `lib/core/`'a taşınabilir.

## Follow-up

- Ay ortasında katılan üyeyi açık döneme ekleme (şimdilik sonraki aydan itibaren dahil).
- Yüzde ya da tutar bazlı eşit olmayan bölüşüm (oda büyüklüğüne göre kira).
- Son ödeme yaklaşırken bildirim.

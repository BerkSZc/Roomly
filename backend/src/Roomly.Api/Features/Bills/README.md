# Bills

UC6 kira, aidat ve fatura yönetimi · Sorumlu: Yusuf. Kararlar [spec 0009](../../../../../docs/specs/0009-bills.md).

## Uç noktalar

Tümü `api/groups/{groupId}/bills` altında, `[Authorize]`:

| Uç | Ne yapar | Kim |
|---|---|---|
| `GET` | Aktif tanımlar | Üye |
| `POST` `{ name, type, amountKurus?, dueDay }` | Tanım ekler, 201 | Yönetici |
| `PUT /{billId}` | Tanımı düzenler; bulunulan ayın ödenmemiş dönemini de günceller | Yönetici |
| `DELETE /{billId}` | Arşivler, 204; bulunulan ayın ödenmemiş dönemini siler | Yönetici |
| `GET /periods?month=YYYY-MM` | Ayın dönemleri; bulunulan aysa eksik dönemleri açar | Üye |
| `PUT /periods/{periodId}/amount` `{ amountKurus }` | Değişken tutarı girer, payları yeniden hesaplar | Üye |
| `PUT /periods/{periodId}/payments/{userId}` | Payı ödendi yapar | Payın sahibi ya da yönetici |
| `DELETE /periods/{periodId}/payments/{userId}` | İşareti geri alır | Payın sahibi ya da yönetici |

## Varsayımlar

- Alan türü ve rol `ISpaceRepository.GetAsync` / `GetRoleAsync` ile okunur; Groups klasörü değiştirilmez. Ev: `Kira`, `Elektrik`, `Su`, `Dogalgaz`, `Internet`, `Diger`; Yurt: yalnızca `Aidat` (`BillRules.AllowedTypes`).
- Herkes kendi payını kendisi öder; UC6 UC4 gideri oluşturmaz ve UC5 borcunu etkilemez.
- Dönemler arka plan işi olmadan, bulunulan ay listelenirken açılır. Eşzamanlı istekte `ux_bill_periods_bill_id_period` ikinci eklemeyi reddeder, hata yok sayılır.
- Pay: `Aidat` kişi başı; diğerleri eşit bölünür, kuruş artığı katılım sırasına göre ilk kişilere. Sıra `bill_payments.position`'da saklanır.
- "Bugün" Türkiye saatiyle (`UTC+3`, `BillRules.Today`). Durum saklanmaz: `Paid`, `Pending`, `Overdue`.
- Tutar değişikliği ve ödeme işareti dönem satırı `FOR UPDATE` ile kilitliyken yapılır; ödenmiş pay varsa tutar değişmez (`BILL_PERIOD_LOCKED`).
- Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` → `BILL_FORBIDDEN` (tanım) → `BILL_NOT_FOUND` / `BILL_PERIOD_NOT_FOUND` / `BILL_PAYMENT_NOT_FOUND` → `BILL_FORBIDDEN` (ödeme) → `BILL_TYPE_NOT_ALLOWED` / `BILL_AMOUNT_MISSING` / `BILL_PERIOD_LOCKED`.
- `groups` ve `asp_net_users`'a FK'ler `Restrict`; `bill_payments.period_id` `Cascade`.

## Eklenen paketler

Yok.

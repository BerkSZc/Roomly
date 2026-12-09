# Expenses

UC4 gider ekleme ve bölüşme · Sorumlu: Eda. Mobil ekranlar `mobile/lib/features/expenses/`; bu modül onların konuştuğu API.

## Uç noktalar

Tümü `[Authorize]`:

| Uç | Ne yapar | Kim |
|---|---|---|
| `GET /api/groups/{groupId}/members` | Bölüşüme dahil edilebilecek üyeler `{ userId, displayName }`, katılım sırasıyla (Groups modülünde) | Üye |
| `GET /api/groups/{groupId}/expenses` | Giderler, en yeni başta | Üye |
| `POST /api/groups/{groupId}/expenses` | Gider ekler, 201; ödeyen isteği atan kişi | Üye |
| `PUT /api/groups/{groupId}/expenses/{expenseId}` | Gideri ve paylarını değiştirir | Ekleyen ya da yönetici |
| `DELETE /api/groups/{groupId}/expenses/{expenseId}` | Gideri ve paylarını siler, 204 | Ekleyen ya da yönetici |

İstek: `{ description, category, amountKurus, splitType, shares: [{ userId, amountKurus, percentBp? }] }`.
Yanıt: `{ id, description, category, amountKurus, splitType, paidById, paidByName, createdAt, shares: [{ userId, displayName, amountKurus, percentBp }] }`.

## Kurallar

- **EXP-01** Tutar 0'dan büyük, en fazla 1.000.000 TL (`100_000_000` kuruş). Açıklama 1–120 karakter. Kategori `market`, `fatura`, `kira`, `yemek`, `ulasim`, `temizlik`, `eglence`, `diger`; bölüşüm `equal`, `percent`, `amount`.
- **EXP-02** Yüzdelerin toplamı 100 (`percentBp` toplamı 10000), tutarların toplamı gider tutarı. En az bir kişi, her kişi bir kez, herkes alanın şu anki üyesi.
- **EXP-03** Eşit ve yüzde bölüşümünde kuruş artığı ödeyene yazılır. Ödeyen bölüşüme dahil değilse listede yalnızca artık satırıyla bulunur.
- **EXP-04** Gideri yalnızca ekleyen kişi ya da yönetici düzenleyebilir veya silebilir (`EXPENSE_FORBIDDEN`, 403).
- Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` (üye değil, 404) → `EXPENSE_NOT_FOUND` (404) → `EXPENSE_FORBIDDEN` (403) → `INVALID_SPLIT` (400).

## Varsayımlar

Eda'nın onayı bekleniyor; değişirse bu bölüm ve testler güncellenir.

- İstemci payları hesaplayıp gönderir (mobildeki `SplitCalculator`); sunucu aynı hesabı yapıp karşılaştırır, tutmazsa `INVALID_SPLIT`. Sunucu payları kendisi üretmez.
- Ödeyen gideri ekleyen kişidir ve değişmez. Yönetici başkasının giderini düzenlediğinde kuruş artığı yine ilk ödeyene yazılır.
- Alandan ayrılan ödeyen, düzenlemede yalnızca artık satırında kalabilir; diğer pay sahipleri şu anki üye olmalı.
- Gider UC5 borç tablosuna (`debts`) satır yazmaz. Spec 0009-debts bunu ileriye bırakıyor; giderlerden otomatik borç üretimi ayrı bir karar.
- Silme kalıcıdır (arşiv yok); paylar `Cascade` ile silinir.
- Enum'lar yanıtta küçük harfle yazılır (`CamelCaseEnumConverter`), çünkü mobil adları birebir karşılaştırır; API'nin genel ayarı C# adını (`Market`) yazar. İstekte büyük/küçük harf fark etmez.
- Para birimi sabit ₺; tutarlar kuruş (`bigint`).

## Veri

- `expenses`: `amount_kurus > 0` (`ck_expenses_amount_positive`), `ix_expenses_group_id_created_at`. `groups` ve `asp_net_users`'a FK'ler `Restrict`.
- `expense_shares`: PK `(expense_id, user_id)`, `amount_kurus >= 0`, `percent_bp` boş ya da 0–10000, `position` istemcinin sırası. `expenses`'e FK `Cascade`.
- Migration `20261209190100_AddExpenses`. Zaman damgası, elle ileri tarihli `AddDebts`'ten sonra sıralansın diye elle verildi.

## Eklenen paketler

Yok.

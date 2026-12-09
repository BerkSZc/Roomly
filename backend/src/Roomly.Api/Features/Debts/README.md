# Debts

UC5 borç görüntüleme ve hesaplaşma · Sorumlu: Mehmet. Kararlar [spec 0009](../../../../../docs/specs/0009-debts.md).

## Uç noktalar

Tümü `api/groups/{groupId}/debts` altında, `[Authorize]`:

| Uç | Ne yapar |
|---|---|
| `GET` | Üyeler, net bakiyeler ve borçlar (önce kapanmamışlar) |
| `POST` `{ debtorUserId, creditorUserId, amount, description }` | Borç açar, 201 |
| `POST /{debtId}/settle-request` | Borçlu "ödedim" der (idempotent) |
| `POST /{debtId}/confirm` | Alacaklı kapatır (idempotent) |
| `POST /{debtId}/reject` | Alacaklı bildirimi geri çevirir |
| `DELETE /{debtId}` | Siler (açan ya da yönetici, kapanmamışsa), 204 |

## Varsayımlar

- Üyelik ve rol `ISpaceRepository.GetRoleAsync` ile okunur; Groups klasörü değiştirilmez. Kapatılan
  alanda üyelik kalmadığı için üye olmayan her istek `SPACE_NOT_FOUND` (404) alır.
- Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` → `DEBT_NOT_FOUND` → `DEBT_FORBIDDEN` →
  `DEBT_ALREADY_SETTLED` / `DEBT_NOT_PENDING`.
- Borcu yalnızca taraflardan biri açabilir; karşı taraf aynı alanın üyesi olmalı
  (`DEBT_PARTY_NOT_MEMBER`).
- Durum saklanmaz, `settlement_requested_at` ve `settled_at`'ten türetilir (`DebtRules.StatusOf`).
- Geçişler kilit almaz: `UPDATE ... WHERE settled_at IS NULL` yarışta tek kapanış bırakır.
- Net bakiye saklanmaz, her istekte kapanmamış borçlardan hesaplanır (`DebtRules.Balances`).
- Alanın bütün borçları bütün üyelere görünür (ortak yaşam şeffaflığı); `balances` kişiseldir.
- Tutar `numeric(10,2)`, para birimi sabit ₺ (çoklu kur kapsam dışı).
- `groups` ve `asp_net_users`'a FK'ler `Restrict`; kapanmış borç finansal geçmiş olarak kalır.

## Eklenen paketler

Yok.

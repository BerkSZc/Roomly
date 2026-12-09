# Shopping

UC8 ortak alışveriş listesi · Sorumlu: Başak. Kararlar [spec 0007](../../../../../docs/specs/0007-shopping-list.md).

## Uç noktalar

Tümü `api/groups/{groupId}/shopping-items` altında, `[Authorize]`:

| Uç | Ne yapar |
|---|---|
| `GET` | Liste: önce alınmamışlar, sonra alınanlar |
| `POST` `{ name, quantity? }` | Ürün ekler, 201 |
| `PUT /{itemId}/bought` | Alındı işaretler (idempotent, ilk alıcı kalır) |
| `DELETE /{itemId}/bought` | İşareti geri alır |
| `DELETE /{itemId}` | Siler (ekleyen ya da yönetici), 204 |

## Varsayımlar

- Üyelik ve rol `ISpaceRepository.GetRoleAsync` ile okunur; Groups klasörü değiştirilmez. Kapatılan alanda üyelik kalmadığı için üye olmayan her istek `SPACE_NOT_FOUND` (404) alır.
- Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` → `SHOPPING_ITEM_NOT_FOUND` → `SHOPPING_FORBIDDEN` (403).
- İşaretleme kilit almaz: `UPDATE ... WHERE bought_at IS NULL` yarışta tek alıcı bırakır.
- Alındı geçmişi tutulmaz; işaret geri alınınca alan bilgisi silinir.
- `groups` ve `asp_net_users`'a FK'ler `Restrict`.

## Eklenen paketler

Yok.

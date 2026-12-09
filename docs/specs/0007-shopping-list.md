# 0007. Ortak alışveriş listesi (UC8)

**Date**: 2026-12-09
**Status**: In Progress

## Summary

Aynı yaşam alanındaki üyeler tek bir ortak alışveriş listesi kullanır: listeyi görür, ürün ekler, ürünü "alındı" olarak işaretler (ve işareti geri alır), ürünü siler. Her üründe kimin eklediği ve kimin aldığı görünür. Liste yalnızca o alanın üyelerine açıktır; üye olmayan için alan yokmuş gibi davranılır (404 `SPACE_NOT_FOUND`, SEC-03 ile aynı). Bir ürünü yalnızca ekleyen kişi ya da alanın yöneticisi silebilir.

## Context

Scope Deferred listesi: "Ortak alışveriş listesi (UC8): Başak". Spec 0002 grup ve üyelik tablolarını, spec 0005 modül kaydını (`/more/shopping`, `shoppingModule`) kurdu. Üyelik ve rol `group_memberships`'ten okunur (`ISpaceRepository.GetRoleAsync`); kapatılan alanda üyelik kalmadığı için ayrıca `closed_at` kontrolü gerekmez. UC8 için daha önce gereksinim kimliği yoktu; bu spec `SHOP-01`–`SHOP-08` kimliklerini tanımlar.

## Requirements

**User stories**:
- Ev arkadaşı olarak evin eksiklerini tek bir listede görmek ve eksik gördüğüm ürünü listeye eklemek istiyorum.
- Alışverişe çıkan kişi olarak aldığım ürünü işaretlemek, diğerleri de kimin aldığını görmek istiyorum.
- Yönetici olarak gereksiz ya da yanlış eklenen ürünleri silebilmek istiyorum.

**Acceptance criteria**:
- **SHOP-01** (AC-1): `GET /api/groups/{groupId}/shopping-items` üyeye listeyi döner: önce alınmamışlar (eklenme zamanına göre eskiden yeniye), sonra alınanlar (alınma zamanına göre yeniden eskiye). Her ürün `id`, `name`, `quantity`, `addedBy { id, displayName }`, `addedAt`, `boughtBy { id, displayName } | null`, `boughtAt | null`, `canDelete` taşır.
- **SHOP-02** (AC-2): `POST /api/groups/{groupId}/shopping-items` `{ name, quantity? }` 201 ve ürünü döner. `addedBy` istek sahibi, `addedAt` `IClock.UtcNow`. `Location` başlığı listeyi gösterir.
- **SHOP-03** (AC-3): Doğrulama: `name` kırpılmış hâliyle 1–100 karakter; `quantity` isteğe bağlı, kırpılmış hâliyle en fazla 50 karakter, boşsa `null` saklanır. Aksi 400 `VALIDATION_FAILED` ve alan hataları.
- **SHOP-04** (AC-4): `PUT .../shopping-items/{itemId}/bought` ürünü alındı yapar (`boughtBy` istek sahibi, `boughtAt` `IClock.UtcNow`), 200 ve ürünü döner. Zaten alınmışsa ilk alan korunur ve aynı ürün döner (idempotent). Yarışan iki istekte tek alıcı yazılır.
- **SHOP-05** (AC-5): `DELETE .../shopping-items/{itemId}/bought` işareti kaldırır (`boughtBy`, `boughtAt` null), 200 ve ürünü döner; zaten alınmamışsa değişiklik yapmadan döner. Her üye geri alabilir.
- **SHOP-06** (AC-6): `DELETE .../shopping-items/{itemId}` yalnızca ürünü ekleyen ya da yönetici için 204; diğer üyelere 403 `SHOPPING_FORBIDDEN`. Yanıttaki `canDelete` aynı kurala göre hesaplanır.
- **SHOP-07** (AC-7, SEC-03): Alanın üyesi olmayan (ayrılmış, hiç katılmamış ya da alan kapatılmış) her istek 404 `SPACE_NOT_FOUND`; başka alana ait ya da olmayan ürün 404 `SHOPPING_ITEM_NOT_FOUND`. Oturumsuz istek 401.
- **SHOP-08** (AC-8): Mobil `/more/shopping` ekranı listeyi "Alınacaklar" ve "Alınanlar" bölümleriyle gösterir; her satırda ekleyen ("Ekleyen: Ad") ve alındıysa alan ("Alan: Ad") görünür. Onay kutusu işaretler / geri alır, "Ürün ekle" düğmesi ad ve miktar soran bir alt sayfa açar, silme yalnızca `canDelete` olan satırda ve onayla yapılır. Yükleniyor, hata (tekrar dene) ve boş liste durumları vardır. `USE_MOCK=true` iken liste bellekte çalışır.

## Decision

Ayrı `shopping_items` tablosu, modül `Features/Shopping/` altında. Alındı bilgisi aynı satırda (`bought_by_user_id`, `bought_at`); geçmiş tutulmaz. İşaretleme tek bir koşullu `UPDATE ... WHERE bought_at IS NULL` ile yapılır, böylece kilit gerekmeden yarışta ilk alıcı kalır.

## Feature design

### Veri

`shopping_items`:

| Sütun | Tür | Not |
|---|---|---|
| `id` | uuid PK | uygulama üretir |
| `group_id` | uuid FK → `groups` | `Restrict` |
| `name` | varchar(100) | zorunlu |
| `quantity` | varchar(50) | null olabilir |
| `added_by_user_id` | uuid FK → `asp_net_users` | `Restrict` |
| `added_at` | timestamptz | |
| `bought_by_user_id` | uuid FK → `asp_net_users` | null olabilir, `Restrict` |
| `bought_at` | timestamptz | null olabilir |

Kısıt ve index adları `ShoppingDbNames`'te: `ck_shopping_items_bought_pair` (`bought_by_user_id` ve `bought_at` ya ikisi dolu ya ikisi boş), `ix_shopping_items_group_id_added_at`.

### API

| Uç | Başarı | Hatalar |
|---|---|---|
| `GET /api/groups/{groupId}/shopping-items` | 200 `ShoppingItem[]` | 404 `SPACE_NOT_FOUND` |
| `POST /api/groups/{groupId}/shopping-items` | 201 `ShoppingItem` | 400 `VALIDATION_FAILED`, 404 `SPACE_NOT_FOUND` |
| `PUT .../shopping-items/{itemId}/bought` | 200 `ShoppingItem` | 404 `SPACE_NOT_FOUND`, `SHOPPING_ITEM_NOT_FOUND` |
| `DELETE .../shopping-items/{itemId}/bought` | 200 `ShoppingItem` | 404 `SPACE_NOT_FOUND`, `SHOPPING_ITEM_NOT_FOUND` |
| `DELETE .../shopping-items/{itemId}` | 204 | 403 `SHOPPING_FORBIDDEN`, 404 `SPACE_NOT_FOUND`, `SHOPPING_ITEM_NOT_FOUND` |

Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` → `SHOPPING_ITEM_NOT_FOUND` → `SHOPPING_FORBIDDEN`.

```json
{
  "id": "6f1c…",
  "name": "Süt",
  "quantity": "2 litre",
  "addedBy": { "id": "a1…", "displayName": "Başak" },
  "addedAt": "2026-12-09T10:00:00+00:00",
  "boughtBy": null,
  "boughtAt": null,
  "canDelete": true
}
```

### Mobil

`lib/features/shopping/`: `data/shopping_repository.dart` (arayüz, `RemoteShoppingRepository`, `MockShoppingRepository`, `ShoppingItem`), `application/shopping_list_controller.dart` (`AsyncNotifier`, grup kimliğiyle `family`), `presentation/shopping_list_screen.dart` ve `presentation/add_item_sheet.dart`. Modül `shopping_module.dart`'ta `screenBuilder` ile bağlanır; router ve `lib/core/` değişmez.

## Consequences

- Yeni migration (`AddShoppingItems`) ve `Program.cs`'te tek satırlık kayıt ortak dosyalara dokunur: ekip onayı gerekir.
- `SchemaTests.Migrate_OnEmptyDatabase_CreatesExpectedSchema_DM01` beklenen tablolara `shopping_items` eklenir.
- Hesap silme (scope #12) kullanıcı satırını silmediği için `Restrict` FK'ler sorun çıkarmaz; ekleyen / alan adı anonimleştirilmiş ad olarak görünür.

## Follow-up

- Alınanların belirli bir süreden sonra otomatik temizlenmesi.
- Liste değişikliklerinin diğer üyelere anlık iletilmesi (şimdilik yenileyerek görülür).

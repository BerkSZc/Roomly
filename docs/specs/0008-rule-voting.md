# 0008. Kural önerme ve oylama (UC9)

**Date**: 2026-12-09
**Status**: In Progress

## Summary

Yaşam alanının üyeleri ortak yaşam kuralı önerir (ör. "22:00'den sonra sessizlik"), diğer üyeler öneriyi onaylar ya da reddeder. Her üye bir öneriye bir kez oy verir; önerenin oyu öneri oluşturulurken otomatik "evet" olarak yazılır. Alan üyelerinin salt çoğunluğu "evet" derse öneri **kabul edilir**; kalan oylar "evet" olsa bile çoğunluğa ulaşılamayacak hâle gelince **reddedilir**. Sonuçlanan öneri bir daha değişmez. Öneri ve oy yalnızca alanın üyelerine açıktır (üye olmayana 404 `SPACE_NOT_FOUND`, SEC-03 ile aynı).

## Context

Scope Deferred listesi: "Kural önerme ve oylama (UC9): Başak". Spec 0005 modül kaydını (`/more/rules`, `rulesModule`) kurdu. Üyelik ve rol `ISpaceRepository.GetRoleAsync`, üye sayısı `group_memberships` üzerinden okunur. Çoğunluk koşulu dokümanlarda yoktu; ürün sahibi (Başak) 2026-12-09'da "üyelerin salt çoğunluğu" ve "öneren otomatik evet" seçeneklerini seçti. Gereksinim kimlikleri `RULE-01`–`RULE-09`.

## Requirements

**User stories**:
- Üye olarak evde uyulmasını istediğim bir kuralı önermek istiyorum.
- Üye olarak arkadaşlarımın önerilerine bir kez evet ya da hayır demek ve kimin ne oy verdiğini görmek istiyorum.
- Üye olarak hangi kuralların kabul edildiğini, hangilerinin reddedildiğini görmek istiyorum.

**Acceptance criteria**:
- **RULE-01** (AC-1): `GET /api/groups/{groupId}/rules` üyeye önerileri döner: önce oylamadakiler (yeniden eskiye), sonra sonuçlananlar (sonuçlanma zamanına göre yeniden eskiye). Her öneri `id`, `text`, `proposedBy { id, displayName }`, `createdAt`, `status` (`Pending` | `Accepted` | `Rejected`), `decidedAt`, `yesCount`, `noCount`, `requiredYes` (yalnızca `Pending`'de, diğerlerinde `null`), `memberCount`, `myVote` (`true` | `false` | `null`) ve `votes [{ user, approve, votedAt }]` taşır.
- **RULE-02** (AC-2): `POST /api/groups/{groupId}/rules` `{ text }` 201 ve öneriyi döner. Metin kırpılır, 1–200 karakter; aksi 400 `VALIDATION_FAILED`. Önerenin oyu `approve = true`, `voted_at = created_at = IClock.UtcNow` olarak aynı transaction'da yazılır.
- **RULE-03** (AC-3): `POST /api/groups/{groupId}/rules/{ruleId}/votes` `{ approve }` oyu yazar, 200 ve güncel öneriyi döner. `approve` zorunlu; yoksa 400 `VALIDATION_FAILED`.
- **RULE-04** (AC-4, çoğunluk): Gereken evet sayısı `requiredYes = floor(üyeSayısı / 2) + 1`; üye sayısı oy anında okunur. Her oydan sonra: `yesCount >= requiredYes` ise `Accepted`; değilse `noCount > üyeSayısı - requiredYes` ise `Rejected`; ikisi de değilse `Pending` kalır. Örnek: 4 üye → 3 evet kabul, 2 hayır ret; 5 üye → 3 evet kabul, 3 hayır ret; 2 üye → 2 evet kabul, 1 hayır ret. Tek üyeli alanda öneri oluşturulduğu anda kabul edilir.
- **RULE-05** (AC-5): Sonuçlanan öneride `decided_at = IClock.UtcNow` yazılır; `Accepted` ya da `Rejected` öneriye oy 409 `RULE_NOT_PENDING` döner, durum değişmez.
- **RULE-06** (AC-6): Her üye bir öneriye en fazla bir kez oy verir; ikinci oy (öneren dahil) 409 `ALREADY_VOTED`. Veritabanı `(rule_id, user_id)` birincil anahtarıyla da korur.
- **RULE-07** (AC-7): Oy, öneri satırı `FOR UPDATE` ile kilitliyken tek transaction içinde kontrol edilir, yazılır ve sayılır. Aynı kullanıcının yarışan iki oyunda biri başarılı, diğeri `ALREADY_VOTED`; son oyu aynı anda veren iki kullanıcıda öneri bir kez sonuçlanır, sonra gelen `RULE_NOT_PENDING` alır. Hiçbiri 500 vermez.
- **RULE-08** (AC-8, SEC-03): Alan üyesi olmayan her istek 404 `SPACE_NOT_FOUND`; başka alana ait ya da olmayan öneri 404 `RULE_NOT_FOUND`; oturumsuz istek 401. Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` → `RULE_NOT_FOUND` → `RULE_NOT_PENDING` → `ALREADY_VOTED`.
- **RULE-09** (AC-9): Mobil `/more/rules` ekranı "Oylamada" ve "Sonuçlananlar" bölümlerini gösterir. Her kartta metin, öneren, durum etiketi (Oylamada / Kabul edildi / Reddedildi), evet ve hayır sayıları, oylamadakilerde "Kabul için N evet gerekli". Oy vermemiş üye "Onayla" ve "Reddet" düğmelerini görür; oy verince düğmeler yerine "Oyun: Evet / Hayır" görünür. "Kural öner" alt sayfası metni 1–200 karakter doğrular. Yükleniyor, hata (tekrar dene) ve boş durum vardır. `USE_MOCK=true` iken bellekte çalışır.

## Decision

Ayrı `rule_proposals` ve `rule_votes` tabloları, modül `Features/Rules/`. Sayılar saklanmaz, oylardan sayılır; durum ve `decided_at` öneri satırında tutulur. Oy verme, öneri satırını `SELECT ... FOR UPDATE` ile kilitler (grup satırı değil: farklı önerilere oylar birbirini beklemez).

Üye sayısı değişirse (katılım, ayrılma) eşik bir sonraki oyda yeni sayıyla hesaplanır; durum oy gelmeden kendiliğinden değişmez. Ayrılan üyenin verdiği oy sayılmaya devam eder.

## Feature design

### Veri

`rule_proposals`: `id` uuid PK, `group_id` FK → `groups` (`Restrict`), `text` varchar(200), `proposed_by_user_id` FK → `asp_net_users` (`Restrict`), `created_at` timestamptz, `status` varchar(10) (`Pending` | `Accepted` | `Rejected`), `decided_at` timestamptz null.

`rule_votes`: PK `(rule_id, user_id)`, `rule_id` FK → `rule_proposals` (`Cascade`), `user_id` FK → `asp_net_users` (`Restrict`), `approve` boolean, `voted_at` timestamptz.

Adlar `RulesDbNames`'te: `ck_rule_proposals_status`, `ck_rule_proposals_decided_at` (`status = 'Pending'` ⇔ `decided_at IS NULL`), `ix_rule_proposals_group_id_created_at`, `pk_rule_votes`.

### API

| Uç | Başarı | Hatalar |
|---|---|---|
| `GET /api/groups/{groupId}/rules` | 200 `RuleProposal[]` | 404 `SPACE_NOT_FOUND` |
| `POST /api/groups/{groupId}/rules` | 201 `RuleProposal` | 400, 404 `SPACE_NOT_FOUND` |
| `POST /api/groups/{groupId}/rules/{ruleId}/votes` | 200 `RuleProposal` | 400, 404 `SPACE_NOT_FOUND` / `RULE_NOT_FOUND`, 409 `RULE_NOT_PENDING` / `ALREADY_VOTED` |

### Mobil

`lib/features/rules/`: `data/` (modeller, `RulesRepository`, Remote, Mock), `application/rules_controller.dart` (`AsyncNotifier`, grup kimliğiyle `family`), `presentation/` (liste ekranı, öneri kartı, öneri alt sayfası). Modül `rules_module.dart`'ta `screenBuilder` ile bağlanır; router ve `lib/core/` değişmez.

## Consequences

- Yeni migration (`AddRuleVoting`) ve `Program.cs`'te tek satırlık kayıt ortak dosyalara dokunur: ekip onayı gerekir. UC8 (`AddShoppingItems`) ile aynı `ModelSnapshot`'a dokunur; `main`'e ikinci birleşen migration'ını güncel `main` üzerinde yeniden üretir.
- `SchemaTests.Migrate_OnEmptyDatabase_CreatesExpectedSchema_DM01` beklenen tablolara `rule_proposals` ve `rule_votes` eklenir; `module_registry_test` UC9'u placeholder olmaktan çıkarır.

## Follow-up

- Kabul edilen kuralın kaldırılması için ayrı bir "kaldırma önerisi" akışı.
- Öneri ve sonuç bildirimleri.

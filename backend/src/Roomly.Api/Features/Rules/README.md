# Rules

UC9 kural önerme ve oylama · Sorumlu: Başak. Kararlar [spec 0008](../../../../../docs/specs/0008-rule-voting.md).

## Uç noktalar

Tümü `api/groups/{groupId}/rules` altında, `[Authorize]`:

| Uç | Ne yapar |
|---|---|
| `GET` | Liste: önce oylamadakiler, sonra sonuçlananlar |
| `POST` `{ text }` | Öneri; önerenin oyu otomatik "evet", 201 |
| `POST /{ruleId}/votes` `{ approve }` | Oy; güncel öneriyi döner |

## Çoğunluk (RULE-04)

`VotingRules`: `requiredYes = floor(üye / 2) + 1`. `yes >= requiredYes` → `Accepted`; `no > üye - requiredYes` → `Rejected`. Üye sayısı oy anında okunur; ayrılan üyenin oyu sayılmaya devam eder.

## Varsayımlar

- Üyelik `ISpaceRepository.GetRoleAsync` ile okunur; Groups klasörü değiştirilmez.
- Oy verme tek transaction: öneri satırı `FOR UPDATE` → durum kontrolü → tek oy kontrolü → oy yazma → sayma → gerekirse `status`, `decided_at`. Grup satırı kilitlenmez; farklı önerilere oylar birbirini beklemez.
- Hata önceliği: `VALIDATION_FAILED` → `SPACE_NOT_FOUND` → `RULE_NOT_FOUND` → `RULE_NOT_PENDING` → `ALREADY_VOTED`.
- Sonuçlanan öneri değişmez; kural kaldırma ayrı bir özellik (Follow-up).
- `groups` ve `asp_net_users`'a FK'ler `Restrict`; `rule_votes.rule_id` `Cascade`.

## Eklenen paketler

Yok.

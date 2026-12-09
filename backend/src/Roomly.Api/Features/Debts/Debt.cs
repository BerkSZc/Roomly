namespace Roomly.Api.Features.Debts;

/// <summary>
/// Aynı alandaki iki üye arasındaki tek bir borç (spec 0009). Durum ayrı sütunda değil, iki zaman
/// damgasından türetilir: <see cref="SettlementRequestedAt"/> borçlunun "ödedim" demesi,
/// <see cref="SettledAt"/> alacaklının onayı. Kapanmış borç değişmez (DEBT-07).
/// </summary>
public sealed class Debt
{
    public const int DescriptionMaxLength = 100;

    public Guid Id { get; set; }

    public required Guid GroupId { get; set; }

    /// <summary>Borçlu: ödemeyi yapacak üye.</summary>
    public required Guid DebtorUserId { get; set; }

    /// <summary>Alacaklı: ödemeyi alacak üye.</summary>
    public required Guid CreditorUserId { get; set; }

    public required decimal Amount { get; set; }

    public required string Description { get; set; }

    /// <summary>Borcu açan üye; taraflardan biridir, UC4 geldiğinde gider kaydının sahibi olur.</summary>
    public required Guid CreatedByUserId { get; set; }

    public required DateTimeOffset CreatedAt { get; set; }

    public DateTimeOffset? SettlementRequestedAt { get; set; }

    public DateTimeOffset? SettledAt { get; set; }
}

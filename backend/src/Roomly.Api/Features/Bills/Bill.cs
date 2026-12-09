namespace Roomly.Api.Features.Bills;

/// <summary>
/// Alanın tekrarlayan ödeme tanımı (spec 0009). <see cref="AmountKurus"/> boşsa tutar her ay girilir (değişken fatura).
/// Silme arşivlemedir: <see cref="ArchivedAt"/> dolunca yeni dönem açılmaz, geçmiş dönemler kalır.
/// </summary>
public sealed class Bill
{
    public const int NameMaxLength = 50;

    public Guid Id { get; set; }

    public required Guid GroupId { get; set; }

    public required string Name { get; set; }

    public required BillType Type { get; set; }

    public long? AmountKurus { get; set; }

    /// <summary>Ayın son ödeme günü, 1–28 (her ayda var).</summary>
    public required int DueDay { get; set; }

    /// <summary>İlk dönemin ayı (ayın 1'i).</summary>
    public required DateOnly FirstPeriod { get; set; }

    public required Guid CreatedByUserId { get; set; }

    public required DateTimeOffset CreatedAt { get; set; }

    public DateTimeOffset? ArchivedAt { get; set; }
}

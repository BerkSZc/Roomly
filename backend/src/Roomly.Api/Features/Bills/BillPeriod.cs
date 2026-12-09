namespace Roomly.Api.Features.Bills;

/// <summary>Bir tanımın bir aylık kaydı (BILL-04). Tanım ve ay başına en fazla bir satır.</summary>
public sealed class BillPeriod
{
    public Guid Id { get; set; }

    public required Guid BillId { get; set; }

    public Bill Bill { get; set; } = null!;

    /// <summary>Ayın 1'i.</summary>
    public required DateOnly Period { get; set; }

    public required DateOnly DueDate { get; set; }

    /// <summary>Boşsa tutar henüz girilmedi; paylar da boştur (BILL-06).</summary>
    public long? AmountKurus { get; set; }

    public required DateTimeOffset CreatedAt { get; set; }

    public List<BillPayment> Payments { get; set; } = [];

    /// <summary>Ödenmiş bir pay varsa tutar değişmez (BILL-06).</summary>
    public bool IsLocked => Payments.Any(p => p.PaidAt is not null);
}

/// <summary>Bir kişinin dönemdeki payı ve ödeme işareti (BILL-07). Herkes kendi payını kendisi öder.</summary>
public sealed class BillPayment
{
    public required Guid PeriodId { get; set; }

    public required Guid UserId { get; set; }

    /// <summary>Katılım sırası (BILL-05 kuruş artığı); listede de bu sıra kullanılır.</summary>
    public required int Position { get; set; }

    public long? ShareKurus { get; set; }

    public DateTimeOffset? PaidAt { get; set; }

    public Guid? MarkedByUserId { get; set; }
}

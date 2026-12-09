using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Bills;

/// <summary>UC6 iş kuralları (spec 0009): izinli türler, takvim, pay ve durum hesabı.</summary>
public static class BillRules
{
    public const int DueDayMin = 1;
    public const int DueDayMax = 28;
    public const long AmountMaxKurus = 100_000_000;

    /// <summary>Türkiye 2016'dan beri yaz saati uygulamadan UTC+3.</summary>
    public static readonly TimeSpan TurkeyOffset = TimeSpan.FromHours(3);

    private static readonly BillType[] EvTypes =
        [BillType.Kira, BillType.Elektrik, BillType.Su, BillType.Dogalgaz, BillType.Internet, BillType.Diger];

    private static readonly BillType[] YurtTypes = [BillType.Aidat];

    /// <summary>BILL-02: Ev kira ve faturalar, Yurt yalnızca aidat.</summary>
    public static IReadOnlyList<BillType> AllowedTypes(GroupType groupType) =>
        groupType == GroupType.Yurt ? YurtTypes : EvTypes;

    public static bool IsAllowed(GroupType groupType, BillType type) => AllowedTypes(groupType).Contains(type);

    /// <summary>BILL-05: aidat kişi başıdır, diğerleri bölünür.</summary>
    public static bool IsPerPerson(BillType type) => type == BillType.Aidat;

    public static DateOnly Today(DateTimeOffset utcNow) =>
        DateOnly.FromDateTime(utcNow.ToOffset(TurkeyOffset).DateTime);

    public static DateOnly MonthOf(DateOnly date) => new(date.Year, date.Month, 1);

    public static DateOnly DueDate(DateOnly period, int dueDay) => new(period.Year, period.Month, dueDay);

    /// <summary>BILL-04: son ödeme günü bu ay geçtiyse ilk dönem sonraki aydır.</summary>
    public static DateOnly FirstPeriod(DateOnly today, int dueDay) =>
        today.Day <= dueDay ? MonthOf(today) : MonthOf(today).AddMonths(1);

    public static string FormatMonth(DateOnly period) => period.ToString("yyyy-MM");

    /// <summary>
    /// BILL-05: katılım sırasındaki kişilerin payları. Tutar boşsa paylar boş. Bölünen tutarda kuruş artığı
    /// sıradaki ilk kişilere birer kuruş eklenir; toplam her zaman tutara eşittir.
    /// </summary>
    public static IReadOnlyList<long?> Shares(long? amountKurus, BillType type, int participantCount)
    {
        if (participantCount <= 0) return [];
        if (amountKurus is not { } amount) return Enumerable.Repeat<long?>(null, participantCount).ToList();
        if (IsPerPerson(type)) return Enumerable.Repeat<long?>(amount, participantCount).ToList();

        var baseShare = amount / participantCount;
        var remainder = amount % participantCount;
        return Enumerable.Range(0, participantCount)
            .Select(i => (long?)(baseShare + (i < remainder ? 1 : 0)))
            .ToList();
    }

    /// <summary>BILL-08: ödendiyse Paid, bugün son ödeme tarihinden sonraysa Overdue, değilse Pending.</summary>
    public static BillPaymentStatus Status(DateTimeOffset? paidAt, DateOnly dueDate, DateOnly today) =>
        paidAt is not null ? BillPaymentStatus.Paid
        : today > dueDate ? BillPaymentStatus.Overdue
        : BillPaymentStatus.Pending;

    /// <summary>BILL-07: payın sahibi ya da yönetici.</summary>
    public static bool CanTogglePayment(Guid requesterId, MembershipRole role, Guid payerId) =>
        role == MembershipRole.Admin || requesterId == payerId;
}

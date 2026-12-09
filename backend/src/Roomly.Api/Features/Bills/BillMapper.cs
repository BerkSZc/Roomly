using Roomly.Api.Features.Bills.Dtos;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Bills;

/// <summary>Entity → yanıt. Durum ve yetki istek anında hesaplanır (BILL-07, BILL-08).</summary>
public static class BillMapper
{
    public static BillResponse ToResponse(Bill bill) => new(
        bill.Id, bill.Name, bill.Type, bill.AmountKurus, bill.DueDay,
        BillRules.IsPerPerson(bill.Type), BillRules.FormatMonth(bill.FirstPeriod));

    public static BillPeriodResponse ToResponse(
        BillPeriod period, IReadOnlyDictionary<Guid, string> names, DateOnly today, Guid requesterId, MembershipRole role)
    {
        BillUser User(Guid id) => new(id, names.GetValueOrDefault(id, "?"));

        var payments = period.Payments
            .OrderBy(p => p.Position)
            .Select(p => new BillPaymentResponse(
                User(p.UserId),
                p.ShareKurus,
                BillRules.Status(p.PaidAt, period.DueDate, today),
                p.PaidAt,
                p.MarkedByUserId is { } marker ? User(marker) : null,
                BillRules.CanTogglePayment(requesterId, role, p.UserId)))
            .ToList();

        return new BillPeriodResponse(
            period.Id,
            new BillRef(period.Bill.Id, period.Bill.Name, period.Bill.Type, BillRules.IsPerPerson(period.Bill.Type)),
            BillRules.FormatMonth(period.Period),
            period.DueDate,
            period.AmountKurus,
            period.IsLocked,
            payments);
    }

    /// <summary>Kullanıcı adları gereken kimlikler: pay sahipleri ve işaretleyenler.</summary>
    public static IEnumerable<Guid> UserIds(IEnumerable<BillPeriod> periods) =>
        periods.SelectMany(p => p.Payments)
            .SelectMany(p => p.MarkedByUserId is { } marker ? [p.UserId, marker] : new[] { p.UserId });

    /// <summary>BILL-05: payları katılım sırasına göre yeniden yazar.</summary>
    public static void ApplyShares(BillPeriod period)
    {
        var ordered = period.Payments.OrderBy(p => p.Position).ToList();
        var shares = BillRules.Shares(period.AmountKurus, period.Bill.Type, ordered.Count);
        for (var i = 0; i < ordered.Count; i++) ordered[i].ShareKurus = shares[i];
    }
}

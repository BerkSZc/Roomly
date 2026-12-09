using Roomly.Api.Common.Results;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Bills.Dtos;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Bills;

/// <summary>
/// Aylık dönemler ve kişi bazlı ödemeler (spec 0009, BILL-04 ile BILL-08). Dönemler arka plan işi yerine
/// bulunulan ay listelenirken açılır (Sistem aktörü). Tutar ve ödeme değişiklikleri dönem satırı kilitliyken yapılır.
/// </summary>
public sealed class BillPeriodService(ISpaceRepository spaces, IBillRepository bills, IClock clock)
{
    public async Task<Result<IReadOnlyList<BillPeriodResponse>>> ListAsync(
        Guid groupId, Guid userId, DateOnly? month, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role) return GroupErrors.SpaceNotFound;

        var today = BillRules.Today(clock.UtcNow);
        var current = BillRules.MonthOf(today);
        var target = month ?? current;
        if (target > current) return Result<IReadOnlyList<BillPeriodResponse>>.Success([]);
        if (target == current) await OpenMissingPeriodsAsync(groupId, current, ct);

        var periods = await bills.ListPeriodsAsync(groupId, target, ct);
        var names = await bills.DisplayNamesAsync(BillMapper.UserIds(periods), ct);
        return Result<IReadOnlyList<BillPeriodResponse>>.Success(
            periods.Select(p => BillMapper.ToResponse(p, names, today, userId, role)).ToList());
    }

    public async Task<Result<BillPeriodResponse>> SetAmountAsync(
        Guid groupId, Guid periodId, Guid userId, long amountKurus, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role) return GroupErrors.SpaceNotFound;

        await using var transaction = await bills.BeginPeriodLockAsync(periodId, ct);
        if (await bills.FindPeriodAsync(groupId, periodId, ct) is not { } period) return BillErrors.PeriodNotFound;
        if (period.IsLocked) return BillErrors.PeriodLocked;

        period.AmountKurus = amountKurus;
        BillMapper.ApplyShares(period);
        await bills.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return await ToResponseAsync(period, userId, role, ct);
    }

    /// <summary>BILL-07: <paramref name="paid"/> true ise ödendi işaretler, false ise geri alır; ikisi de idempotent.</summary>
    public async Task<Result<BillPeriodResponse>> SetPaidAsync(
        Guid groupId, Guid periodId, Guid payerId, Guid userId, bool paid, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role) return GroupErrors.SpaceNotFound;

        await using var transaction = await bills.BeginPeriodLockAsync(periodId, ct);
        if (await bills.FindPeriodAsync(groupId, periodId, ct) is not { } period) return BillErrors.PeriodNotFound;
        if (period.Payments.SingleOrDefault(p => p.UserId == payerId) is not { } payment)
        {
            return BillErrors.PaymentNotFound;
        }

        if (!BillRules.CanTogglePayment(userId, role, payerId)) return BillErrors.PaymentForbidden;

        if (paid && payment.PaidAt is null)
        {
            if (payment.ShareKurus is null) return BillErrors.AmountMissing;
            payment.PaidAt = clock.UtcNow;
            payment.MarkedByUserId = userId;
        }
        else if (!paid)
        {
            payment.PaidAt = null;
            payment.MarkedByUserId = null;
        }

        await bills.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return await ToResponseAsync(period, userId, role, ct);
    }

    /// <summary>BILL-04: ilk ayı gelmiş her aktif tanım için bu ayın dönemini o anki üyelerle açar.</summary>
    private async Task OpenMissingPeriodsAsync(Guid groupId, DateOnly period, CancellationToken ct)
    {
        var missing = await bills.BillsMissingPeriodAsync(groupId, period, ct);
        if (missing.Count == 0) return;

        var members = await bills.MemberIdsAsync(groupId, ct);
        foreach (var bill in missing)
        {
            var shares = BillRules.Shares(bill.AmountKurus, bill.Type, members.Count);
            var row = new BillPeriod
            {
                Id = Guid.NewGuid(),
                BillId = bill.Id,
                Period = period,
                DueDate = BillRules.DueDate(period, bill.DueDay),
                AmountKurus = bill.AmountKurus,
                CreatedAt = clock.UtcNow,
            };
            row.Payments.AddRange(members.Select((memberId, i) => new BillPayment
            {
                PeriodId = row.Id,
                UserId = memberId,
                Position = i,
                ShareKurus = shares[i],
            }));
            await bills.TryAddPeriodAsync(row, ct);
        }
    }

    private async Task<BillPeriodResponse> ToResponseAsync(
        BillPeriod period, Guid userId, MembershipRole role, CancellationToken ct)
    {
        var names = await bills.DisplayNamesAsync(BillMapper.UserIds([period]), ct);
        return BillMapper.ToResponse(period, names, BillRules.Today(clock.UtcNow), userId, role);
    }
}

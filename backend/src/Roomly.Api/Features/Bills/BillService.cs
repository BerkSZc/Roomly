using Roomly.Api.Common.Results;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Bills.Dtos;
using Roomly.Api.Features.Groups;
using Roomly.Api.Features.Groups.Dtos;

namespace Roomly.Api.Features.Bills;

/// <summary>
/// Fatura tanımları (spec 0009, BILL-01 ile BILL-03, BILL-09). Ekleme, düzenleme ve silme yalnızca yöneticiye açık.
/// Hata önceliği: <c>SPACE_NOT_FOUND</c> → <c>BILL_FORBIDDEN</c> → <c>BILL_NOT_FOUND</c> → <c>BILL_TYPE_NOT_ALLOWED</c>.
/// </summary>
public sealed class BillService(ISpaceRepository spaces, IBillRepository bills, IClock clock)
{
    public async Task<Result<IReadOnlyList<BillResponse>>> ListAsync(Guid groupId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is null)
        {
            return GroupErrors.SpaceNotFound;
        }

        var list = await bills.ListActiveAsync(groupId, ct);
        return Result<IReadOnlyList<BillResponse>>.Success(list.Select(BillMapper.ToResponse).ToList());
    }

    public async Task<Result<BillResponse>> CreateAsync(
        Guid groupId, Guid userId, SaveBillRequest request, CancellationToken ct)
    {
        if (await AuthorizeAsync(groupId, userId, ct) is not { } space) return GroupErrors.SpaceNotFound;
        if (space.Role != MembershipRole.Admin) return BillErrors.ManageForbidden;
        if (!BillRules.IsAllowed(space.Type, request.Type!.Value)) return BillErrors.TypeNotAllowed;

        var now = clock.UtcNow;
        var bill = new Bill
        {
            Id = Guid.NewGuid(),
            GroupId = groupId,
            Name = request.Name!.Trim(),
            Type = request.Type.Value,
            AmountKurus = request.AmountKurus,
            DueDay = request.DueDay!.Value,
            FirstPeriod = BillRules.FirstPeriod(BillRules.Today(now), request.DueDay.Value),
            CreatedByUserId = userId,
            CreatedAt = now,
        };
        await bills.AddAsync(bill, ct);
        return BillMapper.ToResponse(bill);
    }

    public async Task<Result<BillResponse>> UpdateAsync(
        Guid groupId, Guid billId, Guid userId, SaveBillRequest request, CancellationToken ct)
    {
        if (await AuthorizeAsync(groupId, userId, ct) is not { } space) return GroupErrors.SpaceNotFound;
        if (space.Role != MembershipRole.Admin) return BillErrors.ManageForbidden;
        if (await bills.FindActiveAsync(groupId, billId, ct) is not { } bill) return BillErrors.BillNotFound;
        if (!BillRules.IsAllowed(space.Type, request.Type!.Value)) return BillErrors.TypeNotAllowed;

        bill.Name = request.Name!.Trim();
        bill.Type = request.Type.Value;
        bill.AmountKurus = request.AmountKurus;
        bill.DueDay = request.DueDay!.Value;

        // BILL-09: bulunulan ayın hiç ödenmemiş dönemi yeni tutar ve tarihle güncellenir.
        var current = BillRules.MonthOf(BillRules.Today(clock.UtcNow));
        if (await bills.FindPeriodOfBillAsync(bill.Id, current, ct) is { IsLocked: false } open)
        {
            open.AmountKurus = bill.AmountKurus;
            open.DueDate = BillRules.DueDate(current, bill.DueDay);
            BillMapper.ApplyShares(open);
        }

        await bills.SaveChangesAsync(ct);
        return BillMapper.ToResponse(bill);
    }

    public async Task<Result<Unit>> DeleteAsync(Guid groupId, Guid billId, Guid userId, CancellationToken ct)
    {
        if (await AuthorizeAsync(groupId, userId, ct) is not { } space) return GroupErrors.SpaceNotFound;
        if (space.Role != MembershipRole.Admin) return BillErrors.ManageForbidden;
        if (await bills.FindActiveAsync(groupId, billId, ct) is not { } bill) return BillErrors.BillNotFound;

        var now = clock.UtcNow;
        bill.ArchivedAt = now;

        // BILL-09: geçmiş kalır; bulunulan ayın hiç ödenmemiş dönemi silinir.
        var current = BillRules.MonthOf(BillRules.Today(now));
        if (await bills.FindPeriodOfBillAsync(bill.Id, current, ct) is { IsLocked: false } open)
        {
            bills.RemovePeriod(open);
        }

        await bills.SaveChangesAsync(ct);
        return Unit.Value;
    }

    private Task<SpaceDetails?> AuthorizeAsync(Guid groupId, Guid userId, CancellationToken ct) =>
        spaces.GetAsync(groupId, userId, ct);
}

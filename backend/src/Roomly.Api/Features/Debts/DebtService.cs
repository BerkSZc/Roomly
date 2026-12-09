using Roomly.Api.Common.Results;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Debts.Dtos;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Debts;

/// <summary>
/// Borç görüntüleme ve hesaplaşma (spec 0009). Her işlem önce istek sahibinin alandaki rolünü okur:
/// üye değilse <see cref="GroupErrors.SpaceNotFound"/> (DEBT-09). Durum geçişleri repository'de
/// koşullu <c>UPDATE</c> ile yazılır, kilit gerekmez.
/// </summary>
public sealed class DebtService(ISpaceRepository spaces, IDebtRepository debts, IClock clock)
{
    public async Task<Result<DebtOverviewResponse>> ListAsync(Guid groupId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        var list = await debts.ListAsync(groupId, ct);
        var decorated = list.Select(debt => DebtRules.Decorate(debt, userId, role)).ToList();
        var members = await debts.ListMembersAsync(groupId, userId, ct);
        return new DebtOverviewResponse(members, DebtRules.Balances(decorated, userId), decorated);
    }

    public async Task<Result<DebtResponse>> AddAsync(
        Guid groupId, Guid userId, AddDebtRequest request, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        var debtorId = request.DebtorUserId!.Value;
        var creditorId = request.CreditorUserId!.Value;
        if (debtorId != userId && creditorId != userId)
        {
            return DebtErrors.Forbidden;
        }

        var otherId = debtorId == userId ? creditorId : debtorId;
        if (await spaces.GetRoleAsync(groupId, otherId, ct) is null)
        {
            return DebtErrors.PartyNotMember;
        }

        var debt = new Debt
        {
            Id = Guid.NewGuid(),
            GroupId = groupId,
            DebtorUserId = debtorId,
            CreditorUserId = creditorId,
            Amount = request.Amount!.Value,
            Description = request.Description!.Trim(),
            CreatedByUserId = userId,
            CreatedAt = clock.UtcNow,
        };
        await debts.AddAsync(debt, ct);
        return await LoadAsync(groupId, debt.Id, userId, role, ct);
    }

    /// <summary>DEBT-04: borçlu ödediğini bildirir.</summary>
    public Task<Result<DebtResponse>> RequestSettlementAsync(
        Guid groupId, Guid debtId, Guid userId, CancellationToken ct) =>
        ApplyAsync(
            groupId, debtId, userId,
            (debt, id) => debt.Debtor.Id != id ? DebtErrors.Forbidden
                : debt.Status == DebtStatus.Settled ? DebtErrors.AlreadySettled
                : null,
            (now, token) => debts.RequestSettlementAsync(groupId, debtId, now, token), ct);

    /// <summary>DEBT-05: alacaklı borcu kapatır.</summary>
    public Task<Result<DebtResponse>> ConfirmAsync(
        Guid groupId, Guid debtId, Guid userId, CancellationToken ct) =>
        ApplyAsync(
            groupId, debtId, userId,
            (debt, id) => debt.Creditor.Id != id ? DebtErrors.Forbidden : null,
            (now, token) => debts.ConfirmAsync(groupId, debtId, now, token), ct);

    /// <summary>DEBT-06: alacaklı bildirimi reddeder, borç açık kalır.</summary>
    public Task<Result<DebtResponse>> RejectAsync(
        Guid groupId, Guid debtId, Guid userId, CancellationToken ct) =>
        ApplyAsync(
            groupId, debtId, userId,
            (debt, id) => debt.Creditor.Id != id ? DebtErrors.Forbidden
                : debt.Status == DebtStatus.Settled ? DebtErrors.AlreadySettled
                : debt.Status == DebtStatus.Open ? DebtErrors.NotPending
                : null,
            (_, token) => debts.RejectAsync(groupId, debtId, token), ct);

    /// <summary>DEBT-07: kaydı açan ya da yönetici siler; kapanmış borç silinemez.</summary>
    public async Task<Result<Unit>> DeleteAsync(Guid groupId, Guid debtId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        var debt = await debts.FindAsync(groupId, debtId, ct);
        if (debt is null)
        {
            return DebtErrors.NotFound;
        }

        var status = DebtRules.StatusOf(debt.SettlementRequestedAt, debt.SettledAt);
        if (debt.CreatedBy.Id != userId && role != MembershipRole.Admin)
        {
            return DebtErrors.Forbidden;
        }

        if (status == DebtStatus.Settled)
        {
            return DebtErrors.AlreadySettled;
        }

        return await debts.DeleteAsync(groupId, debtId, ct) ? Unit.Value : DebtErrors.AlreadySettled;
    }

    /// <summary>Üyelik, varlık ve yetki kontrolünden sonra geçişi yazar ve güncel borcu döner.</summary>
    private async Task<Result<DebtResponse>> ApplyAsync(
        Guid groupId,
        Guid debtId,
        Guid userId,
        Func<DebtResponse, Guid, Error?> guard,
        Func<DateTimeOffset, CancellationToken, Task> apply,
        CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        var loaded = await LoadAsync(groupId, debtId, userId, role, ct);
        if (!loaded.IsSuccess)
        {
            return loaded;
        }

        if (guard(loaded.Value, userId) is { } error)
        {
            return error;
        }

        await apply(clock.UtcNow, ct);
        return await LoadAsync(groupId, debtId, userId, role, ct);
    }

    private async Task<Result<DebtResponse>> LoadAsync(
        Guid groupId, Guid debtId, Guid userId, MembershipRole role, CancellationToken ct)
    {
        var debt = await debts.FindAsync(groupId, debtId, ct);
        return debt is null ? DebtErrors.NotFound : DebtRules.Decorate(debt, userId, role);
    }
}

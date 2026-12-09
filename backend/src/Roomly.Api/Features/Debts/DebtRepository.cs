using Microsoft.EntityFrameworkCore;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Debts.Dtos;
using Roomly.Api.Features.Groups;
using Roomly.Api.Infrastructure.Persistence;

namespace Roomly.Api.Features.Debts;

public interface IDebtRepository
{
    /// <summary>DEBT-01 sırasıyla: önce kapanmamışlar (yeniden eskiye), sonra kapanmışlar.</summary>
    Task<List<DebtResponse>> ListAsync(Guid groupId, CancellationToken ct);

    /// <summary>Alanın diğer üyeleri (istek sahibi hariç), ada göre sıralı (DEBT-01).</summary>
    Task<List<DebtPerson>> ListMembersAsync(Guid groupId, Guid excludeUserId, CancellationToken ct);

    Task<DebtResponse?> FindAsync(Guid groupId, Guid debtId, CancellationToken ct);

    Task AddAsync(Debt debt, CancellationToken ct);

    /// <summary>Yalnızca açık borçta yazar; ilk bildirim zamanı korunur (DEBT-04).</summary>
    Task RequestSettlementAsync(Guid groupId, Guid debtId, DateTimeOffset now, CancellationToken ct);

    /// <summary>Yalnızca kapanmamış borçta yazar; yarışta tek kapanış zamanı kalır (DEBT-05).</summary>
    Task ConfirmAsync(Guid groupId, Guid debtId, DateTimeOffset now, CancellationToken ct);

    /// <summary>Bekleyen bildirimi geri alır; kapanmış borca dokunmaz (DEBT-06).</summary>
    Task RejectAsync(Guid groupId, Guid debtId, CancellationToken ct);

    /// <summary>Silinen satır yoksa <c>false</c>; kapanmış borç silinmez (DEBT-07).</summary>
    Task<bool> DeleteAsync(Guid groupId, Guid debtId, CancellationToken ct);
}

public sealed class DebtRepository(AppDbContext db) : IDebtRepository
{
    public async Task<List<DebtResponse>> ListAsync(Guid groupId, CancellationToken ct)
    {
        var debts = await Project(Debts(groupId)).ToListAsync(ct);
        return debts
            .OrderBy(d => d.SettledAt is not null)
            .ThenByDescending(d => d.SettledAt)
            .ThenByDescending(d => d.CreatedAt)
            .ThenBy(d => d.Id)
            .ToList();
    }

    public Task<List<DebtPerson>> ListMembersAsync(Guid groupId, Guid excludeUserId, CancellationToken ct) =>
        (from membership in db.Set<GroupMembership>()
         join user in db.Set<AppUser>() on membership.UserId equals user.Id
         where membership.GroupId == groupId && membership.UserId != excludeUserId
         orderby user.DisplayName, user.Id
         select new DebtPerson(user.Id, user.DisplayName))
        .ToListAsync(ct);

    public Task<DebtResponse?> FindAsync(Guid groupId, Guid debtId, CancellationToken ct) =>
        Project(Debts(groupId).Where(d => d.Id == debtId)).SingleOrDefaultAsync(ct);

    public async Task AddAsync(Debt debt, CancellationToken ct)
    {
        db.Add(debt);
        await db.SaveChangesAsync(ct);
    }

    public Task RequestSettlementAsync(Guid groupId, Guid debtId, DateTimeOffset now, CancellationToken ct) =>
        Debts(groupId)
            .Where(d => d.Id == debtId && d.SettledAt == null && d.SettlementRequestedAt == null)
            .ExecuteUpdateAsync(setters => setters.SetProperty(d => d.SettlementRequestedAt, now), ct);

    public Task ConfirmAsync(Guid groupId, Guid debtId, DateTimeOffset now, CancellationToken ct) =>
        Debts(groupId)
            .Where(d => d.Id == debtId && d.SettledAt == null)
            .ExecuteUpdateAsync(setters => setters.SetProperty(d => d.SettledAt, now), ct);

    public Task RejectAsync(Guid groupId, Guid debtId, CancellationToken ct) =>
        Debts(groupId)
            .Where(d => d.Id == debtId && d.SettledAt == null)
            .ExecuteUpdateAsync(setters => setters.SetProperty(d => d.SettlementRequestedAt, (DateTimeOffset?)null), ct);

    public async Task<bool> DeleteAsync(Guid groupId, Guid debtId, CancellationToken ct) =>
        await Debts(groupId).Where(d => d.Id == debtId && d.SettledAt == null).ExecuteDeleteAsync(ct) > 0;

    private IQueryable<Debt> Debts(Guid groupId) =>
        db.Set<Debt>().Where(d => d.GroupId == groupId);

    /// <summary>Tarafların adını ekler; durum ve yetkiler <see cref="DebtRules.Decorate"/> ile hesaplanır.</summary>
    private IQueryable<DebtResponse> Project(IQueryable<Debt> debts) =>
        from debt in debts
        join debtor in db.Set<AppUser>() on debt.DebtorUserId equals debtor.Id
        join creditor in db.Set<AppUser>() on debt.CreditorUserId equals creditor.Id
        join creator in db.Set<AppUser>() on debt.CreatedByUserId equals creator.Id
        select new DebtResponse(
            debt.Id,
            debt.Amount,
            debt.Description,
            DebtStatus.Open,
            new DebtPerson(debtor.Id, debtor.DisplayName),
            new DebtPerson(creditor.Id, creditor.DisplayName),
            new DebtPerson(creator.Id, creator.DisplayName),
            debt.CreatedAt,
            debt.SettlementRequestedAt,
            debt.SettledAt,
            false,
            false,
            false,
            false);
}

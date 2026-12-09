using Microsoft.EntityFrameworkCore;
using Roomly.Api.Features.Auth;
using Roomly.Api.Infrastructure.Persistence;

namespace Roomly.Api.Features.Expenses;

public interface IExpenseRepository
{
    /// <summary>Alanın giderleri, en yeni başta; paylar yüklü.</summary>
    Task<List<Expense>> ListAsync(Guid groupId, CancellationToken ct);

    /// <summary>Takip edilen gider; paylar yüklü.</summary>
    Task<Expense?> FindAsync(Guid groupId, Guid expenseId, CancellationToken ct);

    Task AddAsync(Expense expense, CancellationToken ct);

    void Remove(Expense expense);

    Task SaveChangesAsync(CancellationToken ct);

    Task<Dictionary<Guid, string>> DisplayNamesAsync(IEnumerable<Guid> userIds, CancellationToken ct);
}

public sealed class ExpenseRepository(AppDbContext db) : IExpenseRepository
{
    public Task<List<Expense>> ListAsync(Guid groupId, CancellationToken ct) =>
        db.Set<Expense>().AsNoTracking().Include(e => e.Shares)
            .Where(e => e.GroupId == groupId)
            .OrderByDescending(e => e.CreatedAt).ThenByDescending(e => e.Id)
            .ToListAsync(ct);

    public Task<Expense?> FindAsync(Guid groupId, Guid expenseId, CancellationToken ct) =>
        db.Set<Expense>().Include(e => e.Shares)
            .SingleOrDefaultAsync(e => e.GroupId == groupId && e.Id == expenseId, ct);

    public async Task AddAsync(Expense expense, CancellationToken ct)
    {
        db.Add(expense);
        await db.SaveChangesAsync(ct);
    }

    public void Remove(Expense expense) => db.Remove(expense);

    public Task SaveChangesAsync(CancellationToken ct) => db.SaveChangesAsync(ct);

    public async Task<Dictionary<Guid, string>> DisplayNamesAsync(IEnumerable<Guid> userIds, CancellationToken ct)
    {
        var ids = userIds.Distinct().ToList();
        return await db.Set<AppUser>().Where(u => ids.Contains(u.Id))
            .ToDictionaryAsync(u => u.Id, u => u.DisplayName, ct);
    }
}

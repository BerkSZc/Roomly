using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Npgsql;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Groups;
using Roomly.Api.Infrastructure.Persistence;

namespace Roomly.Api.Features.Bills;

public interface IBillRepository
{
    Task<List<Bill>> ListActiveAsync(Guid groupId, CancellationToken ct);

    /// <summary>Takip edilen, arşivlenmemiş tanım.</summary>
    Task<Bill?> FindActiveAsync(Guid groupId, Guid billId, CancellationToken ct);

    Task AddAsync(Bill bill, CancellationToken ct);

    Task SaveChangesAsync(CancellationToken ct);

    /// <summary>Üyeler katılım sırasıyla (<c>joined_at</c>, <c>user_id</c>), BILL-05.</summary>
    Task<List<Guid>> MemberIdsAsync(Guid groupId, CancellationToken ct);

    /// <summary>İlk ayı gelmiş, arşivlenmemiş ve bu ay dönemi olmayan tanımlar (BILL-04).</summary>
    Task<List<Bill>> BillsMissingPeriodAsync(Guid groupId, DateOnly period, CancellationToken ct);

    /// <summary>Aynı tanım ve ay için dönem zaten varsa (eşzamanlı istek) <c>false</c>.</summary>
    Task<bool> TryAddPeriodAsync(BillPeriod period, CancellationToken ct);

    /// <summary>Transaction açar ve dönem satırını <c>FOR UPDATE</c> ile kilitler.</summary>
    Task<IDbContextTransaction> BeginPeriodLockAsync(Guid periodId, CancellationToken ct);

    /// <summary>Takip edilen dönem; tanımı ve payları yüklü.</summary>
    Task<BillPeriod?> FindPeriodAsync(Guid groupId, Guid periodId, CancellationToken ct);

    Task<BillPeriod?> FindPeriodOfBillAsync(Guid billId, DateOnly period, CancellationToken ct);

    void RemovePeriod(BillPeriod period);

    /// <summary>Ayın dönemleri; son ödeme tarihine, sonra ada göre.</summary>
    Task<List<BillPeriod>> ListPeriodsAsync(Guid groupId, DateOnly period, CancellationToken ct);

    Task<Dictionary<Guid, string>> DisplayNamesAsync(IEnumerable<Guid> userIds, CancellationToken ct);
}

public sealed class BillRepository(AppDbContext db) : IBillRepository
{
    public Task<List<Bill>> ListActiveAsync(Guid groupId, CancellationToken ct) =>
        Active(groupId).AsNoTracking().OrderBy(b => b.DueDay).ThenBy(b => b.Name).ToListAsync(ct);

    public Task<Bill?> FindActiveAsync(Guid groupId, Guid billId, CancellationToken ct) =>
        Active(groupId).SingleOrDefaultAsync(b => b.Id == billId, ct);

    public async Task AddAsync(Bill bill, CancellationToken ct)
    {
        db.Add(bill);
        await db.SaveChangesAsync(ct);
    }

    public Task SaveChangesAsync(CancellationToken ct) => db.SaveChangesAsync(ct);

    public Task<List<Guid>> MemberIdsAsync(Guid groupId, CancellationToken ct) =>
        db.Set<GroupMembership>().Where(m => m.GroupId == groupId)
            .OrderBy(m => m.JoinedAt).ThenBy(m => m.UserId)
            .Select(m => m.UserId).ToListAsync(ct);

    public Task<List<Bill>> BillsMissingPeriodAsync(Guid groupId, DateOnly period, CancellationToken ct) =>
        Active(groupId).AsNoTracking()
            .Where(b => b.FirstPeriod <= period
                && !db.Set<BillPeriod>().Any(p => p.BillId == b.Id && p.Period == period))
            .ToListAsync(ct);

    public async Task<bool> TryAddPeriodAsync(BillPeriod period, CancellationToken ct)
    {
        db.Add(period);
        try
        {
            await db.SaveChangesAsync(ct);
            return true;
        }
        catch (DbUpdateException ex) when (ex.InnerException is PostgresException
        {
            SqlState: PostgresErrorCodes.UniqueViolation,
            ConstraintName: BillsDbNames.PeriodsBillIdPeriodUnique,
        })
        {
            foreach (var payment in period.Payments.ToList()) db.Entry(payment).State = EntityState.Detached;
            db.Entry(period).State = EntityState.Detached;
            return false;
        }
    }

    public async Task<IDbContextTransaction> BeginPeriodLockAsync(Guid periodId, CancellationToken ct)
    {
        var transaction = await db.Database.BeginTransactionAsync(ct);
        await db.Database.ExecuteSqlInterpolatedAsync(
            $"SELECT 1 FROM bill_periods WHERE id = {periodId} FOR UPDATE", ct);
        return transaction;
    }

    public Task<BillPeriod?> FindPeriodAsync(Guid groupId, Guid periodId, CancellationToken ct) =>
        Periods(groupId).SingleOrDefaultAsync(p => p.Id == periodId, ct);

    public Task<BillPeriod?> FindPeriodOfBillAsync(Guid billId, DateOnly period, CancellationToken ct) =>
        db.Set<BillPeriod>().Include(p => p.Bill).Include(p => p.Payments)
            .SingleOrDefaultAsync(p => p.BillId == billId && p.Period == period, ct);

    public void RemovePeriod(BillPeriod period) => db.Remove(period);

    public Task<List<BillPeriod>> ListPeriodsAsync(Guid groupId, DateOnly period, CancellationToken ct) =>
        Periods(groupId).AsNoTracking().Where(p => p.Period == period)
            .OrderBy(p => p.DueDate).ThenBy(p => p.Bill.Name).ThenBy(p => p.Id)
            .ToListAsync(ct);

    public async Task<Dictionary<Guid, string>> DisplayNamesAsync(IEnumerable<Guid> userIds, CancellationToken ct)
    {
        var ids = userIds.Distinct().ToList();
        return await db.Set<AppUser>().Where(u => ids.Contains(u.Id))
            .ToDictionaryAsync(u => u.Id, u => u.DisplayName, ct);
    }

    private IQueryable<Bill> Active(Guid groupId) =>
        db.Set<Bill>().Where(b => b.GroupId == groupId && b.ArchivedAt == null);

    private IQueryable<BillPeriod> Periods(Guid groupId) =>
        db.Set<BillPeriod>().Include(p => p.Bill).Include(p => p.Payments)
            .Where(p => p.Bill.GroupId == groupId);
}

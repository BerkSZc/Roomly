using Microsoft.EntityFrameworkCore;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Shopping.Dtos;
using Roomly.Api.Infrastructure.Persistence;

namespace Roomly.Api.Features.Shopping;

public interface IShoppingRepository
{
    /// <summary>SHOP-01 sırasıyla: önce alınmamışlar (eskiden yeniye), sonra alınanlar (yeniden eskiye).</summary>
    Task<List<ShoppingItemResponse>> ListAsync(Guid groupId, CancellationToken ct);

    Task<ShoppingItemResponse?> FindAsync(Guid groupId, Guid itemId, CancellationToken ct);

    Task AddAsync(ShoppingItem item, CancellationToken ct);

    /// <summary>Yalnızca henüz alınmamışsa yazar; yarışta ilk alıcı kalır (SHOP-04).</summary>
    Task MarkBoughtAsync(Guid groupId, Guid itemId, Guid userId, DateTimeOffset now, CancellationToken ct);

    Task UnmarkBoughtAsync(Guid groupId, Guid itemId, CancellationToken ct);

    /// <summary>Silinen satır yoksa <c>false</c>.</summary>
    Task<bool> DeleteAsync(Guid groupId, Guid itemId, CancellationToken ct);
}

public sealed class ShoppingRepository(AppDbContext db) : IShoppingRepository
{
    public async Task<List<ShoppingItemResponse>> ListAsync(Guid groupId, CancellationToken ct)
    {
        var items = await Project(Items(groupId)).ToListAsync(ct);
        return items
            .OrderBy(i => i.BoughtAt is not null)
            .ThenByDescending(i => i.BoughtAt)
            .ThenBy(i => i.AddedAt)
            .ThenBy(i => i.Id)
            .ToList();
    }

    public Task<ShoppingItemResponse?> FindAsync(Guid groupId, Guid itemId, CancellationToken ct) =>
        Project(Items(groupId).Where(i => i.Id == itemId)).SingleOrDefaultAsync(ct);

    public async Task AddAsync(ShoppingItem item, CancellationToken ct)
    {
        db.Add(item);
        await db.SaveChangesAsync(ct);
    }

    public Task MarkBoughtAsync(Guid groupId, Guid itemId, Guid userId, DateTimeOffset now, CancellationToken ct) =>
        Items(groupId).Where(i => i.Id == itemId && i.BoughtAt == null)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(i => i.BoughtByUserId, userId)
                .SetProperty(i => i.BoughtAt, now), ct);

    public Task UnmarkBoughtAsync(Guid groupId, Guid itemId, CancellationToken ct) =>
        Items(groupId).Where(i => i.Id == itemId)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(i => i.BoughtByUserId, (Guid?)null)
                .SetProperty(i => i.BoughtAt, (DateTimeOffset?)null), ct);

    public async Task<bool> DeleteAsync(Guid groupId, Guid itemId, CancellationToken ct) =>
        await Items(groupId).Where(i => i.Id == itemId).ExecuteDeleteAsync(ct) > 0;

    private IQueryable<ShoppingItem> Items(Guid groupId) =>
        db.Set<ShoppingItem>().Where(i => i.GroupId == groupId);

    /// <summary>Ekleyen ve alan kullanıcının adını ekler; <c>CanDelete</c> serviste hesaplanır.</summary>
    private IQueryable<ShoppingItemResponse> Project(IQueryable<ShoppingItem> items) =>
        from item in items
        join added in db.Set<AppUser>() on item.AddedByUserId equals added.Id
        join bought in db.Set<AppUser>() on item.BoughtByUserId equals (Guid?)bought.Id into buyers
        from bought in buyers.DefaultIfEmpty()
        select new ShoppingItemResponse(
            item.Id,
            item.Name,
            item.Quantity,
            new ShoppingUser(added.Id, added.DisplayName),
            item.AddedAt,
            bought == null ? null : new ShoppingUser(bought.Id, bought.DisplayName),
            item.BoughtAt,
            false);
}

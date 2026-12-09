using Roomly.Api.Common.Results;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Groups;
using Roomly.Api.Features.Shopping.Dtos;

namespace Roomly.Api.Features.Shopping;

/// <summary>
/// Ortak alışveriş listesi (spec 0007). Her işlem önce istek sahibinin alandaki rolünü okur:
/// üye değilse <see cref="GroupErrors.SpaceNotFound"/> (SHOP-07).
/// </summary>
public sealed class ShoppingService(ISpaceRepository spaces, IShoppingRepository items, IClock clock)
{
    public async Task<Result<IReadOnlyList<ShoppingItemResponse>>> ListAsync(
        Guid groupId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        var list = await items.ListAsync(groupId, ct);
        return Result<IReadOnlyList<ShoppingItemResponse>>.Success(
            list.Select(item => WithPermission(item, userId, role)).ToList());
    }

    public async Task<Result<ShoppingItemResponse>> AddAsync(
        Guid groupId, Guid userId, string name, string? quantity, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        var item = new ShoppingItem
        {
            Id = Guid.NewGuid(),
            GroupId = groupId,
            Name = name.Trim(),
            Quantity = string.IsNullOrWhiteSpace(quantity) ? null : quantity.Trim(),
            AddedByUserId = userId,
            AddedAt = clock.UtcNow,
        };
        await items.AddAsync(item, ct);
        return await FindAsync(groupId, item.Id, userId, role, ct);
    }

    public async Task<Result<ShoppingItemResponse>> MarkBoughtAsync(
        Guid groupId, Guid itemId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        await items.MarkBoughtAsync(groupId, itemId, userId, clock.UtcNow, ct);
        return await FindAsync(groupId, itemId, userId, role, ct);
    }

    public async Task<Result<ShoppingItemResponse>> UnmarkBoughtAsync(
        Guid groupId, Guid itemId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        await items.UnmarkBoughtAsync(groupId, itemId, ct);
        return await FindAsync(groupId, itemId, userId, role, ct);
    }

    public async Task<Result<Unit>> DeleteAsync(Guid groupId, Guid itemId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role)
        {
            return GroupErrors.SpaceNotFound;
        }

        var item = await items.FindAsync(groupId, itemId, ct);
        if (item is null)
        {
            return ShoppingErrors.ItemNotFound;
        }

        if (!ShoppingRules.CanDelete(userId, role, item.AddedBy.Id))
        {
            return ShoppingErrors.Forbidden;
        }

        return await items.DeleteAsync(groupId, itemId, ct) ? Unit.Value : ShoppingErrors.ItemNotFound;
    }

    private async Task<Result<ShoppingItemResponse>> FindAsync(
        Guid groupId, Guid itemId, Guid userId, MembershipRole role, CancellationToken ct)
    {
        var item = await items.FindAsync(groupId, itemId, ct);
        return item is null ? ShoppingErrors.ItemNotFound : WithPermission(item, userId, role);
    }

    private static ShoppingItemResponse WithPermission(ShoppingItemResponse item, Guid userId, MembershipRole role) =>
        item with { CanDelete = ShoppingRules.CanDelete(userId, role, item.AddedBy.Id) };
}

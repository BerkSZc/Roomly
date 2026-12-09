namespace Roomly.Api.Features.Shopping.Dtos;

public sealed record AddShoppingItemRequest(string? Name, string? Quantity);

public sealed record ShoppingUser(Guid Id, string DisplayName);

public sealed record ShoppingItemResponse(
    Guid Id,
    string Name,
    string? Quantity,
    ShoppingUser AddedBy,
    DateTimeOffset AddedAt,
    ShoppingUser? BoughtBy,
    DateTimeOffset? BoughtAt,
    bool CanDelete);

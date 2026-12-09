namespace Roomly.Api.Features.Shopping;

/// <summary>
/// Alanın ortak alışveriş listesindeki bir ürün (spec 0007). Alındı bilgisi aynı satırdadır:
/// <see cref="BoughtByUserId"/> ve <see cref="BoughtAt"/> ya ikisi dolu ya ikisi boştur.
/// </summary>
public sealed class ShoppingItem
{
    public const int NameMaxLength = 100;
    public const int QuantityMaxLength = 50;

    public Guid Id { get; set; }

    public required Guid GroupId { get; set; }

    public required string Name { get; set; }

    public string? Quantity { get; set; }

    public required Guid AddedByUserId { get; set; }

    public required DateTimeOffset AddedAt { get; set; }

    public Guid? BoughtByUserId { get; set; }

    public DateTimeOffset? BoughtAt { get; set; }
}

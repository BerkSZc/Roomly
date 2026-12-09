using Roomly.Api.Common.Results;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Shopping;

/// <summary>Alışveriş listesi hata kodları (spec 0007). Üye olmayana <see cref="GroupErrors.SpaceNotFound"/> döner.</summary>
public static class ShoppingErrors
{
    public const string ItemNotFoundCode = "SHOPPING_ITEM_NOT_FOUND";
    public const string ForbiddenCode = "SHOPPING_FORBIDDEN";

    public static readonly Error ItemNotFound = new(
        ItemNotFoundCode, "Ürün bulunamadı.", StatusCodes.Status404NotFound);

    public static readonly Error Forbidden = new(
        ForbiddenCode, "Bu ürünü yalnızca ekleyen kişi ya da yönetici silebilir.", StatusCodes.Status403Forbidden);
}

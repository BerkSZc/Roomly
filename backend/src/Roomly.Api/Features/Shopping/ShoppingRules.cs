using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Shopping;

/// <summary>Silme yetkisi (SHOP-06): ürünü ekleyen ya da alanın yöneticisi.</summary>
public static class ShoppingRules
{
    public static bool CanDelete(Guid userId, MembershipRole role, Guid addedByUserId) =>
        role == MembershipRole.Admin || addedByUserId == userId;
}

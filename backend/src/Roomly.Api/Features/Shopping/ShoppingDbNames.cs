namespace Roomly.Api.Features.Shopping;

/// <summary>Shopping tablolarındaki adlı index ve kısıtlar (spec 0007, Veri).</summary>
public static class ShoppingDbNames
{
    public const string ItemsTable = "shopping_items";

    public const string ItemsBoughtPair = "ck_shopping_items_bought_pair";
    public const string ItemsGroupIdAddedAtIndex = "ix_shopping_items_group_id_added_at";
}

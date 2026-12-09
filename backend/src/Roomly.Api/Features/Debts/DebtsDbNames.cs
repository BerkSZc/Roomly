namespace Roomly.Api.Features.Debts;

/// <summary>Debts tablosundaki adlı index ve kısıtlar (spec 0009, Veri).</summary>
public static class DebtsDbNames
{
    public const string DebtsTable = "debts";

    public const string DebtsAmountPositive = "ck_debts_amount_positive";
    public const string DebtsPartiesDiffer = "ck_debts_parties_differ";
    public const string DebtsGroupIdCreatedAtIndex = "ix_debts_group_id_created_at";
}

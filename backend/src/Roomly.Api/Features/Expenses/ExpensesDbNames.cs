namespace Roomly.Api.Features.Expenses;

/// <summary>Expenses tablolarındaki adlı index ve kısıtlar.</summary>
public static class ExpensesDbNames
{
    public const string ExpensesTable = "expenses";
    public const string SharesTable = "expense_shares";

    public const string ExpensesGroupIdCreatedAtIndex = "ix_expenses_group_id_created_at";
    public const string ExpensesAmountPositive = "ck_expenses_amount_positive";
    public const string SharesAmountNonNegative = "ck_expense_shares_amount_non_negative";
    public const string SharesPercentRange = "ck_expense_shares_percent_range";
}

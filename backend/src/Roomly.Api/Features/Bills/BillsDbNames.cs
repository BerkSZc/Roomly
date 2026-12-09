namespace Roomly.Api.Features.Bills;

/// <summary>Bills tablolarındaki adlı index ve kısıtlar (spec 0009, Veri).</summary>
public static class BillsDbNames
{
    public const string BillsTable = "bills";
    public const string PeriodsTable = "bill_periods";
    public const string PaymentsTable = "bill_payments";

    public const string BillsGroupIdIndex = "ix_bills_group_id";
    public const string BillsDueDay = "ck_bills_due_day";
    public const string BillsAmountPositive = "ck_bills_amount_positive";
    public const string PeriodsBillIdPeriodUnique = "ux_bill_periods_bill_id_period";
    public const string PeriodsAmountPositive = "ck_bill_periods_amount_positive";
    public const string PaymentsPaidPair = "ck_bill_payments_paid_pair";
}

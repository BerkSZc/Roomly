namespace Roomly.Api.Features.Bills;

/// <summary>Tanım türü (spec 0009, BILL-02). Metin olarak saklanır, en fazla 10 karakter.</summary>
public enum BillType
{
    Kira,
    Aidat,
    Elektrik,
    Su,
    Dogalgaz,
    Internet,
    Diger,
}

/// <summary>Kişi payının durumu (BILL-08); saklanmaz, tarihten hesaplanır.</summary>
public enum BillPaymentStatus
{
    Pending,
    Overdue,
    Paid,
}

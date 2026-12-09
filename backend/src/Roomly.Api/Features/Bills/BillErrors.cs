using Roomly.Api.Common.Results;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Bills;

/// <summary>UC6 hata kodları (spec 0009). Üye olmayana <see cref="GroupErrors.SpaceNotFound"/> döner.</summary>
public static class BillErrors
{
    public const string BillNotFoundCode = "BILL_NOT_FOUND";
    public const string PeriodNotFoundCode = "BILL_PERIOD_NOT_FOUND";
    public const string PaymentNotFoundCode = "BILL_PAYMENT_NOT_FOUND";
    public const string ForbiddenCode = "BILL_FORBIDDEN";
    public const string TypeNotAllowedCode = "BILL_TYPE_NOT_ALLOWED";
    public const string AmountMissingCode = "BILL_AMOUNT_MISSING";
    public const string PeriodLockedCode = "BILL_PERIOD_LOCKED";

    public static readonly Error BillNotFound = new(
        BillNotFoundCode, "Fatura bulunamadı.", StatusCodes.Status404NotFound);

    public static readonly Error PeriodNotFound = new(
        PeriodNotFoundCode, "Fatura dönemi bulunamadı.", StatusCodes.Status404NotFound);

    public static readonly Error PaymentNotFound = new(
        PaymentNotFoundCode, "Bu kişinin bu dönemde payı yok.", StatusCodes.Status404NotFound);

    public static readonly Error ManageForbidden = new(
        ForbiddenCode, "Faturaları yalnızca yönetici ekleyip düzenleyebilir.", StatusCodes.Status403Forbidden);

    public static readonly Error PaymentForbidden = new(
        ForbiddenCode, "Başkasının ödemesini yalnızca yönetici işaretleyebilir.", StatusCodes.Status403Forbidden);

    public static readonly Error TypeNotAllowed = new(
        TypeNotAllowedCode, "Bu fatura türü bu yaşam alanı için kullanılamaz.");

    public static readonly Error AmountMissing = Error.Conflict(
        AmountMissingCode, "Önce bu ayın tutarını girin.");

    public static readonly Error PeriodLocked = Error.Conflict(
        PeriodLockedCode, "Ödeme yapılmış dönemin tutarı değiştirilemez.");
}

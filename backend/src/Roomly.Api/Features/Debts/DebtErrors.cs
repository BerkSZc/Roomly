using Roomly.Api.Common.Results;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Debts;

/// <summary>
/// Borç hata kodları (spec 0009). Üye olmayana <see cref="GroupErrors.SpaceNotFound"/> döner.
/// Öncelik: <c>VALIDATION_FAILED</c> → <c>SPACE_NOT_FOUND</c> → <c>DEBT_NOT_FOUND</c> →
/// <c>DEBT_FORBIDDEN</c> → <c>DEBT_ALREADY_SETTLED</c> / <c>DEBT_NOT_PENDING</c>.
/// </summary>
public static class DebtErrors
{
    public const string NotFoundCode = "DEBT_NOT_FOUND";
    public const string ForbiddenCode = "DEBT_FORBIDDEN";
    public const string AlreadySettledCode = "DEBT_ALREADY_SETTLED";
    public const string NotPendingCode = "DEBT_NOT_PENDING";
    public const string PartyNotMemberCode = "DEBT_PARTY_NOT_MEMBER";

    public static readonly Error NotFound = new(
        NotFoundCode, "Borç kaydı bulunamadı.", StatusCodes.Status404NotFound);

    public static readonly Error Forbidden = new(
        ForbiddenCode, "Bu işlem için yetkin yok.", StatusCodes.Status403Forbidden);

    public static readonly Error AlreadySettled = Error.Conflict(
        AlreadySettledCode, "Bu borç kapanmış; artık değiştirilemez.");

    public static readonly Error NotPending = Error.Conflict(
        NotPendingCode, "Bu borç için bekleyen bir ödeme bildirimi yok.");

    public static readonly Error PartyNotMember = new(
        PartyNotMemberCode, "Seçilen kişi bu yaşam alanının üyesi değil.");
}

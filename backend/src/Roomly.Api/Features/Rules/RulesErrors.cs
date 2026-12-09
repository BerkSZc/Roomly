using Roomly.Api.Common.Results;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Rules;

/// <summary>
/// Kural oylaması hata kodları (spec 0008). Üye olmayana <see cref="GroupErrors.SpaceNotFound"/> döner.
/// Öncelik: <c>SPACE_NOT_FOUND</c> → <c>RULE_NOT_FOUND</c> → <c>RULE_NOT_PENDING</c> → <c>ALREADY_VOTED</c>.
/// </summary>
public static class RulesErrors
{
    public const string RuleNotFoundCode = "RULE_NOT_FOUND";
    public const string RuleNotPendingCode = "RULE_NOT_PENDING";
    public const string AlreadyVotedCode = "ALREADY_VOTED";

    public static readonly Error RuleNotFound = new(
        RuleNotFoundCode, "Kural önerisi bulunamadı.", StatusCodes.Status404NotFound);

    public static readonly Error RuleNotPending = Error.Conflict(
        RuleNotPendingCode, "Bu önerinin oylaması sonuçlandı.");

    public static readonly Error AlreadyVoted = Error.Conflict(
        AlreadyVotedCode, "Bu öneriye zaten oy verdin.");
}

using Roomly.Api.Common.Results;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Expenses;

/// <summary>UC4 hata kodları. Üye olmayana <see cref="GroupErrors.SpaceNotFound"/> döner.</summary>
public static class ExpenseErrors
{
    public const string NotFoundCode = "EXPENSE_NOT_FOUND";
    public const string ForbiddenCode = "EXPENSE_FORBIDDEN";
    public const string InvalidSplitCode = "INVALID_SPLIT";

    public static readonly Error NotFound = new(
        NotFoundCode, "Gider bulunamadı.", StatusCodes.Status404NotFound);

    public static readonly Error Forbidden = new(
        ForbiddenCode, "Gideri yalnızca ekleyen kişi ya da yönetici düzenleyebilir veya silebilir.",
        StatusCodes.Status403Forbidden);

    public static Error InvalidSplit(string message) => new(InvalidSplitCode, message);
}

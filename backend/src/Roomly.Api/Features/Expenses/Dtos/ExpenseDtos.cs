using System.Text.Json;
using System.Text.Json.Serialization;

namespace Roomly.Api.Features.Expenses.Dtos;

/// <summary>
/// İstek. Enum'lar büyük/küçük harf duyarsız okunur (<c>market</c> ya da <c>Market</c>).
/// <see cref="Shares"/>, istemcinin bölüşüm kurallarına göre hesapladığı paylardır; sunucu yeniden doğrular.
/// </summary>
public sealed record SaveExpenseRequest(
    string? Description,
    ExpenseCategory? Category,
    long? AmountKurus,
    SplitType? SplitType,
    IReadOnlyList<ExpenseShareRequest>? Shares);

public sealed record ExpenseShareRequest(Guid? UserId, long? AmountKurus, int? PercentBp);

public sealed record ExpenseResponse(
    Guid Id,
    string Description,
    [property: JsonConverter(typeof(CamelCaseEnumConverter<ExpenseCategory>))] ExpenseCategory Category,
    long AmountKurus,
    [property: JsonConverter(typeof(CamelCaseEnumConverter<SplitType>))] SplitType SplitType,
    Guid PaidById,
    string PaidByName,
    DateTimeOffset CreatedAt,
    IReadOnlyList<ExpenseShareResponse> Shares);

public sealed record ExpenseShareResponse(Guid UserId, string DisplayName, long AmountKurus, int? PercentBp);

/// <summary>
/// Mobil enum adlarını birebir karşılaştırır (<c>market</c>, <c>percent</c>); API'nin genel enum ayarı ise
/// C# adını (<c>Market</c>) yazar. Bu dönüştürücü yalnızca UC4 yanıtlarında küçük harf yazar.
/// </summary>
public sealed class CamelCaseEnumConverter<TEnum>() : JsonStringEnumConverter<TEnum>(JsonNamingPolicy.CamelCase)
    where TEnum : struct, Enum;

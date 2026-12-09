namespace Roomly.Api.Features.Expenses;

/// <summary>
/// Alanda bir üyenin ödediği ortak harcama (UC4). Ödeyen, gideri ekleyen kişidir ve düzenlemede değişmez.
/// Tutarlar kuruş (tam sayı); payların toplamı her zaman <see cref="AmountKurus"/>'a eşittir (EXP-02).
/// </summary>
public sealed class Expense
{
    public const int DescriptionMaxLength = 120;

    public Guid Id { get; set; }

    public required Guid GroupId { get; set; }

    public required Guid PaidByUserId { get; set; }

    public required string Description { get; set; }

    public required ExpenseCategory Category { get; set; }

    public required long AmountKurus { get; set; }

    public required SplitType SplitType { get; set; }

    public required DateTimeOffset CreatedAt { get; set; }

    public DateTimeOffset? UpdatedAt { get; set; }

    public List<ExpenseShare> Shares { get; set; } = [];
}

/// <summary>Bir kişinin giderdeki payı. <see cref="PercentBp"/> yalnızca yüzde bölüşümünde dolar (yüzde × 100).</summary>
public sealed class ExpenseShare
{
    public Guid ExpenseId { get; set; }

    public required Guid UserId { get; set; }

    public required long AmountKurus { get; set; }

    public int? PercentBp { get; set; }

    /// <summary>İstemcinin gönderdiği sıra; yanıt bu sırayla döner.</summary>
    public required int Position { get; set; }
}

/// <summary>Gider kategorisi. JSON'da küçük harfle (<c>market</c>, <c>ulasim</c>) konuşulur.</summary>
public enum ExpenseCategory
{
    Market,
    Fatura,
    Kira,
    Yemek,
    Ulasim,
    Temizlik,
    Eglence,
    Diger,
}

/// <summary>Bölüşüm tipi: eşit, yüzde ya da tutar. JSON'da <c>equal</c>, <c>percent</c>, <c>amount</c>.</summary>
public enum SplitType
{
    Equal,
    Percent,
    Amount,
}

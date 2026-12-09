using Roomly.Api.Features.Expenses.Dtos;

namespace Roomly.Api.Features.Expenses;

/// <summary>Entity → yanıt ve istek payları → entity payları.</summary>
public static class ExpenseMapper
{
    public static ExpenseResponse ToResponse(Expense expense, IReadOnlyDictionary<Guid, string> names)
    {
        string Name(Guid id) => names.GetValueOrDefault(id, "?");

        return new ExpenseResponse(
            expense.Id,
            expense.Description,
            expense.Category,
            expense.AmountKurus,
            expense.SplitType,
            expense.PaidByUserId,
            Name(expense.PaidByUserId),
            expense.CreatedAt,
            expense.Shares.OrderBy(s => s.Position)
                .Select(s => new ExpenseShareResponse(s.UserId, Name(s.UserId), s.AmountKurus, s.PercentBp))
                .ToList());
    }

    /// <summary>Adı gereken kimlikler: ödeyenler ve pay sahipleri.</summary>
    public static IEnumerable<Guid> UserIds(IEnumerable<Expense> expenses) =>
        expenses.SelectMany(e => e.Shares.Select(s => s.UserId).Append(e.PaidByUserId));

    /// <summary>Validator'dan geçmiş istek payları (alanlar dolu).</summary>
    public static List<ShareInput> ToInputs(IEnumerable<ExpenseShareRequest> shares) =>
        shares.Select(s => new ShareInput(s.UserId!.Value, s.AmountKurus!.Value, s.PercentBp)).ToList();

    /// <summary>
    /// Payları istekteki sırayla yazar: kalanları günceller, çıkanları siler, yenileri ekler.
    /// Satırlar yerinde güncellenir; aynı anahtarla sil-ekle EF'te çakışır.
    /// </summary>
    public static void ApplyShares(Expense expense, IReadOnlyList<ShareInput> inputs)
    {
        var existing = expense.Shares.ToDictionary(s => s.UserId);
        expense.Shares.RemoveAll(s => inputs.All(i => i.UserId != s.UserId));

        for (var position = 0; position < inputs.Count; position++)
        {
            var input = inputs[position];
            if (existing.TryGetValue(input.UserId, out var share))
            {
                share.AmountKurus = input.AmountKurus;
                share.PercentBp = input.PercentBp;
                share.Position = position;
            }
            else
            {
                expense.Shares.Add(new ExpenseShare
                {
                    ExpenseId = expense.Id,
                    UserId = input.UserId,
                    AmountKurus = input.AmountKurus,
                    PercentBp = input.PercentBp,
                    Position = position,
                });
            }
        }
    }
}

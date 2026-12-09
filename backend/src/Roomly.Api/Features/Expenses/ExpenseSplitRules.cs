namespace Roomly.Api.Features.Expenses;

/// <summary>İstemcinin gönderdiği bir pay.</summary>
public sealed record ShareInput(Guid UserId, long AmountKurus, int? PercentBp);

/// <summary>
/// UC4 bölüşüm kuralları; mobildeki <c>SplitCalculator</c> ile aynı hesap. İstemci payları hesaplayıp gönderir,
/// sunucu aynı hesabı yapıp payları karşılaştırır. Bütün hesap kuruş (tam sayı) üzerinden.
/// <list type="bullet">
/// <item>EXP-01: tutar 0'dan büyük.</item>
/// <item>EXP-02: yüzdelerin toplamı 100, tutarların toplamı gider tutarı; en az bir kişi.</item>
/// <item>EXP-03: eşit ve yüzde bölüşümünde kuruş artığı ödeyenin payına yazılır. Ödeyen bölüşümde
/// yoksa payı yalnızca artıktan oluşur (artık yoksa listede yer almaz).</item>
/// </list>
/// </summary>
public static class ExpenseSplitRules
{
    public const int PercentTotalBp = 10_000;

    /// <summary>Paylar kurallara uyuyorsa <c>null</c>, uymuyorsa kullanıcıya gösterilecek mesaj.</summary>
    public static string? Validate(long totalKurus, SplitType type, Guid payerId, IReadOnlyList<ShareInput> shares)
    {
        if (totalKurus <= 0) return "Tutar 0'dan büyük olmalı.";
        if (shares.Count == 0) return "Bölüşüme en az bir kişi dahil et.";
        if (shares.Select(s => s.UserId).Distinct().Count() != shares.Count)
        {
            return "Bir kişi bölüşümde yalnızca bir kez yer alabilir.";
        }

        if (shares.Any(s => s.AmountKurus < 0)) return "Paylar negatif olamaz.";
        if (type != SplitType.Percent && shares.Any(s => s.PercentBp is not null))
        {
            return "Yüzde yalnızca yüzde bölüşümünde verilir.";
        }

        return type switch
        {
            SplitType.Amount => shares.Sum(s => s.AmountKurus) == totalKurus
                ? null
                : "Tutarların toplamı gider tutarı olmalı.",
            SplitType.Percent => ValidatePercent(totalKurus, payerId, shares),
            _ => ValidateEqual(totalKurus, payerId, shares),
        };
    }

    /// <summary>Eşit bölüşüm: taban pay herkese, artık ödeyene.</summary>
    public static Dictionary<Guid, long> Equal(long totalKurus, IReadOnlyList<Guid> participantIds, Guid payerId)
    {
        var share = totalKurus / participantIds.Count;
        return WithRemainderToPayer(participantIds.ToDictionary(id => id, _ => share), totalKurus, payerId);
    }

    /// <summary>Yüzde bölüşümü: herkese <c>tutar × yüzde</c> aşağı yuvarlanır, artık ödeyene.</summary>
    public static Dictionary<Guid, long> Percent(
        long totalKurus, IReadOnlyDictionary<Guid, int> percentBp, Guid payerId) =>
        WithRemainderToPayer(
            percentBp.ToDictionary(p => p.Key, p => totalKurus * p.Value / PercentTotalBp), totalKurus, payerId);

    private static string? ValidatePercent(long totalKurus, Guid payerId, IReadOnlyList<ShareInput> shares)
    {
        // Yüzdesi olmayan tek satır, bölüşüme dahil olmayan ödeyenin artık satırı olabilir.
        if (shares.Any(s => s.PercentBp is null && s.UserId != payerId)) return "Her kişinin yüzdesi girilmeli.";

        var percents = shares.Where(s => s.PercentBp is not null).ToDictionary(s => s.UserId, s => s.PercentBp!.Value);
        if (percents.Count == 0) return "Bölüşüme en az bir kişi dahil et.";
        if (percents.Values.Sum() != PercentTotalBp) return "Yüzdelerin toplamı 100 olmalı.";

        return Matches(Percent(totalKurus, percents, payerId), shares)
            ? null
            : "Paylar yüzdelere göre hesaplanmamış.";
    }

    private static string? ValidateEqual(long totalKurus, Guid payerId, IReadOnlyList<ShareInput> shares)
    {
        var ids = shares.Select(s => s.UserId).ToList();
        if (Matches(Equal(totalKurus, ids, payerId), shares)) return null;

        // Ödeyen bölüşüme dahil değilse listede yalnızca artık satırıyla bulunur.
        var others = ids.Where(id => id != payerId).ToList();
        if (others.Count > 0 && others.Count < ids.Count && Matches(Equal(totalKurus, others, payerId), shares))
        {
            return null;
        }

        return "Paylar eşit bölünmemiş.";
    }

    private static Dictionary<Guid, long> WithRemainderToPayer(
        Dictionary<Guid, long> shares, long totalKurus, Guid payerId)
    {
        var remainder = totalKurus - shares.Values.Sum();
        if (remainder != 0) shares[payerId] = shares.GetValueOrDefault(payerId) + remainder;
        return shares;
    }

    private static bool Matches(IReadOnlyDictionary<Guid, long> expected, IReadOnlyList<ShareInput> shares) =>
        expected.Count == shares.Count
        && shares.All(s => expected.TryGetValue(s.UserId, out var amount) && amount == s.AmountKurus);
}

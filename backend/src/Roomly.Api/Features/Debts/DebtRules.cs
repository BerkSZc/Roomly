using Roomly.Api.Features.Debts.Dtos;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Debts;

/// <summary>
/// Borç kuralları: durum türetme (spec 0009, Veri), istek sahibinin yetkileri
/// (DEBT-04 ile DEBT-07) ve net bakiye hesabı (DEBT-08). Hepsi saf fonksiyon:
/// veritabanı ve zaman bağımlılığı yok.
/// </summary>
public static class DebtRules
{
    public const decimal MinAmount = 0.01m;
    public const decimal MaxAmount = 999_999.99m;
    public const int AmountDecimals = 2;

    public static DebtStatus StatusOf(DateTimeOffset? settlementRequestedAt, DateTimeOffset? settledAt) =>
        settledAt is not null ? DebtStatus.Settled
            : settlementRequestedAt is not null ? DebtStatus.PendingConfirmation
            : DebtStatus.Open;

    /// <summary>Tutar 0'dan büyük, üst sınırın altında ve en fazla iki ondalıklı mı (DEBT-03).</summary>
    public static bool IsValidAmount(decimal? amount) =>
        amount is >= MinAmount and <= MaxAmount && decimal.Round(amount.Value, AmountDecimals) == amount.Value;

    /// <summary>Borçlu ödediğini bildirebilir: yalnızca açık borçta (DEBT-04).</summary>
    public static bool CanRequestSettlement(DebtResponse debt, Guid userId) =>
        debt.Status == DebtStatus.Open && debt.Debtor.Id == userId;

    /// <summary>Alacaklı kapatabilir; elden ödemede açık borçtan da onaylanır (DEBT-05).</summary>
    public static bool CanConfirm(DebtResponse debt, Guid userId) =>
        debt.Status != DebtStatus.Settled && debt.Creditor.Id == userId;

    /// <summary>Alacaklı yalnızca bekleyen bildirimi reddedebilir (DEBT-06).</summary>
    public static bool CanReject(DebtResponse debt, Guid userId) =>
        debt.Status == DebtStatus.PendingConfirmation && debt.Creditor.Id == userId;

    /// <summary>Kaydı açan ya da yönetici siler; kapanmış borç silinemez (DEBT-07).</summary>
    public static bool CanDelete(DebtResponse debt, Guid userId, MembershipRole role) =>
        debt.Status != DebtStatus.Settled && (debt.CreatedBy.Id == userId || role == MembershipRole.Admin);

    /// <summary>Durumu ve istek sahibine göre yetkileri doldurur (DEBT-01).</summary>
    public static DebtResponse Decorate(DebtResponse debt, Guid userId, MembershipRole role)
    {
        var withStatus = debt with { Status = StatusOf(debt.SettlementRequestedAt, debt.SettledAt) };
        return withStatus with
        {
            CanRequestSettlement = CanRequestSettlement(withStatus, userId),
            CanConfirm = CanConfirm(withStatus, userId),
            CanReject = CanReject(withStatus, userId),
            CanDelete = CanDelete(withStatus, userId, role),
        };
    }

    /// <summary>
    /// İstek sahibinin kişi başına net bakiyesi (DEBT-08): alacaklı olduğu borçlar artı, borçlu
    /// olduğu borçlar eksi. Yalnızca kapanmamış borçlar sayılır, net sıfır olan kişi listelenmez.
    /// Sıra: net azalan, eşitlikte ada göre.
    /// </summary>
    public static IReadOnlyList<DebtBalance> Balances(IEnumerable<DebtResponse> debts, Guid userId)
    {
        var nets = new Dictionary<DebtPerson, decimal>();
        foreach (var debt in debts.Where(d => d.Status != DebtStatus.Settled))
        {
            if (debt.Creditor.Id == userId && debt.Debtor.Id != userId)
            {
                nets[debt.Debtor] = nets.GetValueOrDefault(debt.Debtor) + debt.Amount;
            }
            else if (debt.Debtor.Id == userId && debt.Creditor.Id != userId)
            {
                nets[debt.Creditor] = nets.GetValueOrDefault(debt.Creditor) - debt.Amount;
            }
        }

        return nets
            .Where(pair => pair.Value != 0m)
            .OrderByDescending(pair => pair.Value)
            .ThenBy(pair => pair.Key.DisplayName, StringComparer.CurrentCulture)
            .Select(pair => new DebtBalance(pair.Key, pair.Value))
            .ToList();
    }
}

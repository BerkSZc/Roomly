namespace Roomly.Api.Features.Debts;

/// <summary>
/// Borcun durumu (spec 0009). Saklanmaz, <see cref="DebtRules.StatusOf"/> ile zaman damgalarından
/// türetilir; JSON'da metin olarak döner.
/// </summary>
public enum DebtStatus
{
    /// <summary>Açık borç: henüz ödeme bildirilmedi.</summary>
    Open,

    /// <summary>Borçlu ödediğini bildirdi, alacaklının onayı bekleniyor.</summary>
    PendingConfirmation,

    /// <summary>Alacaklı onayladı, borç kapandı.</summary>
    Settled,
}

namespace Roomly.Api.Features.Debts.Dtos;

public sealed record AddDebtRequest(
    Guid? DebtorUserId,
    Guid? CreditorUserId,
    decimal? Amount,
    string? Description);

/// <summary>Borcun tarafı ya da alandaki bir üye.</summary>
public sealed record DebtPerson(Guid Id, string DisplayName);

/// <summary>İstek sahibinin bir üyeyle olan net bakiyesi: artı alacak, eksi borç (DEBT-08).</summary>
public sealed record DebtBalance(DebtPerson User, decimal Net);

/// <summary>
/// Tek borç kaydı. <c>Status</c> ve <c>Can*</c> alanları istek sahibine göre
/// <see cref="DebtRules.Decorate"/> ile hesaplanır (DEBT-01).
/// </summary>
public sealed record DebtResponse(
    Guid Id,
    decimal Amount,
    string Description,
    DebtStatus Status,
    DebtPerson Debtor,
    DebtPerson Creditor,
    DebtPerson CreatedBy,
    DateTimeOffset CreatedAt,
    DateTimeOffset? SettlementRequestedAt,
    DateTimeOffset? SettledAt,
    bool CanRequestSettlement,
    bool CanConfirm,
    bool CanReject,
    bool CanDelete);

/// <summary>Borçlar ekranının tek istekte ihtiyaç duyduğu her şey (DEBT-01).</summary>
public sealed record DebtOverviewResponse(
    IReadOnlyList<DebtPerson> Members,
    IReadOnlyList<DebtBalance> Balances,
    IReadOnlyList<DebtResponse> Debts);

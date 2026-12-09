namespace Roomly.Api.Features.Bills.Dtos;

public sealed record SaveBillRequest(string? Name, BillType? Type, long? AmountKurus, int? DueDay);

public sealed record SetBillAmountRequest(long? AmountKurus);

public sealed record BillResponse(
    Guid Id, string Name, BillType Type, long? AmountKurus, int DueDay, bool PerPerson, string FirstMonth);

public sealed record BillRef(Guid Id, string Name, BillType Type, bool PerPerson);

public sealed record BillUser(Guid Id, string DisplayName);

public sealed record BillPaymentResponse(
    BillUser User,
    long? ShareKurus,
    BillPaymentStatus Status,
    DateTimeOffset? PaidAt,
    BillUser? MarkedBy,
    bool CanToggle);

public sealed record BillPeriodResponse(
    Guid Id,
    BillRef Bill,
    string Month,
    DateOnly DueDate,
    long? AmountKurus,
    bool Locked,
    IReadOnlyList<BillPaymentResponse> Payments);

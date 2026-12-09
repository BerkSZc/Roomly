using Roomly.Api.Common.Results;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Expenses.Dtos;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Expenses;

/// <summary>
/// UC4 gider ekleme ve bölüşme. Ödeyen gideri ekleyen kişidir; düzenleme ve silme yalnızca ona ya da yöneticiye
/// açık (EXP-04). Hata önceliği: <c>SPACE_NOT_FOUND</c> → <c>EXPENSE_NOT_FOUND</c> → <c>EXPENSE_FORBIDDEN</c>
/// → <c>INVALID_SPLIT</c>.
/// </summary>
public sealed class ExpenseService(ISpaceRepository spaces, IExpenseRepository expenses, IClock clock)
{
    public async Task<Result<IReadOnlyList<ExpenseResponse>>> ListAsync(
        Guid groupId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is null) return GroupErrors.SpaceNotFound;

        var list = await expenses.ListAsync(groupId, ct);
        var names = await expenses.DisplayNamesAsync(ExpenseMapper.UserIds(list), ct);
        return Result<IReadOnlyList<ExpenseResponse>>.Success(
            list.Select(e => ExpenseMapper.ToResponse(e, names)).ToList());
    }

    public async Task<Result<ExpenseResponse>> CreateAsync(
        Guid groupId, Guid userId, SaveExpenseRequest request, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is null) return GroupErrors.SpaceNotFound;

        var shares = ExpenseMapper.ToInputs(request.Shares!);
        if (await CheckSplitAsync(groupId, userId, request, shares, ct) is { } error) return error;

        var expense = new Expense
        {
            Id = Guid.NewGuid(),
            GroupId = groupId,
            PaidByUserId = userId,
            Description = request.Description!.Trim(),
            Category = request.Category!.Value,
            AmountKurus = request.AmountKurus!.Value,
            SplitType = request.SplitType!.Value,
            CreatedAt = clock.UtcNow,
        };
        ExpenseMapper.ApplyShares(expense, shares);
        await expenses.AddAsync(expense, ct);
        return await ToResponseAsync(expense, ct);
    }

    public async Task<Result<ExpenseResponse>> UpdateAsync(
        Guid groupId, Guid expenseId, Guid userId, SaveExpenseRequest request, CancellationToken ct)
    {
        var found = await FindModifiableAsync(groupId, expenseId, userId, ct);
        if (!found.IsSuccess) return found.Error!;
        var expense = found.Value;

        // Ödeyen değişmez; yönetici başkasının giderini düzenlerken artık yine ilk ödeyene yazılır.
        var shares = ExpenseMapper.ToInputs(request.Shares!);
        if (await CheckSplitAsync(groupId, expense.PaidByUserId, request, shares, ct) is { } error) return error;

        expense.Description = request.Description!.Trim();
        expense.Category = request.Category!.Value;
        expense.AmountKurus = request.AmountKurus!.Value;
        expense.SplitType = request.SplitType!.Value;
        expense.UpdatedAt = clock.UtcNow;
        ExpenseMapper.ApplyShares(expense, shares);
        await expenses.SaveChangesAsync(ct);
        return await ToResponseAsync(expense, ct);
    }

    public async Task<Result<Unit>> DeleteAsync(Guid groupId, Guid expenseId, Guid userId, CancellationToken ct)
    {
        var found = await FindModifiableAsync(groupId, expenseId, userId, ct);
        if (!found.IsSuccess) return found.Error!;

        expenses.Remove(found.Value);
        await expenses.SaveChangesAsync(ct);
        return Unit.Value;
    }

    /// <summary>Üyelik → gider var mı → ekleyen ya da yönetici mi (EXP-04).</summary>
    private async Task<Result<Expense>> FindModifiableAsync(
        Guid groupId, Guid expenseId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is not { } role) return GroupErrors.SpaceNotFound;
        if (await expenses.FindAsync(groupId, expenseId, ct) is not { } expense) return ExpenseErrors.NotFound;
        if (role != MembershipRole.Admin && expense.PaidByUserId != userId) return ExpenseErrors.Forbidden;
        return expense;
    }

    /// <summary>
    /// EXP-02 ve EXP-03. Bölüşümdeki herkes alanın şu anki üyesi olmalı; tek istisna ödeyen, çünkü alandan
    /// ayrılmış birinin gideri yönetici tarafından düzenlenirken artık satırı onda kalır.
    /// </summary>
    private async Task<Error?> CheckSplitAsync(
        Guid groupId, Guid payerId, SaveExpenseRequest request, IReadOnlyList<ShareInput> shares, CancellationToken ct)
    {
        var message = ExpenseSplitRules.Validate(request.AmountKurus!.Value, request.SplitType!.Value, payerId, shares);
        if (message is not null) return ExpenseErrors.InvalidSplit(message);

        var memberIds = (await spaces.ListMembersAsync(groupId, ct)).Select(m => m.UserId).ToHashSet();
        return shares.All(s => s.UserId == payerId || memberIds.Contains(s.UserId))
            ? null
            : ExpenseErrors.InvalidSplit("Bölüşümdeki herkes alanın üyesi olmalı.");
    }

    private async Task<ExpenseResponse> ToResponseAsync(Expense expense, CancellationToken ct)
    {
        var names = await expenses.DisplayNamesAsync(ExpenseMapper.UserIds([expense]), ct);
        return ExpenseMapper.ToResponse(expense, names);
    }
}

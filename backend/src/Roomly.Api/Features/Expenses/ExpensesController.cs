using FluentValidation;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Roomly.Api.Common.Auth;
using Roomly.Api.Common.Errors;
using Roomly.Api.Common.Http;
using Roomly.Api.Features.Expenses.Dtos;

namespace Roomly.Api.Features.Expenses;

/// <summary>UC4 uç noktaları. Üye listesi Groups'ta: <c>GET /api/groups/{groupId}/members</c>.</summary>
[ApiController]
[Route("api/groups/{groupId:guid}/expenses")]
[Authorize]
public sealed class ExpensesController(ExpenseService expenses, IValidator<SaveExpenseRequest> validator)
    : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List(Guid groupId, CancellationToken ct) =>
        (await expenses.ListAsync(groupId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpPost]
    public async Task<IActionResult> Create(Guid groupId, SaveExpenseRequest request, CancellationToken ct)
    {
        var validation = await validator.ValidateAsync(request, ct);
        if (!validation.IsValid) return ValidationProblems.FromValidation(validation);

        var result = await expenses.CreateAsync(groupId, User.GetUserId(), request, ct);
        return result.ToActionResult(expense => CreatedAtAction(nameof(List), new { groupId }, expense));
    }

    [HttpPut("{expenseId:guid}")]
    public async Task<IActionResult> Update(
        Guid groupId, Guid expenseId, SaveExpenseRequest request, CancellationToken ct)
    {
        var validation = await validator.ValidateAsync(request, ct);
        if (!validation.IsValid) return ValidationProblems.FromValidation(validation);

        return (await expenses.UpdateAsync(groupId, expenseId, User.GetUserId(), request, ct)).ToActionResult(Ok);
    }

    [HttpDelete("{expenseId:guid}")]
    public async Task<IActionResult> Delete(Guid groupId, Guid expenseId, CancellationToken ct) =>
        (await expenses.DeleteAsync(groupId, expenseId, User.GetUserId(), ct)).ToActionResult(_ => NoContent());
}

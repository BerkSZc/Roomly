using FluentValidation;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Roomly.Api.Common.Auth;
using Roomly.Api.Common.Errors;
using Roomly.Api.Common.Http;
using Roomly.Api.Features.Debts.Dtos;

namespace Roomly.Api.Features.Debts;

[ApiController]
[Route("api/groups/{groupId:guid}/debts")]
[Authorize]
public sealed class DebtsController(DebtService service, IValidator<AddDebtRequest> validator)
    : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List(Guid groupId, CancellationToken ct) =>
        (await service.ListAsync(groupId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpPost]
    public async Task<IActionResult> Add(Guid groupId, AddDebtRequest request, CancellationToken ct)
    {
        var validation = await validator.ValidateAsync(request, ct);
        if (!validation.IsValid)
        {
            return ValidationProblems.FromValidation(validation);
        }

        var result = await service.AddAsync(groupId, User.GetUserId(), request, ct);
        return result.ToActionResult(debt => CreatedAtAction(nameof(List), new { groupId }, debt));
    }

    [HttpPost("{debtId:guid}/settle-request")]
    public async Task<IActionResult> RequestSettlement(Guid groupId, Guid debtId, CancellationToken ct) =>
        (await service.RequestSettlementAsync(groupId, debtId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpPost("{debtId:guid}/confirm")]
    public async Task<IActionResult> Confirm(Guid groupId, Guid debtId, CancellationToken ct) =>
        (await service.ConfirmAsync(groupId, debtId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpPost("{debtId:guid}/reject")]
    public async Task<IActionResult> Reject(Guid groupId, Guid debtId, CancellationToken ct) =>
        (await service.RejectAsync(groupId, debtId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpDelete("{debtId:guid}")]
    public async Task<IActionResult> Delete(Guid groupId, Guid debtId, CancellationToken ct) =>
        (await service.DeleteAsync(groupId, debtId, User.GetUserId(), ct)).ToActionResult(_ => NoContent());
}

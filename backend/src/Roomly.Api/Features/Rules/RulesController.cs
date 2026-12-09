using FluentValidation;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Roomly.Api.Common.Auth;
using Roomly.Api.Common.Errors;
using Roomly.Api.Common.Http;
using Roomly.Api.Features.Rules.Dtos;

namespace Roomly.Api.Features.Rules;

[ApiController]
[Route("api/groups/{groupId:guid}/rules")]
[Authorize]
public sealed class RulesController(
    RulesService service,
    IValidator<ProposeRuleRequest> proposeValidator,
    IValidator<CastVoteRequest> voteValidator) : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List(Guid groupId, CancellationToken ct) =>
        (await service.ListAsync(groupId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpPost]
    public async Task<IActionResult> Propose(Guid groupId, ProposeRuleRequest request, CancellationToken ct)
    {
        var validation = await proposeValidator.ValidateAsync(request, ct);
        if (!validation.IsValid)
        {
            return ValidationProblems.FromValidation(validation);
        }

        var result = await service.ProposeAsync(groupId, User.GetUserId(), request.Text!, ct);
        return result.ToActionResult(rule => CreatedAtAction(nameof(List), new { groupId }, rule));
    }

    [HttpPost("{ruleId:guid}/votes")]
    public async Task<IActionResult> Vote(Guid groupId, Guid ruleId, CastVoteRequest request, CancellationToken ct)
    {
        var validation = await voteValidator.ValidateAsync(request, ct);
        if (!validation.IsValid)
        {
            return ValidationProblems.FromValidation(validation);
        }

        return (await service.VoteAsync(groupId, ruleId, User.GetUserId(), request.Approve!.Value, ct))
            .ToActionResult(Ok);
    }
}

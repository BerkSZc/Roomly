using FluentValidation;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Roomly.Api.Common.Auth;
using Roomly.Api.Common.Errors;
using Roomly.Api.Common.Http;
using Roomly.Api.Features.Shopping.Dtos;

namespace Roomly.Api.Features.Shopping;

[ApiController]
[Route("api/groups/{groupId:guid}/shopping-items")]
[Authorize]
public sealed class ShoppingController(ShoppingService service, IValidator<AddShoppingItemRequest> validator)
    : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List(Guid groupId, CancellationToken ct) =>
        (await service.ListAsync(groupId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpPost]
    public async Task<IActionResult> Add(Guid groupId, AddShoppingItemRequest request, CancellationToken ct)
    {
        var validation = await validator.ValidateAsync(request, ct);
        if (!validation.IsValid)
        {
            return ValidationProblems.FromValidation(validation);
        }

        var result = await service.AddAsync(groupId, User.GetUserId(), request.Name!, request.Quantity, ct);
        return result.ToActionResult(item => CreatedAtAction(nameof(List), new { groupId }, item));
    }

    [HttpPut("{itemId:guid}/bought")]
    public async Task<IActionResult> MarkBought(Guid groupId, Guid itemId, CancellationToken ct) =>
        (await service.MarkBoughtAsync(groupId, itemId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpDelete("{itemId:guid}/bought")]
    public async Task<IActionResult> UnmarkBought(Guid groupId, Guid itemId, CancellationToken ct) =>
        (await service.UnmarkBoughtAsync(groupId, itemId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpDelete("{itemId:guid}")]
    public async Task<IActionResult> Delete(Guid groupId, Guid itemId, CancellationToken ct) =>
        (await service.DeleteAsync(groupId, itemId, User.GetUserId(), ct)).ToActionResult(_ => NoContent());
}

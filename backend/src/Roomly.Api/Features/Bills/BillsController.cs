using System.Globalization;
using FluentValidation;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Roomly.Api.Common.Auth;
using Roomly.Api.Common.Errors;
using Roomly.Api.Common.Http;
using Roomly.Api.Features.Bills.Dtos;

namespace Roomly.Api.Features.Bills;

/// <summary>UC6 uç noktaları (spec 0009, API). Tanımlar <see cref="BillService"/>, dönemler <see cref="BillPeriodService"/>.</summary>
[ApiController]
[Route("api/groups/{groupId:guid}/bills")]
[Authorize]
public sealed class BillsController(
    BillService bills,
    BillPeriodService periods,
    IValidator<SaveBillRequest> saveValidator,
    IValidator<SetBillAmountRequest> amountValidator) : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> List(Guid groupId, CancellationToken ct) =>
        (await bills.ListAsync(groupId, User.GetUserId(), ct)).ToActionResult(Ok);

    [HttpPost]
    public async Task<IActionResult> Create(Guid groupId, SaveBillRequest request, CancellationToken ct)
    {
        var validation = await saveValidator.ValidateAsync(request, ct);
        if (!validation.IsValid) return ValidationProblems.FromValidation(validation);

        var result = await bills.CreateAsync(groupId, User.GetUserId(), request, ct);
        return result.ToActionResult(bill => CreatedAtAction(nameof(List), new { groupId }, bill));
    }

    [HttpPut("{billId:guid}")]
    public async Task<IActionResult> Update(Guid groupId, Guid billId, SaveBillRequest request, CancellationToken ct)
    {
        var validation = await saveValidator.ValidateAsync(request, ct);
        if (!validation.IsValid) return ValidationProblems.FromValidation(validation);

        return (await bills.UpdateAsync(groupId, billId, User.GetUserId(), request, ct)).ToActionResult(Ok);
    }

    [HttpDelete("{billId:guid}")]
    public async Task<IActionResult> Delete(Guid groupId, Guid billId, CancellationToken ct) =>
        (await bills.DeleteAsync(groupId, billId, User.GetUserId(), ct)).ToActionResult(_ => NoContent());

    /// <summary><paramref name="month"/> <c>YYYY-MM</c>; boşsa bulunulan ay (Türkiye saati).</summary>
    [HttpGet("periods")]
    public async Task<IActionResult> Periods(Guid groupId, [FromQuery] string? month, CancellationToken ct)
    {
        DateOnly? period = null;
        if (!string.IsNullOrEmpty(month))
        {
            if (!DateOnly.TryParseExact(month + "-01", "yyyy-MM-dd", CultureInfo.InvariantCulture,
                    DateTimeStyles.None, out var parsed))
            {
                return ValidationProblems.FromErrors(new Dictionary<string, string[]>
                {
                    ["month"] = ["Ay YYYY-MM biçiminde olmalı."],
                });
            }

            period = parsed;
        }

        return (await periods.ListAsync(groupId, User.GetUserId(), period, ct)).ToActionResult(Ok);
    }

    [HttpPut("periods/{periodId:guid}/amount")]
    public async Task<IActionResult> SetAmount(
        Guid groupId, Guid periodId, SetBillAmountRequest request, CancellationToken ct)
    {
        var validation = await amountValidator.ValidateAsync(request, ct);
        if (!validation.IsValid) return ValidationProblems.FromValidation(validation);

        var result = await periods.SetAmountAsync(groupId, periodId, User.GetUserId(), request.AmountKurus!.Value, ct);
        return result.ToActionResult(Ok);
    }

    [HttpPut("periods/{periodId:guid}/payments/{userId:guid}")]
    public async Task<IActionResult> MarkPaid(Guid groupId, Guid periodId, Guid userId, CancellationToken ct) =>
        (await periods.SetPaidAsync(groupId, periodId, userId, User.GetUserId(), true, ct)).ToActionResult(Ok);

    [HttpDelete("periods/{periodId:guid}/payments/{userId:guid}")]
    public async Task<IActionResult> UnmarkPaid(Guid groupId, Guid periodId, Guid userId, CancellationToken ct) =>
        (await periods.SetPaidAsync(groupId, periodId, userId, User.GetUserId(), false, ct)).ToActionResult(Ok);
}

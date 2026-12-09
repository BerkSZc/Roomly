using FluentValidation;
using Roomly.Api.Features.Rules.Dtos;

namespace Roomly.Api.Features.Rules.Validators;

public sealed class ProposeRuleValidator : AbstractValidator<ProposeRuleRequest>
{
    public ProposeRuleValidator()
    {
        RuleFor(x => x.Text).Must(text => !string.IsNullOrWhiteSpace(text)
            && text.Trim().Length <= RuleProposal.TextMaxLength)
            .WithMessage($"Kural metni 1–{RuleProposal.TextMaxLength} karakter olmalı.");
    }
}

public sealed class CastVoteValidator : AbstractValidator<CastVoteRequest>
{
    public CastVoteValidator()
    {
        RuleFor(x => x.Approve).NotNull().WithMessage("Onay ya da ret seçmelisin.");
    }
}

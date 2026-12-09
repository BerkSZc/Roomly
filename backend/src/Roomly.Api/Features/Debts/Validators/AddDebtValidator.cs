using FluentValidation;
using Roomly.Api.Features.Debts.Dtos;

namespace Roomly.Api.Features.Debts.Validators;

/// <summary>DEBT-03: taraflar, tutar ve açıklama kuralları.</summary>
public sealed class AddDebtValidator : AbstractValidator<AddDebtRequest>
{
    public AddDebtValidator()
    {
        RuleFor(x => x.DebtorUserId).Must(id => id is not null && id != Guid.Empty)
            .WithMessage("Borçlu seçilmeli.");
        RuleFor(x => x.CreditorUserId).Must(id => id is not null && id != Guid.Empty)
            .WithMessage("Alacaklı seçilmeli.");
        RuleFor(x => x.CreditorUserId)
            .Must((request, creditorId) => request.DebtorUserId != creditorId)
            .WithMessage("Borçlu ve alacaklı aynı kişi olamaz.");
        RuleFor(x => x.Amount).Must(DebtRules.IsValidAmount)
            .WithMessage(
                $"Tutar {DebtRules.MinAmount} ile {DebtRules.MaxAmount} arasında ve en fazla " +
                $"{DebtRules.AmountDecimals} ondalıklı olmalı.");
        RuleFor(x => x.Description).Must(description => !string.IsNullOrWhiteSpace(description)
            && description.Trim().Length <= Debt.DescriptionMaxLength)
            .WithMessage($"Açıklama 1–{Debt.DescriptionMaxLength} karakter olmalı.");
    }
}

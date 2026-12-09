using FluentValidation;
using Roomly.Api.Features.Bills.Dtos;

namespace Roomly.Api.Features.Bills.Validators;

/// <summary>BILL-01. Türün alana uygunluğu (BILL-02) serviste kontrol edilir; alan türünü validator bilmez.</summary>
public sealed class SaveBillValidator : AbstractValidator<SaveBillRequest>
{
    public SaveBillValidator()
    {
        RuleFor(x => x.Name).Must(name => !string.IsNullOrWhiteSpace(name) && name.Trim().Length <= Bill.NameMaxLength)
            .WithMessage($"Ad 1–{Bill.NameMaxLength} karakter olmalı.");
        RuleFor(x => x.Type).NotNull().WithMessage("Tür seçilmeli.");
        RuleFor(x => x.AmountKurus).InclusiveBetween(1, BillRules.AmountMaxKurus)
            .When(x => x.AmountKurus is not null)
            .WithMessage("Tutar 0,01 ile 1.000.000 TL arasında olmalı.");
        RuleFor(x => x.DueDay).NotNull().InclusiveBetween(BillRules.DueDayMin, BillRules.DueDayMax)
            .WithMessage($"Son ödeme günü {BillRules.DueDayMin}–{BillRules.DueDayMax} arasında olmalı.");
    }
}

/// <summary>BILL-06.</summary>
public sealed class SetBillAmountValidator : AbstractValidator<SetBillAmountRequest>
{
    public SetBillAmountValidator()
    {
        RuleFor(x => x.AmountKurus).NotNull().InclusiveBetween(1, BillRules.AmountMaxKurus)
            .WithMessage("Tutar 0,01 ile 1.000.000 TL arasında olmalı.");
    }
}

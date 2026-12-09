using FluentValidation;
using Roomly.Api.Features.Expenses.Dtos;

namespace Roomly.Api.Features.Expenses.Validators;

/// <summary>EXP-01 alan kuralları. Bölüşüm tutarlılığı (EXP-02, EXP-03) ödeyene bağlı olduğu için serviste.</summary>
public sealed class SaveExpenseValidator : AbstractValidator<SaveExpenseRequest>
{
    public const long AmountMaxKurus = 100_000_000;

    /// <summary>En büyük alan kapasitesi (Ev, 20 kişi).</summary>
    public const int SharesMaxCount = 20;

    public SaveExpenseValidator()
    {
        RuleFor(x => x.Description)
            .Must(d => !string.IsNullOrWhiteSpace(d) && d.Trim().Length <= Expense.DescriptionMaxLength)
            .WithMessage($"Açıklama 1–{Expense.DescriptionMaxLength} karakter olmalı.");
        RuleFor(x => x.Category).NotNull().IsInEnum().WithMessage("Kategori seçilmeli.");
        RuleFor(x => x.SplitType).NotNull().IsInEnum().WithMessage("Bölüşüm tipi seçilmeli.");
        RuleFor(x => x.AmountKurus).NotNull().InclusiveBetween(1, AmountMaxKurus)
            .WithMessage("Tutar 0'dan büyük ve en fazla 1.000.000 TL olmalı.");
        RuleFor(x => x.Shares).NotEmpty().WithMessage("Bölüşüme en az bir kişi dahil et.")
            .Must(s => s is null || s.Count <= SharesMaxCount)
            .WithMessage($"Bölüşümde en fazla {SharesMaxCount} kişi olabilir.");
        RuleForEach(x => x.Shares).ChildRules(share =>
        {
            share.RuleFor(s => s.UserId).NotEmpty().WithMessage("Kişi seçilmeli.");
            share.RuleFor(s => s.AmountKurus).NotNull().GreaterThanOrEqualTo(0)
                .WithMessage("Pay 0 ya da daha büyük olmalı.");
            share.RuleFor(s => s.PercentBp).InclusiveBetween(0, ExpenseSplitRules.PercentTotalBp)
                .When(s => s.PercentBp is not null)
                .WithMessage("Yüzde 0 ile 100 arasında olmalı.");
        });
    }
}

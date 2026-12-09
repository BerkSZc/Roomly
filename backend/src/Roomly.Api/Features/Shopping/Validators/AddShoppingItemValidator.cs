using FluentValidation;
using Roomly.Api.Features.Shopping.Dtos;

namespace Roomly.Api.Features.Shopping.Validators;

public sealed class AddShoppingItemValidator : AbstractValidator<AddShoppingItemRequest>
{
    public AddShoppingItemValidator()
    {
        RuleFor(x => x.Name).Must(name => !string.IsNullOrWhiteSpace(name)
            && name.Trim().Length <= ShoppingItem.NameMaxLength)
            .WithMessage($"Ürün adı 1–{ShoppingItem.NameMaxLength} karakter olmalı.");
        RuleFor(x => x.Quantity).Must(quantity => quantity is null
            || quantity.Trim().Length <= ShoppingItem.QuantityMaxLength)
            .WithMessage($"Miktar en fazla {ShoppingItem.QuantityMaxLength} karakter olmalı.");
    }
}

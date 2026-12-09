using FluentValidation;
using Roomly.Api.Features.Expenses.Dtos;
using Roomly.Api.Features.Expenses.Validators;

namespace Roomly.Api.Features.Expenses;

public static class ExpensesServiceCollectionExtensions
{
    /// <summary>Üyelik ve üye listesi Groups'taki <c>ISpaceRepository</c>'den okunur (<c>AddRoomlyGroups</c> kaydeder).</summary>
    public static IServiceCollection AddRoomlyExpenses(this IServiceCollection services)
    {
        services.AddScoped<IValidator<SaveExpenseRequest>, SaveExpenseValidator>();
        services.AddScoped<IExpenseRepository, ExpenseRepository>();
        services.AddScoped<ExpenseService>();
        return services;
    }
}

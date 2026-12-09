using FluentValidation;
using Roomly.Api.Features.Debts.Dtos;
using Roomly.Api.Features.Debts.Validators;

namespace Roomly.Api.Features.Debts;

public static class DebtsServiceCollectionExtensions
{
    /// <summary>Üyelik kontrolü Groups'taki <c>ISpaceRepository</c>'yi kullanır (<c>AddRoomlyGroups</c> kaydeder).</summary>
    public static IServiceCollection AddRoomlyDebts(this IServiceCollection services)
    {
        services.AddScoped<IValidator<AddDebtRequest>, AddDebtValidator>();
        services.AddScoped<IDebtRepository, DebtRepository>();
        services.AddScoped<DebtService>();
        return services;
    }
}

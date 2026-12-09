using FluentValidation;
using Roomly.Api.Features.Rules.Dtos;
using Roomly.Api.Features.Rules.Validators;

namespace Roomly.Api.Features.Rules;

public static class RulesServiceCollectionExtensions
{
    /// <summary>Üyelik kontrolü Groups'taki <c>ISpaceRepository</c>'yi kullanır (<c>AddRoomlyGroups</c> kaydeder).</summary>
    public static IServiceCollection AddRoomlyRules(this IServiceCollection services)
    {
        services.AddScoped<IValidator<ProposeRuleRequest>, ProposeRuleValidator>();
        services.AddScoped<IValidator<CastVoteRequest>, CastVoteValidator>();
        services.AddScoped<IRulesRepository, RulesRepository>();
        services.AddScoped<RulesService>();
        return services;
    }
}

using FluentValidation;
using Roomly.Api.Features.Shopping.Dtos;
using Roomly.Api.Features.Shopping.Validators;

namespace Roomly.Api.Features.Shopping;

public static class ShoppingServiceCollectionExtensions
{
    /// <summary>Üyelik kontrolü Groups'taki <c>ISpaceRepository</c>'yi kullanır (<c>AddRoomlyGroups</c> kaydeder).</summary>
    public static IServiceCollection AddRoomlyShopping(this IServiceCollection services)
    {
        services.AddScoped<IValidator<AddShoppingItemRequest>, AddShoppingItemValidator>();
        services.AddScoped<IShoppingRepository, ShoppingRepository>();
        services.AddScoped<ShoppingService>();
        return services;
    }
}

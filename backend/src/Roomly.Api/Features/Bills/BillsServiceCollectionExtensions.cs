using FluentValidation;
using Roomly.Api.Features.Bills.Dtos;
using Roomly.Api.Features.Bills.Validators;

namespace Roomly.Api.Features.Bills;

public static class BillsServiceCollectionExtensions
{
    /// <summary>Üyelik ve alan türü Groups'taki <c>ISpaceRepository</c>'den okunur (<c>AddRoomlyGroups</c> kaydeder).</summary>
    public static IServiceCollection AddRoomlyBills(this IServiceCollection services)
    {
        services.AddScoped<IValidator<SaveBillRequest>, SaveBillValidator>();
        services.AddScoped<IValidator<SetBillAmountRequest>, SetBillAmountValidator>();
        services.AddScoped<IBillRepository, BillRepository>();
        services.AddScoped<BillService>();
        services.AddScoped<BillPeriodService>();
        return services;
    }
}

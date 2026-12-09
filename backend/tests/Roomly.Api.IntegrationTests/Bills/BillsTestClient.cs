using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using FluentAssertions;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Auth.Dtos;
using Roomly.Api.Features.Bills;
using Roomly.Api.Features.Bills.Dtos;
using Roomly.Api.Features.Groups;
using Roomly.Api.Features.Groups.Dtos;
using Roomly.Api.IntegrationTests.Infrastructure;

namespace Roomly.Api.IntegrationTests.BillsFeature;

/// <summary>Testin değiştirebildiği saat (BILL-04, BILL-08 takvim kuralları).</summary>
internal sealed class MutableClock(DateTimeOffset now) : IClock
{
    public DateTimeOffset UtcNow { get; set; } = now;
}

/// <summary>UC6 uçlarına istek atan yardımcı; API kendi sahte saatiyle ayağa kalkar.</summary>
internal sealed class BillsTestClient : IDisposable
{
    public static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        Converters = { new JsonStringEnumConverter() },
    };

    private readonly PostgresFixture _fixture;
    private readonly HttpClient _client;

    public BillsTestClient(PostgresFixture fixture, MutableClock clock)
    {
        _fixture = fixture;
        _client = ApiFactory.For(fixture)
            .WithWebHostBuilder(b => b.ConfigureTestServices(s =>
            {
                // Sahte saat yalnızca UC6 servislerine verilir; JWT gerçek saatle doğrulanır.
                s.AddScoped(sp => new BillService(
                    sp.GetRequiredService<ISpaceRepository>(), sp.GetRequiredService<IBillRepository>(), clock));
                s.AddScoped(sp => new BillPeriodService(
                    sp.GetRequiredService<ISpaceRepository>(), sp.GetRequiredService<IBillRepository>(), clock));
            }))
            .CreateClient();
    }

    public HttpClient Http => _client;

    public static string Bills(Guid groupId) => $"/api/groups/{groupId}/bills";

    public static string Bill(Guid groupId, Guid billId) => $"{Bills(groupId)}/{billId}";

    public static string Periods(Guid groupId, string? month = null) =>
        month is null ? $"{Bills(groupId)}/periods" : $"{Bills(groupId)}/periods?month={month}";

    public static string Amount(Guid groupId, Guid periodId) => $"{Bills(groupId)}/periods/{periodId}/amount";

    public static string Payment(Guid groupId, Guid periodId, Guid userId) =>
        $"{Bills(groupId)}/periods/{periodId}/payments/{userId}";

    /// <summary>Yönetici alanı kurar, diğerleri üye olarak eklenir.</summary>
    public async Task<(AuthResponse Admin, AuthResponse[] Members, Guid GroupId)> CreateSpace(
        string type = "Ev", int memberCount = 1)
    {
        var admin = await Register("Yönetici Ali");
        var members = new AuthResponse[memberCount];
        for (var i = 0; i < memberCount; i++) members[i] = await Register($"Üye {i + 1}");

        using var response = await Send(admin, HttpMethod.Post, "/api/groups", new { name = "Fatura Evi", type, capacity = 6 });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var space = (await response.Content.ReadFromJsonAsync<SpaceDetails>(Json))!;
        foreach (var member in members)
        {
            await _fixture.SeedAsync(TestData.NewMembership(space.Id, member.User.Id));
        }

        return (admin, members, space.Id);
    }

    public async Task<AuthResponse> Register(string displayName)
    {
        using var response = await _client.RegisterAsync(displayName: displayName);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<AuthResponse>())!;
    }

    public async Task<BillResponse> CreateBill(
        AuthResponse admin, Guid groupId, string type = "Kira", long? amountKurus = 100_000, int dueDay = 15,
        string name = "Kira")
    {
        using var response = await Send(admin, HttpMethod.Post, Bills(groupId), new { name, type, amountKurus, dueDay });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<BillResponse>(Json))!;
    }

    public Task<List<BillPeriodResponse>> PeriodsOk(AuthResponse auth, Guid groupId, string? month = null) =>
        SendOk<List<BillPeriodResponse>>(auth, HttpMethod.Get, Periods(groupId, month));

    public async Task<T> SendOk<T>(AuthResponse auth, HttpMethod method, string path, object? body = null)
    {
        using var response = await Send(auth, method, path, body);
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        return (await response.Content.ReadFromJsonAsync<T>(Json))!;
    }

    public async Task ShouldFail(AuthResponse auth, HttpMethod method, string path, HttpStatusCode status, string code,
        object? body = null)
    {
        using var response = await Send(auth, method, path, body);
        response.StatusCode.Should().Be(status, $"{method} {path}");
        (await response.ErrorCodeAsync()).Should().Be(code, $"{method} {path}");
    }

    public async Task<HttpResponseMessage> Send(AuthResponse auth, HttpMethod method, string path, object? body = null)
    {
        using var request = new HttpRequestMessage(method, path);
        request.Headers.Authorization = new("Bearer", auth.AccessToken);
        if (body is not null) request.Content = JsonContent.Create(body);
        return await _client.SendAsync(request);
    }

    public void Dispose() => _client.Dispose();
}

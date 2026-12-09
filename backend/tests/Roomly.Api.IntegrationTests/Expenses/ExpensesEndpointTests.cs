using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using FluentAssertions;
using Roomly.Api.Features.Auth.Dtos;
using Roomly.Api.Features.Expenses;
using Roomly.Api.Features.Groups.Dtos;
using Roomly.Api.IntegrationTests.Infrastructure;

namespace Roomly.Api.IntegrationTests.ExpensesFeature;

/// <summary>UC4 uç noktaları. İstek gövdeleri mobilin gönderdiği JSON'la aynı (küçük harfli enum'lar).</summary>
[Collection(PostgresCollection.Name)]
public sealed class ExpensesEndpointTests(PostgresFixture fixture) : IDisposable
{
    private const string SpaceNotFound = "SPACE_NOT_FOUND";

    private readonly HttpClient _client = ApiFactory.For(fixture).CreateClient();

    public void Dispose() => _client.Dispose();

    private static string Expenses(Guid groupId) => $"/api/groups/{groupId}/expenses";

    private static string Expense(Guid groupId, Guid expenseId) => $"{Expenses(groupId)}/{expenseId}";

    private static string Members(Guid groupId) => $"/api/groups/{groupId}/members";

    [Fact]
    public async Task Create_EqualSplit_GivesRemainderToPayer_AndListsNewestFirst_EXP03()
    {
        var (admin, members, groupId) = await CreateSpace(memberCount: 2);
        var (ali, ece) = (members[0], members[1]);

        using var created = await Send(admin, HttpMethod.Post, Expenses(groupId), Body(
            "  Market alışverişi ", "market", 100, "equal",
            Share(admin, 34), Share(ali, 33), Share(ece, 33)));
        created.StatusCode.Should().Be(HttpStatusCode.Created);
        var raw = await created.Content.ReadAsStringAsync();
        raw.Should().Contain("\"category\":\"market\"").And.Contain("\"splitType\":\"equal\"",
            "mobil enum adlarını birebir karşılaştırır");

        var expense = JsonDocument.Parse(raw).RootElement;
        expense.GetProperty("description").GetString().Should().Be("Market alışverişi");
        expense.GetProperty("paidById").GetGuid().Should().Be(admin.User.Id);
        expense.GetProperty("paidByName").GetString().Should().Be("Yönetici Ali");
        Shares(expense).Should().Equal((admin.User.Id, 34L), (ali.User.Id, 33L), (ece.User.Id, 33L));

        await SendOk(ali, HttpMethod.Post, Expenses(groupId), Body(
            "Taksi", "ulasim", 5000, "amount", Share(ali, 3000), Share(ece, 2000)), HttpStatusCode.Created);

        var list = await SendOk(ece, HttpMethod.Get, Expenses(groupId));
        list.EnumerateArray().Select(e => e.GetProperty("description").GetString())
            .Should().Equal(["Taksi", "Market alışverişi"], "en yeni gider başta");
        list[0].GetProperty("category").GetString().Should().Be("ulasim");
    }

    [Fact]
    public async Task Create_PercentSplit_PayerOutsideSplitGetsOnlyRemainder_EXP02_EXP03()
    {
        var (admin, members, groupId) = await CreateSpace(memberCount: 2);
        var (ali, ece) = (members[0], members[1]);

        var expense = await SendOk(admin, HttpMethod.Post, Expenses(groupId), Body(
            "Fatura", "fatura", 1000, "percent",
            Share(ali, 333, 3333), Share(ece, 666, 6667), Share(admin, 1)), HttpStatusCode.Created);

        expense.GetProperty("splitType").GetString().Should().Be("percent");
        Shares(expense).Should().Equal((ali.User.Id, 333L), (ece.User.Id, 666L), (admin.User.Id, 1L));
        var percents = expense.GetProperty("shares").EnumerateArray()
            .Select(s => s.GetProperty("percentBp").ValueKind == JsonValueKind.Null ? (int?)null : s.GetProperty("percentBp").GetInt32());
        percents.Should().Equal(3333, 6667, null);
    }

    [Fact]
    public async Task Create_SharesBreakingTheRules_ReturnInvalidSplit_EXP02()
    {
        var (admin, members, groupId) = await CreateSpace(memberCount: 1);
        var ali = members[0];
        var outsider = await Register("Dışarıdan Biri");

        object[] bodies =
        [
            Body("Yemek", "yemek", 1000, "percent", Share(admin, 500, 5000), Share(ali, 490, 4900)),
            Body("Yemek", "yemek", 1000, "amount", Share(admin, 600), Share(ali, 300)),
            Body("Yemek", "yemek", 100, "equal", Share(admin, 10), Share(ali, 90)),
            Body("Yemek", "yemek", 100, "amount", Share(admin, 50), Share(outsider, 50)),
        ];
        foreach (var body in bodies)
        {
            await ShouldFail(admin, HttpMethod.Post, Expenses(groupId), HttpStatusCode.BadRequest,
                ExpenseErrors.InvalidSplitCode, body);
        }

        (await SendOk(admin, HttpMethod.Get, Expenses(groupId))).GetArrayLength().Should().Be(0);
    }

    [Theory]
    [InlineData(0L, "Market", "amountKurus")]
    [InlineData(-5L, "Market", "amountKurus")]
    [InlineData(null, "Market", "amountKurus")]
    [InlineData(100L, "   ", "description")]
    [InlineData(100L, null, "description")]
    public async Task Create_InvalidAmountOrDescription_ReturnsValidationFailed_EXP01(
        long? amount, string? description, string field)
    {
        var (admin, _, groupId) = await CreateSpace(memberCount: 1);

        using var response = await Send(admin, HttpMethod.Post, Expenses(groupId),
            Body(description, "market", amount, "amount", Share(admin, amount ?? 0)));

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.ErrorCodeAsync()).Should().Be("VALIDATION_FAILED");
        (await response.Content.ReadAsStringAsync()).Should().Contain($"\"{field}\"");
    }

    [Fact]
    public async Task UpdateAndDelete_OnlyCreatorOrAdmin_EXP04()
    {
        var (admin, members, groupId) = await CreateSpace(memberCount: 2);
        var (ali, ece) = (members[0], members[1]);
        var created = await SendOk(ali, HttpMethod.Post, Expenses(groupId), Body(
            "Temizlik", "temizlik", 300, "equal", Share(ali, 100), Share(ece, 100), Share(admin, 100)),
            HttpStatusCode.Created);
        var id = created.GetProperty("id").GetGuid();
        var edit = Body("Temizlik malzemesi", "temizlik", 301, "equal", Share(ali, 151), Share(ece, 150));

        await ShouldFail(ece, HttpMethod.Put, Expense(groupId, id), HttpStatusCode.Forbidden, ExpenseErrors.ForbiddenCode, edit);
        await ShouldFail(ece, HttpMethod.Delete, Expense(groupId, id), HttpStatusCode.Forbidden, ExpenseErrors.ForbiddenCode);

        var updated = await SendOk(ali, HttpMethod.Put, Expense(groupId, id), edit);
        updated.GetProperty("amountKurus").GetInt64().Should().Be(301);
        Shares(updated).Should().Equal((ali.User.Id, 151L), (ece.User.Id, 150L));

        // Yönetici başkasının giderini düzenler; ödeyen değişmez, artık yine ödeyene (Ali) yazılır.
        var byAdmin = await SendOk(admin, HttpMethod.Put, Expense(groupId, id), Body(
            "Temizlik malzemesi", "temizlik", 101, "equal", Share(ece, 50), Share(admin, 50), Share(ali, 1)));
        byAdmin.GetProperty("paidById").GetGuid().Should().Be(ali.User.Id);
        Shares(byAdmin).Should().Equal((ece.User.Id, 50L), (admin.User.Id, 50L), (ali.User.Id, 1L));

        using (var deleted = await Send(admin, HttpMethod.Delete, Expense(groupId, id)))
        {
            deleted.StatusCode.Should().Be(HttpStatusCode.NoContent);
        }

        await ShouldFail(ali, HttpMethod.Put, Expense(groupId, id), HttpStatusCode.NotFound, ExpenseErrors.NotFoundCode, edit);
        (await SendOk(ali, HttpMethod.Get, Expenses(groupId))).GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task Members_ListsSpaceMembers_ForSplitSelection_EXP02()
    {
        var (admin, members, groupId) = await CreateSpace(memberCount: 2);

        var list = await SendOk(members[0], HttpMethod.Get, Members(groupId));

        var users = list.EnumerateArray()
            .Select(m => (m.GetProperty("userId").GetGuid(), m.GetProperty("displayName").GetString())).ToList();
        users.Should().HaveCount(3).And.Contain((admin.User.Id, "Yönetici Ali"));
        users.Select(u => u.Item1).Should().Contain([members[0].User.Id, members[1].User.Id]);
    }

    [Fact]
    public async Task NonMember_GetsSpaceNotFound_SEC03()
    {
        var (admin, _, groupId) = await CreateSpace(memberCount: 0);
        var created = await SendOk(admin, HttpMethod.Post, Expenses(groupId),
            Body("Market", "market", 100, "amount", Share(admin, 100)), HttpStatusCode.Created);
        var id = created.GetProperty("id").GetGuid();
        var outsider = await Register("Dışarıdan Biri");

        await ShouldFail(outsider, HttpMethod.Get, Expenses(groupId), HttpStatusCode.NotFound, SpaceNotFound);
        await ShouldFail(outsider, HttpMethod.Get, Members(groupId), HttpStatusCode.NotFound, SpaceNotFound);
        await ShouldFail(outsider, HttpMethod.Post, Expenses(groupId), HttpStatusCode.NotFound, SpaceNotFound,
            Body("Market", "market", 100, "amount", Share(outsider, 100)));
        await ShouldFail(outsider, HttpMethod.Delete, Expense(groupId, id), HttpStatusCode.NotFound, SpaceNotFound);
    }

    private static object Body(string? description, string category, long? amountKurus, string splitType,
        params object[] shares) => new { description, category, amountKurus, splitType, shares };

    private static object Share(AuthResponse user, long amountKurus, int? percentBp = null) =>
        percentBp is null
            ? new { userId = user.User.Id, amountKurus }
            : new { userId = user.User.Id, amountKurus, percentBp };

    private static List<(Guid, long)> Shares(JsonElement expense) =>
        expense.GetProperty("shares").EnumerateArray()
            .Select(s => (s.GetProperty("userId").GetGuid(), s.GetProperty("amountKurus").GetInt64())).ToList();

    /// <summary>Yönetici alanı kurar, diğerleri üye olarak eklenir.</summary>
    private async Task<(AuthResponse Admin, AuthResponse[] Members, Guid GroupId)> CreateSpace(int memberCount)
    {
        var admin = await Register("Yönetici Ali");
        var members = new AuthResponse[memberCount];
        for (var i = 0; i < memberCount; i++) members[i] = await Register($"Üye {i + 1}");

        using var response = await Send(admin, HttpMethod.Post, "/api/groups", new { name = "Gider Evi", type = "Ev", capacity = 6 });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var space = (await response.Content.ReadFromJsonAsync<SpaceDetails>(new JsonSerializerOptions(JsonSerializerDefaults.Web)
        {
            Converters = { new System.Text.Json.Serialization.JsonStringEnumConverter() },
        }))!;
        foreach (var member in members) await fixture.SeedAsync(TestData.NewMembership(space.Id, member.User.Id));
        return (admin, members, space.Id);
    }

    private async Task<AuthResponse> Register(string displayName)
    {
        using var response = await _client.RegisterAsync(displayName: displayName);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<AuthResponse>())!;
    }

    private async Task<JsonElement> SendOk(AuthResponse auth, HttpMethod method, string path, object? body = null,
        HttpStatusCode status = HttpStatusCode.OK)
    {
        using var response = await Send(auth, method, path, body);
        var raw = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(status, raw);
        return JsonDocument.Parse(raw).RootElement.Clone();
    }

    private async Task ShouldFail(AuthResponse auth, HttpMethod method, string path, HttpStatusCode status, string code,
        object? body = null)
    {
        using var response = await Send(auth, method, path, body);
        response.StatusCode.Should().Be(status, $"{method} {path}");
        (await response.ErrorCodeAsync()).Should().Be(code, $"{method} {path}");
    }

    private async Task<HttpResponseMessage> Send(AuthResponse auth, HttpMethod method, string path, object? body = null)
    {
        using var request = new HttpRequestMessage(method, path);
        request.Headers.Authorization = new("Bearer", auth.AccessToken);
        if (body is not null) request.Content = JsonContent.Create(body);
        return await _client.SendAsync(request);
    }
}

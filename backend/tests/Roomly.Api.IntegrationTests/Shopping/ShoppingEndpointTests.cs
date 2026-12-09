using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Roomly.Api.Features.Auth.Dtos;
using Roomly.Api.Features.Groups;
using Roomly.Api.Features.Groups.Dtos;
using Roomly.Api.Features.Shopping;
using Roomly.Api.Features.Shopping.Dtos;
using Roomly.Api.IntegrationTests.Infrastructure;

namespace Roomly.Api.IntegrationTests.Shopping;

[Collection(PostgresCollection.Name)]
public sealed class ShoppingEndpointTests(PostgresFixture fixture)
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        Converters = { new JsonStringEnumConverter() },
    };

    private readonly HttpClient _client = ApiFactory.For(fixture).CreateClient();

    [Fact]
    public async Task AddMarkAndList_ShowsWhoAddedAndWhoBought_InListOrder_SHOP01()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();

        var milk = await AddOk(member, groupId, "  Süt ", " 2 litre ");
        var bread = await AddOk(admin, groupId, "Ekmek");
        var eggs = await AddOk(member, groupId, "Yumurta", "");
        milk.Name.Should().Be("Süt");
        milk.Quantity.Should().Be("2 litre");
        eggs.Quantity.Should().BeNull();
        milk.AddedBy.Should().Be(new ShoppingUser(member.User.Id, "Üye Ayşe"));
        milk.BoughtBy.Should().BeNull();

        var bought = await SendOk<ShoppingItemResponse>(admin, HttpMethod.Put, Bought(groupId, milk.Id));
        bought.BoughtBy.Should().Be(new ShoppingUser(admin.User.Id, "Yönetici Ali"));
        bought.BoughtAt.Should().NotBeNull();
        bought.AddedBy.Id.Should().Be(member.User.Id);

        var list = await SendOk<List<ShoppingItemResponse>>(member, HttpMethod.Get, Items(groupId));
        list.Select(i => i.Name).Should().Equal("Ekmek", "Yumurta", "Süt");
        list.Single(i => i.Id == milk.Id).BoughtBy!.DisplayName.Should().Be("Yönetici Ali");
        list.Single(i => i.Id == bread.Id).CanDelete.Should().BeFalse("ekleyen yönetici, istek sahibi üye");
        list.Single(i => i.Id == eggs.Id).CanDelete.Should().BeTrue();
    }

    [Fact]
    public async Task Add_Returns201WithLocation_SHOP02()
    {
        var (admin, _, groupId) = await CreateSpaceWithMember();

        using var response = await Send(admin, HttpMethod.Post, Items(groupId), new { name = "Deterjan" });

        response.StatusCode.Should().Be(HttpStatusCode.Created);
        response.Headers.Location!.AbsolutePath.Should().Be(Items(groupId));
        (await response.Content.ReadFromJsonAsync<ShoppingItemResponse>(Json))!.CanDelete.Should().BeTrue();
    }

    [Theory]
    [InlineData(null, null, "name")]
    [InlineData("   ", null, "name")]
    [InlineData(101, null, "name")]
    [InlineData("Süt", 51, "quantity")]
    public async Task Add_WithInvalidInput_ReturnsValidationFailed_SHOP03(object? name, object? quantity, string field)
    {
        var (admin, _, groupId) = await CreateSpaceWithMember();
        var body = new
        {
            name = name is int n ? new string('a', n) : (string?)name,
            quantity = quantity is int q ? new string('b', q) : (string?)quantity,
        };

        using var response = await Send(admin, HttpMethod.Post, Items(groupId), body);

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.ErrorCodeAsync()).Should().Be("VALIDATION_FAILED");
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        problem.GetProperty("errors").TryGetProperty(field, out _).Should().BeTrue();
    }

    [Fact]
    public async Task MarkBought_IsIdempotentAndKeepsFirstBuyer_EvenWhenConcurrent_SHOP04()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var item = await AddOk(admin, groupId, "Peynir");

        var responses = await Task.WhenAll(
            Send(admin, HttpMethod.Put, Bought(groupId, item.Id)),
            Send(member, HttpMethod.Put, Bought(groupId, item.Id)));
        try
        {
            responses.Should().AllSatisfy(r => r.StatusCode.Should().Be(HttpStatusCode.OK));
            var bodies = await Task.WhenAll(responses.Select(r => r.Content.ReadFromJsonAsync<ShoppingItemResponse>(Json)));
            bodies.Select(b => b!.BoughtBy).Distinct().Should().ContainSingle("yarışta tek alıcı kalır");
            bodies.Select(b => b!.BoughtAt).Distinct().Should().ContainSingle();
        }
        finally
        {
            foreach (var response in responses) response.Dispose();
        }

        var again = await SendOk<ShoppingItemResponse>(member, HttpMethod.Put, Bought(groupId, item.Id));
        var stored = await SendOk<List<ShoppingItemResponse>>(admin, HttpMethod.Get, Items(groupId));
        again.BoughtBy.Should().Be(stored.Single().BoughtBy);
    }

    [Fact]
    public async Task BoughtByAndBoughtAt_MustBeSetTogether_SHOP04()
    {
        var (admin, _, groupId) = await CreateSpaceWithMember();
        var item = new ShoppingItem
        {
            Id = Guid.NewGuid(),
            GroupId = groupId,
            Name = "Süt",
            AddedByUserId = admin.User.Id,
            AddedAt = TestData.Now,
            BoughtByUserId = admin.User.Id,
        };

        var error = await fixture.InsertRejectedAsync(item);

        error.ShouldViolate(DbAssert.CheckViolation, ShoppingDbNames.ItemsBoughtPair);
    }

    [Fact]
    public async Task UnmarkBought_ClearsBuyer_AndAnyMemberCanUndo_SHOP05()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var item = await AddOk(admin, groupId, "Çay");
        await SendOk<ShoppingItemResponse>(admin, HttpMethod.Put, Bought(groupId, item.Id));

        var undone = await SendOk<ShoppingItemResponse>(member, HttpMethod.Delete, Bought(groupId, item.Id));
        var undoneAgain = await SendOk<ShoppingItemResponse>(member, HttpMethod.Delete, Bought(groupId, item.Id));

        undone.BoughtBy.Should().BeNull();
        undone.BoughtAt.Should().BeNull();
        undoneAgain.Should().Be(undone);
    }

    [Fact]
    public async Task Delete_AllowedForAdderAndAdmin_ForbiddenForOtherMembers_SHOP06()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var byAdmin = await AddOk(admin, groupId, "Yağ");
        var byMember = await AddOk(member, groupId, "Tuz");
        var byMemberForAdmin = await AddOk(member, groupId, "Şeker");

        using (var forbidden = await Send(member, HttpMethod.Delete, Item(groupId, byAdmin.Id)))
        {
            forbidden.StatusCode.Should().Be(HttpStatusCode.Forbidden);
            (await forbidden.ErrorCodeAsync()).Should().Be(ShoppingErrors.ForbiddenCode);
        }

        using (var own = await Send(member, HttpMethod.Delete, Item(groupId, byMember.Id)))
        {
            own.StatusCode.Should().Be(HttpStatusCode.NoContent);
        }

        using (var asAdmin = await Send(admin, HttpMethod.Delete, Item(groupId, byMemberForAdmin.Id)))
        {
            asAdmin.StatusCode.Should().Be(HttpStatusCode.NoContent);
        }

        using (var gone = await Send(admin, HttpMethod.Delete, Item(groupId, byMember.Id)))
        {
            gone.StatusCode.Should().Be(HttpStatusCode.NotFound);
            (await gone.ErrorCodeAsync()).Should().Be(ShoppingErrors.ItemNotFoundCode);
        }

        var remaining = await SendOk<List<ShoppingItemResponse>>(admin, HttpMethod.Get, Items(groupId));
        remaining.Select(i => i.Id).Should().Equal(byAdmin.Id);
    }

    [Fact]
    public async Task OutsidersAndOtherGroupsItems_AreHidden_AndAnonymousIsUnauthorized_SHOP07()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var (otherAdmin, _, otherGroupId) = await CreateSpaceWithMember();
        var outsider = await _client.RegisterOkAsync();
        var item = await AddOk(admin, groupId, "Kahve");
        var otherItem = await AddOk(otherAdmin, otherGroupId, "Su");

        foreach (var (method, path, body) in Requests(groupId, item.Id))
        {
            using var response = await Send(outsider, method, path, body);
            response.StatusCode.Should().Be(HttpStatusCode.NotFound, $"{method} {path}");
            (await response.ErrorCodeAsync()).Should().Be("SPACE_NOT_FOUND");
        }

        foreach (var path in new[] { Bought(groupId, otherItem.Id), Item(groupId, otherItem.Id) })
        {
            using var response = await Send(admin, HttpMethod.Delete, path);
            response.StatusCode.Should().Be(HttpStatusCode.NotFound);
            (await response.ErrorCodeAsync()).Should().Be(ShoppingErrors.ItemNotFoundCode);
        }

        using (var leave = await Send(member, HttpMethod.Post, $"/api/groups/{groupId}/leave"))
        {
            leave.StatusCode.Should().Be(HttpStatusCode.OK);
        }

        using (var afterLeave = await Send(member, HttpMethod.Get, Items(groupId)))
        {
            afterLeave.StatusCode.Should().Be(HttpStatusCode.NotFound);
        }

        using var anonymous = await _client.GetAsync(Items(groupId));
        anonymous.StatusCode.Should().Be(HttpStatusCode.Unauthorized);

        await using var db = fixture.CreateContext();
        (await db.Set<ShoppingItem>().SingleAsync(i => i.Id == otherItem.Id)).BoughtAt.Should().BeNull();
    }

    private static IEnumerable<(HttpMethod, string, object?)> Requests(Guid groupId, Guid itemId) =>
    [
        (HttpMethod.Get, Items(groupId), null),
        (HttpMethod.Post, Items(groupId), new { name = "Süt" }),
        (HttpMethod.Put, Bought(groupId, itemId), null),
        (HttpMethod.Delete, Bought(groupId, itemId), null),
        (HttpMethod.Delete, Item(groupId, itemId), null),
    ];

    private static string Items(Guid groupId) => $"/api/groups/{groupId}/shopping-items";

    private static string Item(Guid groupId, Guid itemId) => $"{Items(groupId)}/{itemId}";

    private static string Bought(Guid groupId, Guid itemId) => $"{Item(groupId, itemId)}/bought";

    /// <summary>Yönetici alanı kurar, ikinci kullanıcı üye olarak eklenir.</summary>
    private async Task<(AuthResponse Admin, AuthResponse Member, Guid GroupId)> CreateSpaceWithMember()
    {
        var admin = await Register("Yönetici Ali");
        var member = await Register("Üye Ayşe");
        using var response = await Send(admin, HttpMethod.Post, "/api/groups", new { name = "Alışveriş Evi", type = "Ev", capacity = 5 });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var space = (await response.Content.ReadFromJsonAsync<SpaceDetails>(Json))!;
        await fixture.SeedAsync(TestData.NewMembership(space.Id, member.User.Id));
        return (admin, member, space.Id);
    }

    private async Task<AuthResponse> Register(string displayName)
    {
        using var response = await _client.RegisterAsync(displayName: displayName);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<AuthResponse>())!;
    }

    private async Task<ShoppingItemResponse> AddOk(AuthResponse auth, Guid groupId, string name, string? quantity = null)
    {
        using var response = await Send(auth, HttpMethod.Post, Items(groupId), new { name, quantity });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<ShoppingItemResponse>(Json))!;
    }

    private async Task<T> SendOk<T>(AuthResponse auth, HttpMethod method, string path)
    {
        using var response = await Send(auth, method, path);
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<T>(Json))!;
    }

    private async Task<HttpResponseMessage> Send(AuthResponse auth, HttpMethod method, string path, object? body = null)
    {
        using var request = new HttpRequestMessage(method, path);
        request.Headers.Authorization = new("Bearer", auth.AccessToken);
        if (body is not null) request.Content = JsonContent.Create(body);
        return await _client.SendAsync(request);
    }
}

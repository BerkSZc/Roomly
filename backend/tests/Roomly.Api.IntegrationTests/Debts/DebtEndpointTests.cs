using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using FluentAssertions;
using Roomly.Api.Features.Auth.Dtos;
using Roomly.Api.Features.Debts;
using Roomly.Api.Features.Debts.Dtos;
using Roomly.Api.Features.Groups.Dtos;
using Roomly.Api.IntegrationTests.Infrastructure;

namespace Roomly.Api.IntegrationTests.Debts;

[Collection(PostgresCollection.Name)]
public sealed class DebtEndpointTests(PostgresFixture fixture)
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        Converters = { new JsonStringEnumConverter() },
    };

    private readonly HttpClient _client = ApiFactory.For(fixture).CreateClient();

    [Fact]
    public async Task AddListAndBalances_ShowPartiesAndNetAmounts_DEBT01()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();

        var market = await AddOk(admin, groupId, member.User.Id, admin.User.Id, 150m, "  Ortak market  ");
        var taxi = await AddOk(member, groupId, admin.User.Id, member.User.Id, 50m, "Taksi");
        market.Description.Should().Be("Ortak market");
        market.Status.Should().Be(DebtStatus.Open);
        market.Debtor.Should().Be(new DebtPerson(member.User.Id, "Üye Ayşe"));
        market.Creditor.Should().Be(new DebtPerson(admin.User.Id, "Yönetici Ali"));
        market.CreatedBy.Id.Should().Be(admin.User.Id);
        market.SettledAt.Should().BeNull();

        var forAdmin = await Overview(admin, groupId);
        forAdmin.Members.Should().Equal(new DebtPerson(member.User.Id, "Üye Ayşe"));
        forAdmin.Debts.Select(d => d.Id).Should().Equal(taxi.Id, market.Id);
        forAdmin.Balances.Should().Equal(new DebtBalance(new DebtPerson(member.User.Id, "Üye Ayşe"), 100m));
        forAdmin.Debts.Single(d => d.Id == market.Id).CanConfirm.Should().BeTrue("alacaklı yönetici");
        forAdmin.Debts.Single(d => d.Id == market.Id).CanRequestSettlement.Should().BeFalse();

        var forMember = await Overview(member, groupId);
        forMember.Balances.Should().Equal(new DebtBalance(new DebtPerson(admin.User.Id, "Yönetici Ali"), -100m));
        forMember.Debts.Single(d => d.Id == market.Id).CanRequestSettlement.Should().BeTrue("borçlu üye");
        forMember.Debts.Single(d => d.Id == market.Id).CanDelete.Should().BeFalse("kaydı yönetici açtı");
    }

    [Fact]
    public async Task Add_Returns201WithLocation_DEBT02()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();

        using var response = await Send(admin, HttpMethod.Post, DebtsPath(groupId), new
        {
            debtorUserId = member.User.Id,
            creditorUserId = admin.User.Id,
            amount = 99.90m,
            description = "Deterjan",
        });

        response.StatusCode.Should().Be(HttpStatusCode.Created);
        response.Headers.Location!.AbsolutePath.Should().Be(DebtsPath(groupId));
        var debt = (await response.Content.ReadFromJsonAsync<DebtResponse>(Json))!;
        debt.Amount.Should().Be(99.90m);
        debt.CanDelete.Should().BeTrue();
    }

    [Theory]
    [InlineData(0.0, "Market", "amount")]
    [InlineData(-5.0, "Market", "amount")]
    [InlineData(1000000.0, "Market", "amount")]
    [InlineData(1.005, "Market", "amount")]
    [InlineData(100.0, "   ", "description")]
    [InlineData(100.0, null, "description")]
    public async Task Add_WithInvalidInput_ReturnsValidationFailed_DEBT03(
        double amount, string? description, string field)
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var body = new
        {
            debtorUserId = member.User.Id,
            creditorUserId = admin.User.Id,
            amount = (decimal)amount,
            description,
        };

        using var response = await Send(admin, HttpMethod.Post, DebtsPath(groupId), body);

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.ErrorCodeAsync()).Should().Be("VALIDATION_FAILED");
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        problem.GetProperty("errors").TryGetProperty(field, out _).Should().BeTrue();
    }

    [Fact]
    public async Task Add_WhenRequesterIsNotPartyOrPartyIsNotMember_IsRejected_DEBT02()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var outsider = await _client.RegisterOkAsync();

        using (var notParty = await Send(admin, HttpMethod.Post, DebtsPath(groupId), new
        {
            debtorUserId = member.User.Id,
            creditorUserId = outsider.User.Id,
            amount = 10m,
            description = "Market",
        }))
        {
            notParty.StatusCode.Should().Be(HttpStatusCode.Forbidden);
            (await notParty.ErrorCodeAsync()).Should().Be(DebtErrors.ForbiddenCode);
        }

        using var notMember = await Send(admin, HttpMethod.Post, DebtsPath(groupId), new
        {
            debtorUserId = outsider.User.Id,
            creditorUserId = admin.User.Id,
            amount = 10m,
            description = "Market",
        });

        notMember.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await notMember.ErrorCodeAsync()).Should().Be(DebtErrors.PartyNotMemberCode);
    }

    [Fact]
    public async Task SettleRequestAndConfirm_CloseTheDebt_AndAreIdempotent_DEBT04_DEBT05()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var debt = await AddOk(admin, groupId, member.User.Id, admin.User.Id, 120m, "Fatura");

        using (var byCreditor = await Send(admin, HttpMethod.Post, ActionPath(groupId, debt.Id, "settle-request")))
        {
            byCreditor.StatusCode.Should().Be(HttpStatusCode.Forbidden);
            (await byCreditor.ErrorCodeAsync()).Should().Be(DebtErrors.ForbiddenCode);
        }

        var pending = await SendOk<DebtResponse>(member, HttpMethod.Post, ActionPath(groupId, debt.Id, "settle-request"));
        var pendingAgain = await SendOk<DebtResponse>(member, HttpMethod.Post, ActionPath(groupId, debt.Id, "settle-request"));
        pending.Status.Should().Be(DebtStatus.PendingConfirmation);
        pending.SettlementRequestedAt.Should().NotBeNull();
        pendingAgain.SettlementRequestedAt.Should().Be(pending.SettlementRequestedAt, "ilk bildirim korunur");

        var responses = await Task.WhenAll(
            Send(admin, HttpMethod.Post, ActionPath(groupId, debt.Id, "confirm")),
            Send(admin, HttpMethod.Post, ActionPath(groupId, debt.Id, "confirm")));
        try
        {
            responses.Should().AllSatisfy(r => r.StatusCode.Should().Be(HttpStatusCode.OK));
            var bodies = await Task.WhenAll(responses.Select(r => r.Content.ReadFromJsonAsync<DebtResponse>(Json)));
            bodies.Select(b => b!.SettledAt).Distinct().Should().ContainSingle("yarışta tek kapanış zamanı kalır");
            bodies.Should().AllSatisfy(b => b!.Status.Should().Be(DebtStatus.Settled));
        }
        finally
        {
            foreach (var response in responses) response.Dispose();
        }

        var overview = await Overview(member, groupId);
        overview.Balances.Should().BeEmpty("kapanmış borç bakiyeye girmez");
        overview.Debts.Single().CanRequestSettlement.Should().BeFalse();
    }

    [Fact]
    public async Task Reject_ReopensTheDebt_AndNeedsAPendingRequest_DEBT06()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var debt = await AddOk(admin, groupId, member.User.Id, admin.User.Id, 80m, "Su");

        using (var whenOpen = await Send(admin, HttpMethod.Post, ActionPath(groupId, debt.Id, "reject")))
        {
            whenOpen.StatusCode.Should().Be(HttpStatusCode.Conflict);
            (await whenOpen.ErrorCodeAsync()).Should().Be(DebtErrors.NotPendingCode);
        }

        await SendOk<DebtResponse>(member, HttpMethod.Post, ActionPath(groupId, debt.Id, "settle-request"));

        using (var byDebtor = await Send(member, HttpMethod.Post, ActionPath(groupId, debt.Id, "reject")))
        {
            byDebtor.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        }

        var reopened = await SendOk<DebtResponse>(admin, HttpMethod.Post, ActionPath(groupId, debt.Id, "reject"));

        reopened.Status.Should().Be(DebtStatus.Open);
        reopened.SettlementRequestedAt.Should().BeNull();
        (await Overview(member, groupId)).Balances.Should().ContainSingle();
    }

    [Fact]
    public async Task Delete_AllowedForCreatorAndAdmin_ForbiddenForOthers_AndNotWhenSettled_DEBT07()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var byMember = await AddOk(member, groupId, member.User.Id, admin.User.Id, 30m, "Ekmek");
        var byAdmin = await AddOk(admin, groupId, member.User.Id, admin.User.Id, 40m, "Çay");
        var settled = await AddOk(member, groupId, member.User.Id, admin.User.Id, 50m, "Kahve");
        await SendOk<DebtResponse>(admin, HttpMethod.Post, ActionPath(groupId, settled.Id, "confirm"));

        using (var own = await Send(member, HttpMethod.Delete, DebtPath(groupId, byMember.Id)))
        {
            own.StatusCode.Should().Be(HttpStatusCode.NoContent);
        }

        using (var asAdmin = await Send(admin, HttpMethod.Delete, DebtPath(groupId, byAdmin.Id)))
        {
            asAdmin.StatusCode.Should().Be(HttpStatusCode.NoContent);
        }

        using (var closed = await Send(member, HttpMethod.Delete, DebtPath(groupId, settled.Id)))
        {
            closed.StatusCode.Should().Be(HttpStatusCode.Conflict);
            (await closed.ErrorCodeAsync()).Should().Be(DebtErrors.AlreadySettledCode);
        }

        using (var gone = await Send(admin, HttpMethod.Delete, DebtPath(groupId, byMember.Id)))
        {
            gone.StatusCode.Should().Be(HttpStatusCode.NotFound);
            (await gone.ErrorCodeAsync()).Should().Be(DebtErrors.NotFoundCode);
        }

        (await Overview(admin, groupId)).Debts.Select(d => d.Id).Should().Equal(settled.Id);
    }

    [Fact]
    public async Task OutsidersAndOtherGroupsDebts_AreHidden_AndAnonymousIsUnauthorized_DEBT09()
    {
        var (admin, member, groupId) = await CreateSpaceWithMember();
        var (otherAdmin, otherMember, otherGroupId) = await CreateSpaceWithMember();
        var outsider = await _client.RegisterOkAsync();
        var debt = await AddOk(admin, groupId, member.User.Id, admin.User.Id, 60m, "Kargo");
        var otherDebt = await AddOk(otherAdmin, otherGroupId, otherMember.User.Id, otherAdmin.User.Id, 70m, "Pizza");

        foreach (var (method, path, body) in Requests(groupId, debt.Id, member.User.Id, admin.User.Id))
        {
            using var response = await Send(outsider, method, path, body);
            response.StatusCode.Should().Be(HttpStatusCode.NotFound, $"{method} {path}");
            (await response.ErrorCodeAsync()).Should().Be("SPACE_NOT_FOUND");
        }

        foreach (var path in new[] { ActionPath(groupId, otherDebt.Id, "confirm"), DebtPath(groupId, otherDebt.Id) })
        {
            using var response = await Send(
                admin, path.EndsWith("confirm", StringComparison.Ordinal) ? HttpMethod.Post : HttpMethod.Delete, path);
            response.StatusCode.Should().Be(HttpStatusCode.NotFound);
            (await response.ErrorCodeAsync()).Should().Be(DebtErrors.NotFoundCode);
        }

        using (var leave = await Send(member, HttpMethod.Post, $"/api/groups/{groupId}/leave"))
        {
            leave.StatusCode.Should().Be(HttpStatusCode.OK);
        }

        using (var afterLeave = await Send(member, HttpMethod.Get, DebtsPath(groupId)))
        {
            afterLeave.StatusCode.Should().Be(HttpStatusCode.NotFound);
        }

        using var anonymous = await _client.GetAsync(DebtsPath(groupId));
        anonymous.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Database_RejectsNonPositiveAmountAndSamePartyOnBothSides_DEBT03_DEBT02()
    {
        var user = TestData.NewUser();
        var other = TestData.NewUser("İkinci Kullanıcı");
        var group = TestData.NewGroup();
        await fixture.SeedAsync(user, other, group, TestData.NewMembership(group.Id, user.Id));

        var zeroAmount = await fixture.InsertRejectedAsync(NewDebt(group.Id, user.Id, other.Id, 0m));
        var samePerson = await fixture.InsertRejectedAsync(NewDebt(group.Id, user.Id, user.Id, 10m));

        zeroAmount.ShouldViolate(DbAssert.CheckViolation, DebtsDbNames.DebtsAmountPositive);
        samePerson.ShouldViolate(DbAssert.CheckViolation, DebtsDbNames.DebtsPartiesDiffer);
    }

    private static Debt NewDebt(Guid groupId, Guid debtorId, Guid creditorId, decimal amount) => new()
    {
        Id = Guid.NewGuid(),
        GroupId = groupId,
        DebtorUserId = debtorId,
        CreditorUserId = creditorId,
        Amount = amount,
        Description = "Market",
        CreatedByUserId = debtorId,
        CreatedAt = TestData.Now,
    };

    private static IEnumerable<(HttpMethod, string, object?)> Requests(
        Guid groupId, Guid debtId, Guid debtorId, Guid creditorId) =>
    [
        (HttpMethod.Get, DebtsPath(groupId), null),
        (HttpMethod.Post, DebtsPath(groupId),
            new { debtorUserId = debtorId, creditorUserId = creditorId, amount = 10m, description = "Market" }),
        (HttpMethod.Post, ActionPath(groupId, debtId, "settle-request"), null),
        (HttpMethod.Post, ActionPath(groupId, debtId, "confirm"), null),
        (HttpMethod.Post, ActionPath(groupId, debtId, "reject"), null),
        (HttpMethod.Delete, DebtPath(groupId, debtId), null),
    ];

    private static string DebtsPath(Guid groupId) => $"/api/groups/{groupId}/debts";

    private static string DebtPath(Guid groupId, Guid debtId) => $"{DebtsPath(groupId)}/{debtId}";

    private static string ActionPath(Guid groupId, Guid debtId, string action) => $"{DebtPath(groupId, debtId)}/{action}";

    /// <summary>Yönetici alanı kurar, ikinci kullanıcı üye olarak eklenir.</summary>
    private async Task<(AuthResponse Admin, AuthResponse Member, Guid GroupId)> CreateSpaceWithMember()
    {
        var admin = await Register("Yönetici Ali");
        var member = await Register("Üye Ayşe");
        using var response = await Send(
            admin, HttpMethod.Post, "/api/groups", new { name = "Borç Evi", type = "Ev", capacity = 5 });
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

    private Task<DebtOverviewResponse> Overview(AuthResponse auth, Guid groupId) =>
        SendOk<DebtOverviewResponse>(auth, HttpMethod.Get, DebtsPath(groupId));

    private async Task<DebtResponse> AddOk(
        AuthResponse auth, Guid groupId, Guid debtorId, Guid creditorId, decimal amount, string description)
    {
        using var response = await Send(auth, HttpMethod.Post, DebtsPath(groupId), new
        {
            debtorUserId = debtorId,
            creditorUserId = creditorId,
            amount,
            description,
        });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<DebtResponse>(Json))!;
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

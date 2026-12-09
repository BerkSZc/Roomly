using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Roomly.Api.Features.Auth.Dtos;
using Roomly.Api.Features.Groups.Dtos;
using Roomly.Api.Features.Rules;
using Roomly.Api.Features.Rules.Dtos;
using Roomly.Api.IntegrationTests.Infrastructure;

namespace Roomly.Api.IntegrationTests.Rules;

[Collection(PostgresCollection.Name)]
public sealed class RulesEndpointTests(PostgresFixture fixture)
{
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        Converters = { new JsonStringEnumConverter() },
    };

    private readonly HttpClient _client = ApiFactory.For(fixture).CreateClient();

    [Fact]
    public async Task ProposeAndList_ShowsProposerYesAndPendingFirst_RULE01()
    {
        var (members, groupId) = await CreateSpace(4);
        var older = await Propose(members[1], groupId, "Bulaşıklar aynı gün yıkanır");
        await VoteOk(members[0], groupId, older.Id, approve: true);
        await VoteOk(members[2], groupId, older.Id, approve: true);
        var pending = await Propose(members[0], groupId, "22:00'den sonra sessizlik");

        var list = await SendOk<List<RuleProposalResponse>>(members[3], HttpMethod.Get, Rules(groupId));

        list.Select(r => r.Id).Should().Equal(pending.Id, older.Id);
        var first = list[0];
        first.Status.Should().Be(RuleStatus.Pending);
        first.ProposedBy.Should().Be(new RuleUser(members[0].User.Id, "Üye 0"));
        first.Votes.Should().ContainSingle().Which.Should().Match<RuleVoteResponse>(v => v.Approve && v.User.Id == members[0].User.Id);
        first.Should().BeEquivalentTo(new { YesCount = 1, NoCount = 0, RequiredYes = 3, MemberCount = 4 });
        first.MyVote.Should().BeNull("istek sahibi henüz oy vermedi");
        list[1].Status.Should().Be(RuleStatus.Accepted);
        list[1].RequiredYes.Should().BeNull();
    }

    [Fact]
    public async Task Propose_Returns201AndTrimsText_RULE02()
    {
        var (members, groupId) = await CreateSpace(2);

        using var response = await Send(members[0], HttpMethod.Post, Rules(groupId), new { text = "  Misafir 23:00'e kadar  " });

        response.StatusCode.Should().Be(HttpStatusCode.Created);
        response.Headers.Location!.AbsolutePath.Should().Be(Rules(groupId));
        var rule = (await response.Content.ReadFromJsonAsync<RuleProposalResponse>(Json))!;
        rule.Text.Should().Be("Misafir 23:00'e kadar");
        rule.MyVote.Should().BeTrue();
        rule.Status.Should().Be(RuleStatus.Pending);
    }

    [Theory]
    [InlineData("rules", "{\"text\":\"   \"}", "text")]
    [InlineData("rules", "{\"text\":null}", "text")]
    [InlineData("votes", "{}", "approve")]
    public async Task InvalidBodies_ReturnValidationFailed_RULE02_RULE03(string target, string body, string field)
    {
        var (members, groupId) = await CreateSpace(2);
        var rule = await Propose(members[0], groupId, "Kural");
        var path = target == "rules" ? Rules(groupId) : Votes(groupId, rule.Id);

        using var request = new HttpRequestMessage(HttpMethod.Post, path)
        {
            Content = new StringContent(body, System.Text.Encoding.UTF8, "application/json"),
        };
        request.Headers.Authorization = new("Bearer", members[1].AccessToken);
        using var response = await _client.SendAsync(request);

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.ErrorCodeAsync()).Should().Be("VALIDATION_FAILED");
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        problem.GetProperty("errors").TryGetProperty(field, out _).Should().BeTrue();
    }

    [Fact]
    public async Task Vote_ReachingMajority_AcceptsAndSetsDecidedAt_RULE04()
    {
        var (members, groupId) = await CreateSpace(4);
        var rule = await Propose(members[0], groupId, "Ortak alan her pazar temizlenir");

        var afterSecond = await VoteOk(members[1], groupId, rule.Id, approve: true);
        afterSecond.Status.Should().Be(RuleStatus.Pending);
        afterSecond.Should().BeEquivalentTo(new { YesCount = 2, RequiredYes = 3, MyVote = true });

        var accepted = await VoteOk(members[2], groupId, rule.Id, approve: true);
        accepted.Status.Should().Be(RuleStatus.Accepted);
        accepted.DecidedAt.Should().NotBeNull();
        accepted.YesCount.Should().Be(3);
    }

    [Fact]
    public async Task Vote_WhenMajorityBecomesUnreachable_Rejects_RULE04()
    {
        var (members, groupId) = await CreateSpace(4);
        var rule = await Propose(members[0], groupId, "Evde evcil hayvan yok");

        (await VoteOk(members[1], groupId, rule.Id, approve: false)).Status.Should().Be(RuleStatus.Pending);
        var rejected = await VoteOk(members[2], groupId, rule.Id, approve: false);

        rejected.Status.Should().Be(RuleStatus.Rejected);
        rejected.Should().BeEquivalentTo(new { YesCount = 1, NoCount = 2 });
        rejected.DecidedAt.Should().NotBeNull();
    }

    [Fact]
    public async Task Propose_InSingleMemberSpace_IsAcceptedImmediately_RULE04()
    {
        var (members, groupId) = await CreateSpace(1);

        var rule = await Propose(members[0], groupId, "Işıklar kapatılır");

        rule.Status.Should().Be(RuleStatus.Accepted);
        rule.DecidedAt.Should().NotBeNull();
    }

    [Fact]
    public async Task Vote_OnDecidedRule_ReturnsRuleNotPendingAndKeepsStatus_RULE05()
    {
        var (members, groupId) = await CreateSpace(2);
        var rule = await Propose(members[0], groupId, "Çöp her akşam çıkar");
        await VoteOk(members[1], groupId, rule.Id, approve: false);

        using var response = await Send(members[1], HttpMethod.Post, Votes(groupId, rule.Id), new { approve = true });

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await response.ErrorCodeAsync()).Should().Be(RulesErrors.RuleNotPendingCode);
        var stored = await SendOk<List<RuleProposalResponse>>(members[0], HttpMethod.Get, Rules(groupId));
        stored.Single().Should().BeEquivalentTo(new { Status = RuleStatus.Rejected, YesCount = 1, NoCount = 1 });
    }

    [Fact]
    public async Task Vote_Twice_IncludingProposer_ReturnsAlreadyVoted_RULE06()
    {
        var (members, groupId) = await CreateSpace(4);
        var rule = await Propose(members[0], groupId, "Banyo sırası");
        await VoteOk(members[1], groupId, rule.Id, approve: true);

        foreach (var member in new[] { members[0], members[1] })
        {
            using var again = await Send(member, HttpMethod.Post, Votes(groupId, rule.Id), new { approve = false });
            again.StatusCode.Should().Be(HttpStatusCode.Conflict);
            (await again.ErrorCodeAsync()).Should().Be(RulesErrors.AlreadyVotedCode);
        }

        var stored = await SendOk<List<RuleProposalResponse>>(members[2], HttpMethod.Get, Rules(groupId));
        stored.Single().Should().BeEquivalentTo(new { YesCount = 2, NoCount = 0, Status = RuleStatus.Pending });
    }

    [Fact]
    public async Task DuplicateVoteRow_IsRejectedByPrimaryKey_RULE06()
    {
        var (members, groupId) = await CreateSpace(2);
        var rule = await Propose(members[0], groupId, "Kural");

        var error = await fixture.InsertRejectedAsync(new RuleVote
        {
            RuleId = rule.Id,
            UserId = members[0].User.Id,
            Approve = false,
            VotedAt = TestData.Now,
        });

        error.ShouldViolate(DbAssert.UniqueViolation, RulesDbNames.VotesPrimaryKey);
    }

    [Fact]
    public async Task ConcurrentVotes_FromSameUser_CountOnce_RULE07()
    {
        var (members, groupId) = await CreateSpace(5);
        var rule = await Propose(members[0], groupId, "Misafir bildirimi");

        var responses = await Task.WhenAll(Enumerable.Range(0, 4).Select(_ =>
            Send(members[1], HttpMethod.Post, Votes(groupId, rule.Id), new { approve = true })));
        try
        {
            responses.Count(r => r.StatusCode == HttpStatusCode.OK).Should().Be(1);
            responses.Count(r => r.StatusCode == HttpStatusCode.Conflict).Should().Be(3);
        }
        finally
        {
            foreach (var response in responses) response.Dispose();
        }

        await using var db = fixture.CreateContext();
        (await db.Set<RuleVote>().CountAsync(v => v.RuleId == rule.Id)).Should().Be(2);
    }

    [Fact]
    public async Task ConcurrentDecidingVotes_DecideOnce_AndLaterVoterGetsNotPending_RULE07()
    {
        var (members, groupId) = await CreateSpace(3);
        var rule = await Propose(members[0], groupId, "Buzdolabı rafları paylaşılır");

        var responses = await Task.WhenAll(
            Send(members[1], HttpMethod.Post, Votes(groupId, rule.Id), new { approve = true }),
            Send(members[2], HttpMethod.Post, Votes(groupId, rule.Id), new { approve = true }));
        try
        {
            responses.Select(r => r.StatusCode).Should().BeEquivalentTo(new[] { HttpStatusCode.OK, HttpStatusCode.Conflict });
            var conflict = responses.Single(r => r.StatusCode == HttpStatusCode.Conflict);
            (await conflict.ErrorCodeAsync()).Should().Be(RulesErrors.RuleNotPendingCode);
        }
        finally
        {
            foreach (var response in responses) response.Dispose();
        }

        await using var db = fixture.CreateContext();
        (await db.Set<RuleProposal>().SingleAsync(r => r.Id == rule.Id)).Status.Should().Be(RuleStatus.Accepted);
        (await db.Set<RuleVote>().CountAsync(v => v.RuleId == rule.Id)).Should().Be(2);
    }

    [Fact]
    public async Task OutsidersOtherGroupsRulesAndAnonymous_AreRefused_RULE08()
    {
        var (members, groupId) = await CreateSpace(2);
        var (others, otherGroupId) = await CreateSpace(2);
        var outsider = await _client.RegisterOkAsync();
        var rule = await Propose(members[0], groupId, "Kural");
        var otherRule = await Propose(others[0], otherGroupId, "Başka kural");

        foreach (var (method, path, body) in new (HttpMethod, string, object?)[]
        {
            (HttpMethod.Get, Rules(groupId), null),
            (HttpMethod.Post, Rules(groupId), new { text = "Sızma" }),
            (HttpMethod.Post, Votes(groupId, rule.Id), new { approve = false }),
        })
        {
            using var response = await Send(outsider, method, path, body);
            response.StatusCode.Should().Be(HttpStatusCode.NotFound, $"{method} {path}");
            (await response.ErrorCodeAsync()).Should().Be("SPACE_NOT_FOUND");
        }

        using (var foreign = await Send(members[1], HttpMethod.Post, Votes(groupId, otherRule.Id), new { approve = true }))
        {
            foreign.StatusCode.Should().Be(HttpStatusCode.NotFound);
            (await foreign.ErrorCodeAsync()).Should().Be(RulesErrors.RuleNotFoundCode);
        }

        using (var anonymous = await _client.GetAsync(Rules(groupId)))
        {
            anonymous.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        }

        await using var db = fixture.CreateContext();
        (await db.Set<RuleVote>().CountAsync(v => v.RuleId == otherRule.Id)).Should().Be(1);
        (await db.Set<RuleProposal>().CountAsync(r => r.GroupId == groupId)).Should().Be(1);
    }

    private static string Rules(Guid groupId) => $"/api/groups/{groupId}/rules";

    private static string Votes(Guid groupId, Guid ruleId) => $"{Rules(groupId)}/{ruleId}/votes";

    /// <summary>İlk kullanıcı alanı kurar (yönetici), diğerleri üye olarak eklenir. Adlar "Üye 0", "Üye 1"…</summary>
    private async Task<(AuthResponse[] Members, Guid GroupId)> CreateSpace(int memberCount)
    {
        var members = new AuthResponse[memberCount];
        for (var i = 0; i < memberCount; i++)
        {
            using var register = await _client.RegisterAsync(displayName: $"Üye {i}");
            register.EnsureSuccessStatusCode();
            members[i] = (await register.Content.ReadFromJsonAsync<AuthResponse>())!;
        }

        using var response = await Send(members[0], HttpMethod.Post, "/api/groups", new { name = "Kural Evi", type = "Ev", capacity = 5 });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var space = (await response.Content.ReadFromJsonAsync<SpaceDetails>(Json))!;
        await fixture.SeedAsync(members.Skip(1).Select(m => (object)TestData.NewMembership(space.Id, m.User.Id)).ToArray());
        return (members, space.Id);
    }

    private async Task<RuleProposalResponse> Propose(AuthResponse auth, Guid groupId, string text)
    {
        using var response = await Send(auth, HttpMethod.Post, Rules(groupId), new { text });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<RuleProposalResponse>(Json))!;
    }

    private async Task<RuleProposalResponse> VoteOk(AuthResponse auth, Guid groupId, Guid ruleId, bool approve)
    {
        using var response = await Send(auth, HttpMethod.Post, Votes(groupId, ruleId), new { approve });
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<RuleProposalResponse>(Json))!;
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

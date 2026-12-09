using FluentAssertions;
using Microsoft.EntityFrameworkCore.Storage;
using Moq;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Groups;
using Roomly.Api.Features.Rules;
using Roomly.Api.Features.Rules.Dtos;
using Roomly.Api.Features.Rules.Validators;

namespace Roomly.Api.UnitTests.Features.Rules;

public sealed class RulesUnitTests
{
    private static readonly Guid GroupId = Guid.NewGuid();
    private static readonly Guid UserId = Guid.NewGuid();
    private static readonly Guid RuleId = Guid.NewGuid();
    private static readonly DateTimeOffset Now = new(2026, 12, 9, 10, 0, 0, TimeSpan.Zero);

    private readonly Mock<ISpaceRepository> _spaces = new();
    private readonly Mock<IRulesRepository> _rules = new();
    private readonly Mock<IClock> _clock = new();

    public RulesUnitTests()
    {
        _clock.Setup(c => c.UtcNow).Returns(Now);
        _rules.Setup(r => r.BeginAsync(It.IsAny<CancellationToken>()))
            .ReturnsAsync(Mock.Of<IDbContextTransaction>());
    }

    [Theory]
    [InlineData(1, 1)]
    [InlineData(2, 2)]
    [InlineData(3, 2)]
    [InlineData(4, 3)]
    [InlineData(5, 3)]
    [InlineData(20, 11)]
    public void RequiredYes_IsMoreThanHalfOfMembers_RULE04(int members, int expected)
    {
        VotingRules.RequiredYes(members).Should().Be(expected);
    }

    [Theory]
    [InlineData(4, 2, 0, RuleStatus.Pending)]
    [InlineData(4, 3, 0, RuleStatus.Accepted)]
    [InlineData(4, 1, 1, RuleStatus.Pending)]
    [InlineData(4, 1, 2, RuleStatus.Rejected)]
    [InlineData(5, 2, 2, RuleStatus.Pending)]
    [InlineData(5, 2, 3, RuleStatus.Rejected)]
    [InlineData(5, 3, 2, RuleStatus.Accepted)]
    [InlineData(2, 1, 1, RuleStatus.Rejected)]
    [InlineData(2, 2, 0, RuleStatus.Accepted)]
    [InlineData(1, 1, 0, RuleStatus.Accepted)]
    public void Evaluate_AcceptsOnMajority_RejectsWhenMajorityUnreachable_RULE04(
        int members, int yes, int no, RuleStatus expected)
    {
        VotingRules.Evaluate(yes, no, members).Should().Be(expected);
    }

    [Theory]
    [InlineData("22:00'den sonra sessizlik", true)]
    [InlineData("   ", false)]
    [InlineData(null, false)]
    public void ProposeValidator_RequiresText_RULE02(string? text, bool valid)
    {
        new ProposeRuleValidator().Validate(new ProposeRuleRequest(text)).IsValid.Should().Be(valid);
    }

    [Theory]
    [InlineData(200, true)]
    [InlineData(201, false)]
    public void ProposeValidator_TextLengthBoundary_RULE02(int length, bool valid)
    {
        new ProposeRuleValidator().Validate(new ProposeRuleRequest(new string('a', length)))
            .IsValid.Should().Be(valid);
    }

    [Fact]
    public void VoteValidator_RequiresApprove_RULE03()
    {
        new CastVoteValidator().Validate(new CastVoteRequest(null)).IsValid.Should().BeFalse();
        new CastVoteValidator().Validate(new CastVoteRequest(false)).IsValid.Should().BeTrue();
    }

    [Fact]
    public async Task EveryOperation_WhenNotMember_ReturnsSpaceNotFoundWithoutTouchingRules_RULE08()
    {
        _spaces.Setup(s => s.GetRoleAsync(GroupId, UserId, It.IsAny<CancellationToken>()))
            .ReturnsAsync((MembershipRole?)null);
        var service = CreateService();

        (await service.ListAsync(GroupId, UserId, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.ProposeAsync(GroupId, UserId, "Kural", default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.VoteAsync(GroupId, RuleId, UserId, true, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        _rules.Verify(r => r.BeginAsync(It.IsAny<CancellationToken>()), Times.Never);
        _rules.VerifyNoOtherCalls();
    }

    [Theory]
    [InlineData(RuleStatus.Accepted)]
    [InlineData(RuleStatus.Rejected)]
    public async Task Vote_OnDecidedRule_ReturnsNotPendingAndWritesNothing_RULE05(RuleStatus status)
    {
        AsMember();
        _rules.Setup(r => r.LockAsync(GroupId, RuleId, It.IsAny<CancellationToken>()))
            .ReturnsAsync(Proposal(status));

        var result = await CreateService().VoteAsync(GroupId, RuleId, UserId, true, default);

        result.Error.Should().Be(RulesErrors.RuleNotPending);
        _rules.Verify(r => r.AddVoteAsync(It.IsAny<RuleVote>(), It.IsAny<CancellationToken>()), Times.Never);
        _rules.Verify(r => r.DecideAsync(It.IsAny<Guid>(), It.IsAny<RuleStatus>(), It.IsAny<DateTimeOffset>(), It.IsAny<CancellationToken>()), Times.Never);
    }

    [Fact]
    public async Task Vote_WhenAlreadyVoted_ReturnsAlreadyVotedAndWritesNothing_RULE06()
    {
        AsMember();
        _rules.Setup(r => r.LockAsync(GroupId, RuleId, It.IsAny<CancellationToken>()))
            .ReturnsAsync(Proposal(RuleStatus.Pending));
        _rules.Setup(r => r.HasVotedAsync(RuleId, UserId, It.IsAny<CancellationToken>())).ReturnsAsync(true);

        var result = await CreateService().VoteAsync(GroupId, RuleId, UserId, false, default);

        result.Error.Should().Be(RulesErrors.AlreadyVoted);
        _rules.Verify(r => r.AddVoteAsync(It.IsAny<RuleVote>(), It.IsAny<CancellationToken>()), Times.Never);
    }

    [Fact]
    public async Task Vote_ReachingMajority_DecidesAcceptedAtClockTime_RULE04()
    {
        AsMember();
        _rules.Setup(r => r.LockAsync(GroupId, RuleId, It.IsAny<CancellationToken>()))
            .ReturnsAsync(Proposal(RuleStatus.Pending));
        _rules.Setup(r => r.AddVoteAsync(It.IsAny<RuleVote>(), It.IsAny<CancellationToken>())).ReturnsAsync(true);
        _rules.Setup(r => r.CountVotesAsync(RuleId, It.IsAny<CancellationToken>())).ReturnsAsync((3, 0));
        _rules.Setup(r => r.CountMembersAsync(GroupId, It.IsAny<CancellationToken>())).ReturnsAsync(4);
        _rules.Setup(r => r.FindAsync(GroupId, RuleId, It.IsAny<CancellationToken>()))
            .ReturnsAsync(Row(Proposal(RuleStatus.Accepted, Now)));

        var result = await CreateService().VoteAsync(GroupId, RuleId, UserId, true, default);

        result.Value.Status.Should().Be(RuleStatus.Accepted);
        _rules.Verify(r => r.DecideAsync(RuleId, RuleStatus.Accepted, Now, It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task Propose_InSingleMemberSpace_IsAcceptedWithProposerYes_RULE04()
    {
        AsMember();
        RuleProposal? saved = null;
        RuleVote? vote = null;
        _rules.Setup(r => r.CountMembersAsync(GroupId, It.IsAny<CancellationToken>())).ReturnsAsync(1);
        _rules.Setup(r => r.AddProposalAsync(It.IsAny<RuleProposal>(), It.IsAny<RuleVote>(), It.IsAny<CancellationToken>()))
            .Callback<RuleProposal, RuleVote, CancellationToken>((p, v, _) => (saved, vote) = (p, v))
            .Returns(Task.CompletedTask);
        _rules.Setup(r => r.FindAsync(GroupId, It.IsAny<Guid>(), It.IsAny<CancellationToken>()))
            .ReturnsAsync(() => Row(saved!));

        await CreateService().ProposeAsync(GroupId, UserId, "  Sessizlik  ", default);

        saved!.Text.Should().Be("Sessizlik");
        saved.Status.Should().Be(RuleStatus.Accepted);
        saved.DecidedAt.Should().Be(Now);
        vote.Should().BeEquivalentTo(new { RuleId = saved.Id, UserId, Approve = true, VotedAt = Now });
    }

    [Fact]
    public void Mapper_ShowsOwnVoteAndRequiredYesOnlyWhilePending_RULE01()
    {
        var other = new RuleUser(Guid.NewGuid(), "Ece");
        var votes = new[]
        {
            new RuleVoteResponse(new RuleUser(UserId, "Başak"), false, Now),
            new RuleVoteResponse(other, true, Now),
        };

        var pending = RuleMapper.ToResponse(new RuleRow(Proposal(RuleStatus.Pending), other, votes), UserId, 4);
        var decided = RuleMapper.ToResponse(new RuleRow(Proposal(RuleStatus.Rejected, Now), other, votes), Guid.NewGuid(), 4);

        pending.Should().BeEquivalentTo(new { YesCount = 1, NoCount = 1, RequiredYes = 3, MemberCount = 4, MyVote = false });
        decided.RequiredYes.Should().BeNull();
        decided.MyVote.Should().BeNull();
    }

    private void AsMember() =>
        _spaces.Setup(s => s.GetRoleAsync(GroupId, UserId, It.IsAny<CancellationToken>()))
            .ReturnsAsync(MembershipRole.Member);

    private RulesService CreateService() => new(_spaces.Object, _rules.Object, _clock.Object);

    private static RuleProposal Proposal(RuleStatus status, DateTimeOffset? decidedAt = null) => new()
    {
        Id = RuleId,
        GroupId = GroupId,
        Text = "Kural",
        ProposedByUserId = Guid.NewGuid(),
        CreatedAt = Now,
        Status = status,
        DecidedAt = status == RuleStatus.Pending ? null : decidedAt ?? Now,
    };

    private static RuleRow Row(RuleProposal proposal) =>
        new(proposal, new RuleUser(proposal.ProposedByUserId, "Öneren"), []);
}

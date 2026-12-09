namespace Roomly.Api.Features.Rules.Dtos;

public sealed record ProposeRuleRequest(string? Text);

public sealed record CastVoteRequest(bool? Approve);

public sealed record RuleUser(Guid Id, string DisplayName);

public sealed record RuleVoteResponse(RuleUser User, bool Approve, DateTimeOffset VotedAt);

public sealed record RuleProposalResponse(
    Guid Id,
    string Text,
    RuleUser ProposedBy,
    DateTimeOffset CreatedAt,
    RuleStatus Status,
    DateTimeOffset? DecidedAt,
    int YesCount,
    int NoCount,
    int? RequiredYes,
    int MemberCount,
    bool? MyVote,
    IReadOnlyList<RuleVoteResponse> Votes);

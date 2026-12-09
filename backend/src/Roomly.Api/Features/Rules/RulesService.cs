using Roomly.Api.Common.Results;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Groups;
using Roomly.Api.Features.Rules.Dtos;

namespace Roomly.Api.Features.Rules;

/// <summary>
/// Kural önerme ve oylama (spec 0008). Her işlem önce istek sahibinin üyeliğini okur:
/// üye değilse <see cref="GroupErrors.SpaceNotFound"/> (RULE-08).
/// </summary>
public sealed class RulesService(ISpaceRepository spaces, IRulesRepository rules, IClock clock)
{
    public async Task<Result<IReadOnlyList<RuleProposalResponse>>> ListAsync(
        Guid groupId, Guid userId, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is null)
        {
            return GroupErrors.SpaceNotFound;
        }

        var members = await rules.CountMembersAsync(groupId, ct);
        var list = (await rules.ListAsync(groupId, ct))
            .Select(row => RuleMapper.ToResponse(row, userId, members))
            .OrderBy(r => r.Status != RuleStatus.Pending)
            .ThenByDescending(r => r.DecidedAt)
            .ThenByDescending(r => r.CreatedAt)
            .ThenBy(r => r.Id)
            .ToList();
        return Result<IReadOnlyList<RuleProposalResponse>>.Success(list);
    }

    public async Task<Result<RuleProposalResponse>> ProposeAsync(
        Guid groupId, Guid userId, string text, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is null)
        {
            return GroupErrors.SpaceNotFound;
        }

        var now = clock.UtcNow;
        var members = await rules.CountMembersAsync(groupId, ct);
        var status = VotingRules.Evaluate(yesCount: 1, noCount: 0, members);
        var proposal = new RuleProposal
        {
            Id = Guid.NewGuid(),
            GroupId = groupId,
            Text = text.Trim(),
            ProposedByUserId = userId,
            CreatedAt = now,
            Status = status,
            DecidedAt = status == RuleStatus.Pending ? null : now,
        };
        var proposerVote = new RuleVote { RuleId = proposal.Id, UserId = userId, Approve = true, VotedAt = now };

        await rules.AddProposalAsync(proposal, proposerVote, ct);
        return await FindAsync(groupId, proposal.Id, userId, ct);
    }

    public async Task<Result<RuleProposalResponse>> VoteAsync(
        Guid groupId, Guid ruleId, Guid userId, bool approve, CancellationToken ct)
    {
        if (await spaces.GetRoleAsync(groupId, userId, ct) is null)
        {
            return GroupErrors.SpaceNotFound;
        }

        await using (var transaction = await rules.BeginAsync(ct))
        {
            var proposal = await rules.LockAsync(groupId, ruleId, ct);
            if (proposal is null)
            {
                return RulesErrors.RuleNotFound;
            }

            if (proposal.Status != RuleStatus.Pending)
            {
                return RulesErrors.RuleNotPending;
            }

            var now = clock.UtcNow;
            var vote = new RuleVote { RuleId = ruleId, UserId = userId, Approve = approve, VotedAt = now };
            if (await rules.HasVotedAsync(ruleId, userId, ct) || !await rules.AddVoteAsync(vote, ct))
            {
                return RulesErrors.AlreadyVoted;
            }

            var (yes, no) = await rules.CountVotesAsync(ruleId, ct);
            var status = VotingRules.Evaluate(yes, no, await rules.CountMembersAsync(groupId, ct));
            if (status != RuleStatus.Pending)
            {
                await rules.DecideAsync(ruleId, status, now, ct);
            }

            await transaction.CommitAsync(ct);
        }

        return await FindAsync(groupId, ruleId, userId, ct);
    }

    private async Task<Result<RuleProposalResponse>> FindAsync(
        Guid groupId, Guid ruleId, Guid userId, CancellationToken ct)
    {
        var row = await rules.FindAsync(groupId, ruleId, ct);
        if (row is null)
        {
            return RulesErrors.RuleNotFound;
        }

        return RuleMapper.ToResponse(row, userId, await rules.CountMembersAsync(groupId, ct));
    }
}

using Roomly.Api.Features.Rules.Dtos;

namespace Roomly.Api.Features.Rules;

/// <summary>Satırı istek sahibine göre yanıta çevirir: sayılar, kendi oyu, gereken evet (RULE-01).</summary>
public static class RuleMapper
{
    public static RuleProposalResponse ToResponse(RuleRow row, Guid userId, int memberCount)
    {
        var proposal = row.Proposal;
        var pending = proposal.Status == RuleStatus.Pending;
        return new RuleProposalResponse(
            proposal.Id,
            proposal.Text,
            row.ProposedBy,
            proposal.CreatedAt,
            proposal.Status,
            proposal.DecidedAt,
            row.Votes.Count(v => v.Approve),
            row.Votes.Count(v => !v.Approve),
            pending ? VotingRules.RequiredYes(memberCount) : null,
            memberCount,
            row.Votes.FirstOrDefault(v => v.User.Id == userId)?.Approve,
            row.Votes);
    }
}

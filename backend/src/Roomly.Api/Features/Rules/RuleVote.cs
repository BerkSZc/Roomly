namespace Roomly.Api.Features.Rules;

/// <summary>Bir üyenin bir öneriye tek oyu; PK <c>(rule_id, user_id)</c> (RULE-06).</summary>
public sealed class RuleVote
{
    public required Guid RuleId { get; set; }

    public required Guid UserId { get; set; }

    public required bool Approve { get; set; }

    public required DateTimeOffset VotedAt { get; set; }
}

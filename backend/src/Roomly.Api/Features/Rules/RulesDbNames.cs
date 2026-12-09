namespace Roomly.Api.Features.Rules;

/// <summary>Rules tablolarındaki adlı index ve kısıtlar (spec 0008, Veri).</summary>
public static class RulesDbNames
{
    public const string ProposalsTable = "rule_proposals";
    public const string VotesTable = "rule_votes";

    public const string ProposalsStatus = "ck_rule_proposals_status";
    public const string ProposalsDecidedAt = "ck_rule_proposals_decided_at";
    public const string ProposalsGroupIdCreatedAtIndex = "ix_rule_proposals_group_id_created_at";
    public const string VotesPrimaryKey = "pk_rule_votes";
}

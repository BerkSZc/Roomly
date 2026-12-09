namespace Roomly.Api.Features.Rules;

/// <summary>
/// Salt çoğunluk kuralı (RULE-04): alan üyelerinin yarısından fazlası "evet" derse kabul;
/// kalan oylar "evet" olsa bile çoğunluğa ulaşılamıyorsa ret.
/// </summary>
public static class VotingRules
{
    public static int RequiredYes(int memberCount) => (memberCount / 2) + 1;

    public static RuleStatus Evaluate(int yesCount, int noCount, int memberCount)
    {
        var required = RequiredYes(memberCount);
        if (yesCount >= required)
        {
            return RuleStatus.Accepted;
        }

        return noCount > memberCount - required ? RuleStatus.Rejected : RuleStatus.Pending;
    }
}

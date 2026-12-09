namespace Roomly.Api.Features.Rules;

/// <summary>Önerinin durumu (spec 0008). <c>Accepted</c> ve <c>Rejected</c> kesindir.</summary>
public enum RuleStatus
{
    Pending,
    Accepted,
    Rejected,
}

namespace Roomly.Api.Features.Rules;

/// <summary>
/// Alanın üyelerinin oyladığı kural önerisi. Oy sayıları saklanmaz, <see cref="RuleVote"/>'tan sayılır.
/// <see cref="DecidedAt"/> yalnızca sonuçlanmış öneride doludur.
/// </summary>
public sealed class RuleProposal
{
    public const int TextMaxLength = 200;

    public Guid Id { get; set; }

    public required Guid GroupId { get; set; }

    public required string Text { get; set; }

    public required Guid ProposedByUserId { get; set; }

    public required DateTimeOffset CreatedAt { get; set; }

    public required RuleStatus Status { get; set; }

    public DateTimeOffset? DecidedAt { get; set; }
}

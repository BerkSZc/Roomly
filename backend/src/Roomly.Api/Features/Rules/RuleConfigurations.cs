using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Rules;

internal sealed class RuleProposalConfiguration : IEntityTypeConfiguration<RuleProposal>
{
    /// <summary>Durum sütununun en fazla uzunluğu (<c>Accepted</c>, <c>Rejected</c>).</summary>
    internal const int StatusMaxLength = 10;

    public void Configure(EntityTypeBuilder<RuleProposal> builder)
    {
        var statuses = string.Join(", ", Enum.GetNames<RuleStatus>().Select(s => $"'{s}'"));
        builder.ToTable(RulesDbNames.ProposalsTable, t =>
        {
            t.HasCheckConstraint(RulesDbNames.ProposalsStatus, $"status IN ({statuses})");
            t.HasCheckConstraint(
                RulesDbNames.ProposalsDecidedAt,
                $"(status = '{RuleStatus.Pending}') = (decided_at IS NULL)");
        });

        builder.HasKey(r => r.Id);
        builder.Property(r => r.Text).HasMaxLength(RuleProposal.TextMaxLength).IsRequired();
        builder.Property(r => r.Status).HasConversion<string>().HasMaxLength(StatusMaxLength);

        // groups ve asp_net_users'a FK'ler Restrict (Groups README, Diğer modüller için).
        builder.HasOne<Group>()
            .WithMany()
            .HasForeignKey(r => r.GroupId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AppUser>()
            .WithMany()
            .HasForeignKey(r => r.ProposedByUserId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasIndex(r => new { r.GroupId, r.CreatedAt }, RulesDbNames.ProposalsGroupIdCreatedAtIndex)
            .HasDatabaseName(RulesDbNames.ProposalsGroupIdCreatedAtIndex);
    }
}

internal sealed class RuleVoteConfiguration : IEntityTypeConfiguration<RuleVote>
{
    public void Configure(EntityTypeBuilder<RuleVote> builder)
    {
        builder.ToTable(RulesDbNames.VotesTable);

        // Tek oy kuralı (RULE-06)
        builder.HasKey(v => new { v.RuleId, v.UserId }).HasName(RulesDbNames.VotesPrimaryKey);

        builder.HasOne<RuleProposal>()
            .WithMany()
            .HasForeignKey(v => v.RuleId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasOne<AppUser>()
            .WithMany()
            .HasForeignKey(v => v.UserId)
            .OnDelete(DeleteBehavior.Restrict);
    }
}

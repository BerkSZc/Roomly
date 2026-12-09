using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Debts;

internal sealed class DebtConfiguration : IEntityTypeConfiguration<Debt>
{
    public void Configure(EntityTypeBuilder<Debt> builder)
    {
        builder.ToTable(DebtsDbNames.DebtsTable, t =>
        {
            t.HasCheckConstraint(DebtsDbNames.DebtsAmountPositive, "amount > 0");
            t.HasCheckConstraint(DebtsDbNames.DebtsPartiesDiffer, "debtor_user_id <> creditor_user_id");
        });

        builder.HasKey(d => d.Id);
        builder.Property(d => d.Amount).HasPrecision(10, DebtRules.AmountDecimals);
        builder.Property(d => d.Description).HasMaxLength(Debt.DescriptionMaxLength).IsRequired();

        // groups ve asp_net_users'a FK'ler Restrict (Groups README, Diğer modüller için).
        builder.HasOne<Group>()
            .WithMany()
            .HasForeignKey(d => d.GroupId)
            .OnDelete(DeleteBehavior.Restrict)
            .HasConstraintName("fk_debts_groups_group_id"); // AddDebts migration'ındaki ad

        builder.HasOne<AppUser>()
            .WithMany()
            .HasForeignKey(d => d.DebtorUserId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AppUser>()
            .WithMany()
            .HasForeignKey(d => d.CreditorUserId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AppUser>()
            .WithMany()
            .HasForeignKey(d => d.CreatedByUserId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasIndex(d => new { d.GroupId, d.CreatedAt }, DebtsDbNames.DebtsGroupIdCreatedAtIndex)
            .HasDatabaseName(DebtsDbNames.DebtsGroupIdCreatedAtIndex);
    }
}
